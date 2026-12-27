"""Plain data records used across the storehouse."""


class Product:
    def __init__(self, sku, name, unit_price, weight_kg, category="general"):
        if unit_price < 0:
            raise ValueError("unit_price must not be negative")
        if weight_kg <= 0:
            raise ValueError("weight_kg must be positive")
        self.sku = sku
        self.name = name
        self.unit_price = unit_price
        self.weight_kg = weight_kg
        self.category = category

    def __repr__(self):
        return "Product(%r, %r)" % (self.sku, self.name)


class OrderLine:
    def __init__(self, product, qty):
        if qty < 1:
            raise ValueError("qty must be at least 1")
        self.product = product
        self.qty = qty

    @property
    def weight_kg(self):
        return self.product.weight_kg * self.qty


class Order:
    def __init__(self, order_id, customer, lines, region):
        self.order_id = order_id
        self.customer = customer
        self.lines = list(lines)
        self.region = region
        self.status = "new"
        self.goods_total = 0.0
        self.shipping_fee = 0.0
        self.tax = 0.0

    @property
    def total(self):
        return round(self.goods_total + self.shipping_fee + self.tax, 2)

    @property
    def weight_kg(self):
        return sum(line.weight_kg for line in self.lines)
