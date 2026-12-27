import unittest

from storehouse import pricing
from storehouse.models import OrderLine, Product


class PricingTest(unittest.TestCase):
    def setUp(self):
        self.bolt = Product("BOLT", "Bolt", 20.0, 0.1)
        self.card = Product("CARD", "Gift card", 50.0, 0.01, "gift-card")

    def test_no_bulk_below_first_tier(self):
        self.assertEqual(pricing.bulk_discount_rate(9), 0.0)

    def test_bulk_tier_starts_at_minimum(self):
        self.assertEqual(pricing.bulk_discount_rate(10), 0.05)

    def test_bulk_highest_tier(self):
        self.assertEqual(pricing.bulk_discount_rate(250), 0.15)

    def test_line_total_with_bulk(self):
        self.assertEqual(pricing.line_total(OrderLine(self.bolt, 50)), 900.0)

    def test_discounts_are_capped(self):
        line = OrderLine(Product("NUT", "Nut", 10.0, 0.05), 120)
        self.assertEqual(pricing.line_total(line, coupon="VIP20", member=True), 840.0)

    def test_gift_cards_get_no_bulk_discount(self):
        self.assertEqual(pricing.line_total(OrderLine(self.card, 60)), 3000.0)

    def test_unknown_coupon(self):
        with self.assertRaises(pricing.UnknownCoupon):
            pricing.coupon_rate("FREE100")

    def test_tax_amount(self):
        self.assertEqual(pricing.tax_amount(100.0, "IN"), 18.0)


if __name__ == "__main__":
    unittest.main()
