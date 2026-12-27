import unittest

from storehouse import reports
from storehouse.inventory import Stock
from storehouse.models import Product
from storehouse.orders import OrderBook, OrderRejected


class OrderBookTest(unittest.TestCase):
    def setUp(self):
        catalog = {
            "PEN": Product("PEN", "Pen", 2.0, 0.02),
            "LAMP": Product("LAMP", "Lamp", 35.0, 2.5),
        }
        self.stock = Stock()
        self.stock.receive("PEN", 500)
        self.stock.receive("LAMP", 3)
        self.book = OrderBook(catalog, self.stock)

    def test_quote_small_order(self):
        price = self.book.quote([("PEN", 5)], "US")
        self.assertEqual(price, {"goods": 10.0, "shipping": 10.25, "tax": 0.7, "total": 20.95})

    def test_bulk_order_price(self):
        order = self.book.place("alice", [("PEN", 100)], "US")
        self.assertEqual(order.goods_total, 170.0)
        self.assertEqual(order.total, 181.9)

    def test_second_order_rejected_when_stock_is_promised(self):
        self.book.place("alice", [("LAMP", 2)], "US")
        with self.assertRaises(OrderRejected) as caught:
            self.book.place("bob", [("LAMP", 2)], "US")
        self.assertEqual(caught.exception.reason, "out-of-stock")

    def test_cancel_frees_stock(self):
        first = self.book.place("alice", [("LAMP", 3)], "US")
        self.book.cancel(first.order_id)
        again = self.book.place("bob", [("LAMP", 3)], "US")
        self.assertEqual(again.status, "placed")

    def test_ship_reduces_on_hand(self):
        order = self.book.place("alice", [("LAMP", 2)], "US")
        self.book.ship(order.order_id)
        self.assertEqual(self.stock.on_hand("LAMP"), 1)

    def test_unknown_product(self):
        with self.assertRaises(OrderRejected):
            self.book.place("alice", [("SOFA", 1)], "US")

    def test_top_products(self):
        self.book.place("alice", [("PEN", 20), ("LAMP", 1)], "US")
        self.book.place("bob", [("PEN", 5)], "US")
        self.assertEqual(reports.top_products(self.book.orders.values(), count=1), [("PEN", 25)])


if __name__ == "__main__":
    unittest.main()
