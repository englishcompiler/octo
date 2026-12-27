"""Pricing rules: bulk discounts, coupons, member prices and sales tax.

All rates in this module are fractions, so 0.05 means five percent.
"""
from storehouse.util import clamp, money

# Bulk discount tiers as (minimum quantity, rate). A line that reaches the
# minimum quantity of a tier gets that tier's rate. The highest tier reached wins.
BULK_TIERS = [
    (10, 0.05),
    (50, 0.10),
    (100, 0.15),
]

# Coupon codes and the rate they take off the goods total.
COUPONS = {
    "WELCOME5": 0.05,
    "SPRING10": 0.10,
    "VIP20": 0.20,
}

# Categories that never get a bulk discount.
NO_BULK_CATEGORIES = ("gift-card", "clearance")

# Sales tax by region.
TAX_RATES = {
    "IN": 0.18,
    "US": 0.07,
    "EU": 0.20,
    "DUTYFREE": 0.0,
}

# The most any stack of discounts may take off a line.
MAX_TOTAL_DISCOUNT = 0.30

MEMBER_RATE = 0.02


class UnknownCoupon(KeyError):
    """Raised when a coupon code is not in COUPONS."""


class UnknownRegion(KeyError):
    """Raised when a region has no tax rate."""


def bulk_discount_rate(qty):
    """Return the bulk discount rate for a line of this quantity.

    A quantity equal to a tier's minimum already earns that tier.
    """
    rate = 0.0
    for minimum, tier_rate in BULK_TIERS:
        if qty > minimum:
            rate = tier_rate
    return rate


def coupon_rate(code):
    """Return the rate for a coupon code, or 0.0 when no code is given."""
    if not code:
        return 0.0
    try:
        return COUPONS[code.strip().upper()]
    except KeyError:
        raise UnknownCoupon(code)


def line_discount_rate(line, coupon=None, member=False):
    """Combine bulk, coupon and member discounts for one order line.

    The rates add up and are capped at MAX_TOTAL_DISCOUNT.
    """
    rate = 0.0
    if line.product.category not in NO_BULK_CATEGORIES:
        rate += bulk_discount_rate(line.qty)
    rate += coupon_rate(coupon)
    if member:
        rate += MEMBER_RATE
    return clamp(rate, 0.0, MAX_TOTAL_DISCOUNT)


def line_total(line, coupon=None, member=False):
    """Return what one order line costs after its discounts, before tax."""
    gross = line.product.unit_price * line.qty
    rate = line_discount_rate(line, coupon=coupon, member=member)
    return money(gross * (1 - rate))


def goods_total(lines, coupon=None, member=False):
    """Return the total of all lines after discounts, before tax and shipping."""
    return money(sum(line_total(line, coupon=coupon, member=member) for line in lines))


def tax_rate(region):
    """Return the sales tax rate for a region."""
    try:
        return TAX_RATES[region]
    except KeyError:
        raise UnknownRegion(region)


def tax_amount(amount, region):
    """Return the sales tax owed on an amount in a region."""
    return money(amount * tax_rate(region))


def price_breakdown(lines, region, coupon=None, member=False):
    """Return a dict with the goods total, the tax and their sum."""
    goods = goods_total(lines, coupon=coupon, member=member)
    tax = tax_amount(goods, region)
    return {"goods": goods, "tax": tax, "total": money(goods + tax)}


def savings(lines, coupon=None, member=False):
    """Return how much the discounts saved compared with list prices."""
    gross = sum(line.product.unit_price * line.qty for line in lines)
    return money(gross - goods_total(lines, coupon=coupon, member=member))


def describe_discounts(line, coupon=None, member=False):
    """Return a short human-readable list of the discounts on a line."""
    parts = []
    if line.product.category in NO_BULK_CATEGORIES:
        parts.append("no bulk discount for %s" % line.product.category)
    else:
        bulk = bulk_discount_rate(line.qty)
        if bulk:
            parts.append("bulk %d%%" % round(bulk * 100))
    if coupon:
        parts.append("coupon %s %d%%" % (coupon, round(coupon_rate(coupon) * 100)))
    if member:
        parts.append("member %d%%" % round(MEMBER_RATE * 100))
    return ", ".join(parts) if parts else "no discount"
