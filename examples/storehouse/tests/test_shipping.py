import unittest

from storehouse import shipping


class ShippingTest(unittest.TestCase):
    def test_billable_weight_rounds_up_to_half_kg(self):
        self.assertEqual(shipping.billable_weight(1.2), 1.5)
        self.assertEqual(shipping.billable_weight(0.1), 0.5)

    def test_fee_by_weight(self):
        self.assertEqual(shipping.shipping_fee(1.2, "US"), 12.75)

    def test_free_shipping_level(self):
        self.assertEqual(shipping.shipping_fee(4.0, "US", goods_total=150.0), 0.0)

    def test_heavy_surcharge(self):
        self.assertEqual(shipping.shipping_fee(20.0, "US"), 73.75)

    def test_too_heavy(self):
        with self.assertRaises(shipping.TooHeavy):
            shipping.shipping_fee(30.5, "US")


if __name__ == "__main__":
    unittest.main()
