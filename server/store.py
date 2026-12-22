"""Accounts, contacts, blocks and reports in SQLite. No e-mail, address or other personal data."""

import hashlib
import json
import secrets
import sqlite3

from rules import Catalogue, encode

# Letters and digits that cannot be mistaken for one another on paper.
ALPHABET = "23456789ABCDEFGHJKMNPQRSTVWXYZ"
MAX_CONTACTS = 64
CASE_DAYS = 90           # how long reports about a deleted account are kept


def digest(secret):
    # The secrets are random and at least 98 bits long, so a plain hash is enough.
    return hashlib.sha256(secret.encode()).hexdigest()


def code(length):
    return "".join(secrets.choice(ALPHABET) for _ in range(length))


def normal_code(value):
    return "".join(c for c in value.upper() if c in ALPHABET)


class Store:
    def __init__(self, path):
        self.db = sqlite3.connect(path, isolation_level=None, timeout=5)
        self.db.executescript("""
            PRAGMA journal_mode=WAL;
            CREATE TABLE IF NOT EXISTS profiles(
                uid TEXT PRIMARY KEY, digest TEXT UNIQUE NOT NULL, name TEXT NOT NULL,
                look TEXT NOT NULL, banned INTEGER NOT NULL DEFAULT 0);
            CREATE TABLE IF NOT EXISTS blocks(
                owner TEXT, target TEXT, PRIMARY KEY(owner, target));
            CREATE TABLE IF NOT EXISTS requests(
                sender TEXT, recipient TEXT, PRIMARY KEY(sender, recipient));
            CREATE INDEX IF NOT EXISTS requests_in ON requests(recipient);
            CREATE TABLE IF NOT EXISTS reports(
                reporter TEXT, target TEXT, created TEXT DEFAULT CURRENT_TIMESTAMP);
        """)
        self._column("profiles", "recovery", "TEXT")
        self._column("profiles", "card", "TEXT")
        self._column("reports", "reason", "TEXT NOT NULL DEFAULT 'other'")
        self._column("reports", "expires", "TEXT")
        self.db.execute("CREATE UNIQUE INDEX IF NOT EXISTS recovery_codes ON profiles(recovery)")

    def _column(self, table, name, kind):
        if name not in [row[1] for row in self.db.execute(f"PRAGMA table_info({table})")]:
            self.db.execute(f"ALTER TABLE {table} ADD COLUMN {name} {kind}")

    def close(self):
        self.db.close()

    @staticmethod
    def _look(text):
        """None for an account that never chose an online appearance."""
        value = json.loads(text)
        if "model" in value:
            return value
        if not any(value.values()):
            return None
        plain = Catalogue.plain_look()
        plain["look"] |= value
        return plain

    def create(self, name):
        token, uid = secrets.token_urlsafe(32), secrets.token_hex(8)
        self.db.execute("INSERT INTO profiles(uid,digest,name,look) VALUES (?,?,?,'{}')",
                        (uid, digest(token), name))
        return uid, token

    def by_token(self, token):
        row = self.db.execute("SELECT uid,look FROM profiles WHERE digest=? AND banned=0",
                              (digest(token),)).fetchone()
        return (row[0], self._look(row[1])) if row else None

    def recover(self, written):
        """Exchange a recovery code for a new token. The previous token stops working,
        the code stays valid until its owner makes another."""
        plain = normal_code(written)
        if len(plain) != 20:
            return None
        row = self.db.execute("SELECT uid,look FROM profiles WHERE recovery=? AND banned=0",
                              (digest(plain),)).fetchone()
        if not row:
            return None
        token = secrets.token_urlsafe(32)
        self.db.execute("UPDATE profiles SET digest=? WHERE uid=?", (digest(token), row[0]))
        return row[0], self._look(row[1]), token

    def new_recovery(self, uid):
        plain = code(20)
        self.db.execute("UPDATE profiles SET recovery=? WHERE uid=?", (digest(plain), uid))
        return "-".join(plain[i:i + 5] for i in range(0, 20, 5))

    def rename(self, uid, name):
        self.db.execute("UPDATE profiles SET name=? WHERE uid=?", (name, uid))

    def name_of(self, uid):
        row = self.db.execute("SELECT name FROM profiles WHERE uid=?", (uid,)).fetchone()
        return row[0] if row else "A friend"

    def card(self, uid):
        row = self.db.execute("SELECT card FROM profiles WHERE uid=?", (uid,)).fetchone()
        return json.loads(row[0]) if row and row[0] else None

    def save_card(self, uid, card):
        self.db.execute("UPDATE profiles SET card=? WHERE uid=?", (encode(card), uid))

    def has_blocked(self, uid, target):
        return self.db.execute("SELECT 1 FROM blocks WHERE owner=? AND target=?", (uid, target)).fetchone() is not None

    def everything(self, uid):
        """All that is stored about one player, for that player."""
        name, look, card = self.db.execute("SELECT name,look,card FROM profiles WHERE uid=?", (uid,)).fetchone()
        return dict(player=uid, name=name, appearance=json.loads(look), profile=json.loads(card) if card else None,
                    has_recovery_code=self.db.execute("SELECT recovery IS NOT NULL FROM profiles WHERE uid=?",
                                                      (uid,)).fetchone()[0] == 1,
                    contacts=[dict(name=name, status=status) for name, status in self.contacts(uid).values()],
                    blocked=list(self.blocked(uid).values()),
                    reports_made=[dict(zip(("created", "reason"), row)) for row in self.db.execute(
                        "SELECT created,reason FROM reports WHERE reporter=?", (uid,))])

    def erase(self, uid):
        """Remove an account, banned or not: its key and recovery code never work again.
        Reports about it stay for CASE_DAYS under a random case id, with reason and time
        only. Reports it made keep counting, under another random id."""
        self.db.execute("BEGIN IMMEDIATE")
        try:
            self.db.execute("UPDATE reports SET target=?,expires=datetime('now',?) WHERE target=?",
                            ("case-" + secrets.token_hex(6), f"+{CASE_DAYS} days", uid))
            self.db.execute("UPDATE reports SET reporter=? WHERE reporter=?", ("gone-" + secrets.token_hex(6), uid))
            for table, columns in (("blocks", ("owner", "target")), ("requests", ("sender", "recipient")),
                                   ("profiles", ("uid",))):
                for column in columns:
                    self.db.execute(f"DELETE FROM {table} WHERE {column}=?", (uid,))
            self.db.execute("COMMIT")
        except BaseException:
            self.db.execute("ROLLBACK")
            raise

    def expire_cases(self):
        return self.db.execute("DELETE FROM reports WHERE expires<=datetime('now')").rowcount

    def save_look(self, uid, look):
        self.db.execute("UPDATE profiles SET look=? WHERE uid=?", (encode(look), uid))

    def blocked(self, uid):
        return dict(self.db.execute("""SELECT target,name FROM blocks JOIN profiles ON uid=target
                                       WHERE owner=? ORDER BY blocks.rowid""", (uid,)))

    def banned(self, uids):
        return [row[0] for row in self.db.execute("SELECT uid FROM profiles WHERE banned=1") if row[0] in uids]

    def contacts(self, uid):
        """{id: (name, status)}"""
        return {key: (name, "friend" if sent and got else "outgoing" if sent else "incoming")
                for key, name, sent, got in self.db.execute("""
            SELECT p.uid,p.name,max(c.sent),max(c.got) FROM (
                SELECT recipient AS other,1 AS sent,0 AS got FROM requests WHERE sender=?
                UNION ALL SELECT sender,0,1 FROM requests WHERE recipient=?
            ) c JOIN profiles p ON p.uid=c.other GROUP BY p.uid""", (uid, uid))}

    def friends(self, a, b):
        return a != b and self.db.execute("""SELECT count(*) FROM requests
            WHERE (sender=? AND recipient=?) OR (sender=? AND recipient=?)""", (a, b, b, a)).fetchone()[0] == 2

    def befriend(self, uid, target):
        self.db.execute("INSERT OR IGNORE INTO requests VALUES (?,?)", (uid, target))

    def unfriend(self, uid, target):
        self.db.execute("""DELETE FROM requests WHERE (sender=? AND recipient=?)
                           OR (sender=? AND recipient=?)""", (target, uid, uid, target))

    def block(self, uid, target):
        self.unfriend(uid, target)
        self.db.execute("INSERT OR IGNORE INTO blocks VALUES (?,?)", (uid, target))

    def unblock(self, uid, target):
        self.db.execute("DELETE FROM blocks WHERE owner=? AND target=?", (uid, target))

    def report(self, uid, target, reason):
        self.db.execute("INSERT INTO reports(reporter,target,reason) VALUES (?,?,?)", (uid, target, reason))
