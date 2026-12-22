"""Server-only, whole Credit accounting. Each instance owns a SQLite connection.

Online Credits exist only here. Solo Credits (client/game/life.gd) never enter, and
nothing here leaves for a solo save."""

import re
import sqlite3
from contextlib import contextmanager

STARTER = 500
CATALOG = {"boutique": 250, "floor_lamp": 65, "linen_chair": 125}
SELLER_PERCENT = 80
DAILY_BONUS = 100


def identifier(value):
    if not isinstance(value, str) or not re.fullmatch(r"[a-zA-Z0-9_-]{1,80}", value):
        raise ValueError("Invalid identifier")
    return value


class Economy:
    """Trusted services supply account IDs. Only the review service calls review()."""

    def __init__(self, path, prices=None):
        # Products of the game catalogue, in addition to the fixed list above.
        self.products = CATALOG | (prices or {})
        self.db = sqlite3.connect(path, isolation_level=None, timeout=5)
        self.db.row_factory = sqlite3.Row
        self.db.executescript("""
            PRAGMA foreign_keys = ON;
            PRAGMA journal_mode = WAL;
            CREATE TABLE IF NOT EXISTS accounts(
                uid TEXT NOT NULL PRIMARY KEY,
                grant_amount INTEGER NOT NULL CHECK(grant_amount>0),
                joined TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
            );
            CREATE TABLE IF NOT EXISTS purchases(
                receipt INTEGER PRIMARY KEY,
                buyer TEXT NOT NULL REFERENCES accounts,
                request_id TEXT NOT NULL,
                sku TEXT NOT NULL,
                price INTEGER NOT NULL CHECK(price>0),
                seller TEXT REFERENCES accounts CHECK(seller<>buyer),
                payout INTEGER NOT NULL CHECK(payout BETWEEN 0 AND price),
                created TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
                UNIQUE(buyer,request_id),
                UNIQUE(buyer,sku)
            ) STRICT;
            CREATE TABLE IF NOT EXISTS boutiques(
                owner TEXT NOT NULL PRIMARY KEY REFERENCES accounts,
                permit INTEGER NOT NULL UNIQUE REFERENCES purchases,
                title TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS designs(
                id INTEGER PRIMARY KEY,
                owner TEXT NOT NULL REFERENCES boutiques,
                title TEXT NOT NULL,
                style INTEGER NOT NULL CHECK(style BETWEEN 0 AND 3),
                swatch INTEGER NOT NULL CHECK(swatch BETWEEN 0 AND 3),
                price INTEGER NOT NULL CHECK(price BETWEEN 5 AND 500),
                state TEXT NOT NULL DEFAULT 'pending'
                    CHECK(state IN ('pending','approved','rejected')),
                UNIQUE(owner,style,swatch)
            ) STRICT;
            CREATE TABLE IF NOT EXISTS bonuses(
                uid TEXT NOT NULL REFERENCES accounts,
                day TEXT NOT NULL,
                amount INTEGER NOT NULL CHECK(amount>0),
                created TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
                PRIMARY KEY(uid,day)
            ) STRICT;
            CREATE VIEW IF NOT EXISTS ledger AS
                SELECT uid, joined AS created, 0 AS receipt, 'starter' AS sku,
                       grant_amount AS amount FROM accounts
                UNION ALL
                SELECT uid,created,0,'daily_bonus',amount FROM bonuses
                UNION ALL
                SELECT buyer,created,receipt,sku,-price FROM purchases
                UNION ALL
                SELECT seller,created,receipt,sku,payout FROM purchases
                    WHERE seller IS NOT NULL;
            CREATE INDEX IF NOT EXISTS sales_by_owner ON purchases(seller);
        """)

    def close(self):
        self.db.close()

    @contextmanager
    def _write(self):
        # Serialize before reading funds. Concurrent retries see the committed result.
        self.db.execute("BEGIN IMMEDIATE")
        try:
            yield
            self.db.commit()
        except BaseException:
            self.db.rollback()
            raise

    def open_account(self, uid):
        self.db.execute("INSERT INTO accounts(uid,grant_amount) VALUES (?,?) ON CONFLICT DO NOTHING",
                        (identifier(uid), STARTER))

    def balance(self, uid):
        value = self.db.execute("SELECT sum(amount) FROM ledger WHERE uid=?",
                                (identifier(uid),)).fetchone()[0]
        if value is None:
            raise ValueError("Unknown account")
        return value

    def history(self, uid):
        return [dict(row) for row in self.db.execute(
            "SELECT * FROM ledger WHERE uid=? ORDER BY receipt", (identifier(uid),))]

    def inventory(self, uid):
        return [row[0] for row in self.db.execute(
            "SELECT sku FROM purchases WHERE buyer=? ORDER BY receipt", (identifier(uid),))]

    def catalog(self):
        offers = [dict(sku=sku, price=price) for sku, price in self.products.items()]
        return offers + [dict(row) for row in self.db.execute("""
            SELECT 'design_'||id AS sku,d.title,style,swatch,price,b.title AS boutique
            FROM designs d JOIN boutiques b USING(owner)
            WHERE state='approved' ORDER BY id
        """)]

    def bonus(self, uid, day):
        """Today's Credits, once per server day. A repeated request adds nothing."""
        if not re.fullmatch(r"\d{4}-\d\d-\d\d", day):
            raise ValueError("Invalid day")
        with self._write():
            added = self.db.execute("INSERT INTO bonuses(uid,day,amount) VALUES (?,?,?) ON CONFLICT DO NOTHING",
                                    (identifier(uid), day, DAILY_BONUS)).rowcount
        return DAILY_BONUS if added else 0

    def bonus_ready(self, uid, day):
        return not self.db.execute("SELECT 1 FROM bonuses WHERE uid=? AND day=?",
                                   (identifier(uid), day)).fetchone()

    def buy(self, uid, sku, request_id):
        """One permanent entitlement per SKU. Retry the same ID after a timeout."""
        for value in (uid, sku, request_id):
            identifier(value)
        with self._write():
            old = self.db.execute(
                "SELECT * FROM purchases WHERE buyer=? AND request_id=?",
                (uid, request_id)).fetchone()
            if old:
                if old["sku"] != sku:
                    raise ValueError("Request already used for another product")
                return dict(old)
            seller = None
            payout = 0
            if sku in self.products:
                price = self.products[sku]
            else:
                row = self.db.execute("""
                    SELECT owner, price FROM designs
                    WHERE 'design_'||id=? AND state='approved'
                """, (sku,)).fetchone()
                if not row or row["owner"] == uid:
                    raise ValueError("Unavailable listing")
                seller, price = row
                payout = price * SELLER_PERCENT // 100
            if sku in self.inventory(uid):
                raise ValueError("Already owned")
            if self.balance(uid) < price:
                raise ValueError("Insufficient Credits")
            result = self.db.execute("""
                INSERT INTO purchases(buyer,request_id,sku,price,seller,payout)
                VALUES (?,?,?,?,?,?) RETURNING *
            """, (uid, request_id, sku, price, seller, payout)).fetchone()
            if sku == "boutique":
                self.db.execute("INSERT INTO boutiques VALUES (?,?,?)",
                                (uid, result["receipt"], "New boutique"))
            return dict(result)

    def rename(self, uid, title):
        row = self.db.execute("UPDATE boutiques SET title=? WHERE owner=?",
                              (self._title(title), identifier(uid)))
        if not row.rowcount:
            raise ValueError("Boutique required")

    @staticmethod
    def _title(value):
        if not isinstance(value, str) or not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9 -]{1,31}", value):
            raise ValueError("Invalid title")
        return value

    def submit(self, uid, title, style, swatch, price):
        if any(type(x) is not int for x in (style, swatch, price)):
            raise ValueError("Integer fields required")
        if style not in range(4) or swatch not in range(4) or not 5 <= price <= 500:
            raise ValueError("Invalid design")
        try:
            return self.db.execute("""
                INSERT INTO designs(owner,title,style,swatch,price) VALUES (?,?,?,?,?)
            """, (identifier(uid), self._title(title), style, swatch, price)).lastrowid
        except sqlite3.IntegrityError as exc:
            raise ValueError("Boutique required or duplicate design") from exc

    def review(self, design_id, approved):
        if type(design_id) is not int or type(approved) is not bool:
            raise ValueError("Invalid decision")
        changed = self.db.execute("""
            UPDATE designs SET state=? WHERE id=? AND state='pending'
        """, ("approved" if approved else "rejected", design_id)).rowcount
        if changed != 1:
            raise ValueError("No pending design")

    def revenue(self, uid):
        return dict(self.db.execute("""
            SELECT count(*) AS sales,coalesce(sum(price),0) AS gross,
                   coalesce(sum(price-payout),0) AS commission,coalesce(sum(payout),0) AS net
            FROM purchases WHERE seller=?
        """, (identifier(uid),)).fetchone())
