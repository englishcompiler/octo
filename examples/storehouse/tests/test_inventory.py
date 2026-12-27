import unittest

from storehouse.inventory import InsufficientStock, Stock, UnknownSku


class StockTest(unittest.TestCase):
    def setUp(self):
        self.stock = Stock(low_stock_level=5)
        self.stock.receive("A", 10)

    def test_receive_adds_units(self):
        self.stock.receive("A", 5)
        self.assertEqual(self.stock.on_hand("A"), 15)

    def test_reserve_reduces_available(self):
        self.stock.reserve("A", 4)
        self.assertEqual(self.stock.on_hand("A"), 10)
        self.assertEqual(self.stock.available("A"), 6)

    def test_cannot_reserve_more_than_free(self):
        self.stock.reserve("A", 8)
        with self.assertRaises(InsufficientStock):
            self.stock.reserve("A", 5)

    def test_release_gives_units_back(self):
        self.stock.reserve("A", 8)
        self.stock.release("A", 3)
        self.assertEqual(self.stock.reserved("A"), 5)
        self.assertEqual(self.stock.available("A"), 5)

    def test_commit_ships_units(self):
        self.stock.reserve("A", 4)
        self.stock.commit("A", 4)
        self.assertEqual(self.stock.on_hand("A"), 6)
        self.assertEqual(self.stock.reserved("A"), 0)

    def test_reserve_all_rolls_back(self):
        self.stock.receive("B", 1)
        with self.assertRaises(InsufficientStock):
            self.stock.reserve_all({"A": 2, "B": 3})
        self.assertEqual(self.stock.reserved("A"), 0)

    def test_low_stock_counts_free_units(self):
        self.stock.receive("B", 20)
        self.assertEqual(self.stock.low_stock(), [])
        self.stock.reserve("B", 16)
        self.assertEqual(self.stock.low_stock(), ["B"])

    def test_unknown_sku(self):
        with self.assertRaises(UnknownSku):
            self.stock.on_hand("ZZZ")


if __name__ == "__main__":
    unittest.main()
