"""Shipping fees by region and parcel weight."""
from storehouse.util import money

# Base fee and fee per kilogram, by region.
RATES = {
    "IN": (40.0, 12.0),
    "US": (9.0, 2.5),
    "EU": (11.0, 3.0),
    "DUTYFREE": (0.0, 0.0),
}

# Goods totals at or above this ship for free.
FREE_SHIPPING_FROM = {
    "IN": 5000.0,
    "US": 150.0,
    "EU": 150.0,
}

# Parcels heavier than this are refused.
MAX_PARCEL_KG = 30.0

HEAVY_FROM_KG = 20.0
HEAVY_SURCHARGE = 1.25


class TooHeavy(Exception):
    """Raised when a parcel is above MAX_PARCEL_KG."""


class NoShippingTo(KeyError):
    """Raised when a region has no shipping rate."""


def billable_weight(weight_kg):
    """Round a weight up to the next half kilogram, with a minimum of 0.5 kg."""
    halves = int(weight_kg * 2)
    if halves < weight_kg * 2:
        halves += 1
    return max(0.5, halves / 2.0)


def ships_free(goods_total, region):
    """Return True when the goods total reaches the region's free-shipping level."""
    level = FREE_SHIPPING_FROM.get(region)
    return level is not None and goods_total >= level


def shipping_fee(weight_kg, region, goods_total=0.0):
    """Return the shipping fee for a parcel."""
    if region not in RATES:
        raise NoShippingTo(region)
    if weight_kg > MAX_PARCEL_KG:
        raise TooHeavy("%.1f kg is above the %.1f kg limit" % (weight_kg, MAX_PARCEL_KG))
    if ships_free(goods_total, region):
        return 0.0
    base, per_kg = RATES[region]
    fee = base + per_kg * billable_weight(weight_kg)
    if weight_kg >= HEAVY_FROM_KG:
        fee *= HEAVY_SURCHARGE
    return money(fee)


def delivery_days(region, express=False):
    """Return the promised delivery time in days."""
    days = {"IN": 4, "US": 5, "EU": 6, "DUTYFREE": 1}.get(region)
    if days is None:
        raise NoShippingTo(region)
    return max(1, days - 2) if express else days
