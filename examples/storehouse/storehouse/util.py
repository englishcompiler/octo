"""Small helpers shared by the storehouse modules."""
import itertools

_ids = itertools.count(1)


def money(value):
    """Round a money amount to two decimal places."""
    return round(value + 0.0, 2)


def next_id(prefix):
    """Return a new identifier such as ORD-0001."""
    return "%s-%04d" % (prefix, next(_ids))


def clamp(value, low, high):
    """Keep value inside the closed range low..high."""
    if low > high:
        raise ValueError("low must not be above high")
    return max(low, min(high, value))


def percent(part, whole):
    """Return part as a percentage of whole, or 0.0 when whole is zero."""
    if whole == 0:
        return 0.0
    return round(100.0 * part / whole, 1)
