import sqlite3
import tempfile
import unittest
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

if __package__:
    from .economy import Economy
else:
    from economy import Economy


class LedgerTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.path = Path(tmp.name) / "ledger.db"
        self.store = Economy(self.path)
        self.addCleanup(self.store.close)
        self.store.open_account("buyer")
        self.store.open_account("maker")

    def design(self, price=103):
        self.store.buy("maker", "boutique", "permit")
        self.store.rename("maker", "Orbit")
        return self.store.submit("maker", "Eclipse", 1, 2, price)

    def test_persistent_grant(self):
        db = Economy(self.path)
        self.addCleanup(db.close)
        db.buy("buyer", "floor_lamp", "one")
        db.open_account("buyer")
        self.assertEqual(self.store.balance("buyer"), 435)
        self.assertEqual(len(db.history("buyer")), 2)
        self.assertEqual(db.inventory("buyer"), ["floor_lamp"])

    def test_purchase_replay(self):
        db = self.store
        order = db.buy("buyer", "floor_lamp", "one")
        self.assertEqual(order, db.buy("buyer", "floor_lamp", "one"))
        self.assertRaises(ValueError, db.buy, "buyer", "floor_lamp", "two")
        self.assertRaises(ValueError, db.buy, "buyer", "boutique", "one")
        self.assertRaises(ValueError, db.buy, "guest", "floor_lamp", "one")
        self.assertEqual(db.balance("buyer"), 435)

    def test_moderation_and_commission(self):
        db = self.store
        design = self.design()
        sku = f"design_{design}"
        self.assertRaises(ValueError, db.buy, "buyer", sku, "order")
        self.assertNotIn(sku, [x["sku"] for x in db.catalog()])
        db.review(design, True)
        self.assertEqual(db.catalog()[-1]["boutique"], "Orbit")
        self.assertRaises(ValueError, db.buy, "maker", sku, "order")
        db.buy("buyer", sku, "order")
        db.buy("buyer", sku, "order")
        self.assertEqual(db.revenue("maker"), dict(sales=1, gross=103, commission=21, net=82))
        self.assertEqual(db.balance("maker"), 332)
        self.assertEqual(db.balance("buyer"), 397)
        self.assertEqual(db.history("maker")[-1]["amount"], 82)

    def test_bad_submissions(self):
        db = self.store
        self.assertRaises(ValueError, db.submit, "buyer", "Wrong", 0, 0, 10)
        design = self.design()
        db.review(design, False)
        self.assertRaises(ValueError, db.review, design, True)
        self.assertRaises(ValueError, db.buy, "buyer", f"design_{design}", "one")
        for args in [("Bad", True, 0, 10), ("Bad", 4, 2, 5), ("Bad", 2, 3, 501),
                     ("Bad", 0, 0, -4), ("<tag>", 0, 0, 20)]:
            self.assertRaises(ValueError, db.submit, "maker", *args)

    def test_atomic_permit(self):
        db = self.store
        db.db.execute("""CREATE TRIGGER reject BEFORE INSERT ON boutiques
                        BEGIN SELECT RAISE(ABORT, 'fail'); END""")
        self.assertRaises(sqlite3.IntegrityError, db.buy, "buyer", "boutique", "one")
        self.assertEqual(db.inventory("buyer"), [])
        self.assertEqual(db.balance("buyer"), 500)

    def race(self, skus):
        def purchase(sku):
            db = Economy(self.path)
            try:
                return db.buy("buyer", sku, sku)
            except ValueError:
                return None
            finally:
                db.close()
        with ThreadPoolExecutor(max_workers=4) as pool:
            return list(pool.map(purchase, skus))

    def test_racing_debits(self):
        design = self.design(475)
        self.store.review(design, True)
        results = self.race([f"design_{design}", "floor_lamp"])
        self.assertEqual(results.count(None), 1)
        self.assertGreaterEqual(self.store.balance("buyer"), 0)

    def test_racing_retries(self):
        results = self.race(["boutique"] * 8)
        self.assertEqual(len({result["receipt"] for result in results}), 1)
        self.assertEqual(self.store.balance("buyer"), 250)


if __name__ == "__main__":
    unittest.main()
