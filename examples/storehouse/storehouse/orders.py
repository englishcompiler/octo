"""Placing and cancelling orders. This ties pricing, stock and shipping together."""
from storehouse import pricing, shipping
from storehouse.inventory import InsufficientStock
from storehouse.models import Order, OrderLine
from storehouse.util import next_id


class OrderRejected(Exception):
    """Raised when an order cannot be accepted. `reason` says why."""

    def __init__(self, reason, detail=""):
        Exception.__init__(self, "%s %s" % (reason, detail))
        self.reason = reason
        self.detail = detail


class OrderBook:
    def __init__(self, catalog, stock):
        self.catalog = dict(catalog)
        self.stock = stock
        self.orders = {}

    def _lines(self, items):
        lines = []
        for sku, qty in items:
            if sku not in self.catalog:
                raise OrderRejected("unknown-product", sku)
            lines.append(OrderLine(self.catalog[sku], qty))
        return lines

    def quote(self, items, region, coupon=None, member=False):
        """Return the price of an order without placing it or touching stock."""
        lines = self._lines(items)
        goods = pricing.goods_total(lines, coupon=coupon, member=member)
        weight = sum(line.weight_kg for line in lines)
        fee = shipping.shipping_fee(weight, region, goods_total=goods)
        tax = pricing.tax_amount(goods, region)
        return {"goods": goods, "shipping": fee, "tax": tax, "total": round(goods + fee + tax, 2)}

    def place(self, customer, items, region, coupon=None, member=False):
        """Price the order, reserve its stock and store it. Returns the Order."""
        lines = self._lines(items)
        order = Order(next_id("ORD"), customer, lines, region)
        wanted = {}
        for line in lines:
            wanted[line.product.sku] = wanted.get(line.product.sku, 0) + line.qty
        try:
            self.stock.reserve_all(wanted, ref=order.order_id)
        except InsufficientStock as err:
            raise OrderRejected("out-of-stock", err.sku)
        price = self.quote(items, region, coupon=coupon, member=member)
        order.goods_total = price["goods"]
        order.shipping_fee = price["shipping"]
        order.tax = price["tax"]
        order.status = "placed"
        self.orders[order.order_id] = order
        return order

    def cancel(self, order_id):
        """Cancel a placed order and give its stock back."""
        order = self.orders[order_id]
        if order.status != "placed":
            raise OrderRejected("not-cancellable", order.status)
        for line in order.lines:
            self.stock.release(line.product.sku, line.qty, ref=order_id)
        order.status = "cancelled"
        return order

    def ship(self, order_id):
        """Ship a placed order: its reserved units leave the warehouse."""
        order = self.orders[order_id]
        if order.status != "placed":
            raise OrderRejected("not-shippable", order.status)
        for line in order.lines:
            self.stock.commit(line.product.sku, line.qty, ref=order_id)
        order.status = "shipped"
        return order

    def open_orders(self):
        return [o for o in self.orders.values() if o.status == "placed"]
