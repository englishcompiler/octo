"""Read-only summaries for the back office."""
from storehouse.util import money, percent


def sales_by_region(orders):
    """Return a dict of region -> total value of placed and shipped orders."""
    out = {}
    for order in orders:
        if order.status in ("placed", "shipped"):
            out[order.region] = money(out.get(order.region, 0.0) + order.total)
    return out


def units_by_sku(orders):
    """Return a dict of sku -> units sold in placed and shipped orders."""
    out = {}
    for order in orders:
        if order.status not in ("placed", "shipped"):
            continue
        for line in order.lines:
            out[line.product.sku] = out.get(line.product.sku, 0) + line.qty
    return out


def top_products(orders, count=3):
    """Return the best selling SKUs as (sku, units), most units first."""
    units = units_by_sku(orders)
    ranked = sorted(units.items(), key=lambda pair: (-pair[1], pair[0]))
    return ranked[:count]


def cancel_rate(orders):
    """Return the share of orders that were cancelled, as a percentage."""
    orders = list(orders)
    cancelled = sum(1 for order in orders if order.status == "cancelled")
    return percent(cancelled, len(orders))


def stock_cover(stock, orders):
    """Return a dict of sku -> free units left per unit sold, None when nothing sold."""
    units = units_by_sku(orders)
    out = {}
    for sku in stock.skus():
        sold = units.get(sku, 0)
        out[sku] = round(stock.available(sku) / float(sold), 2) if sold else None
    return out
