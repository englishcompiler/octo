"""Stock keeping: what is on hand, what is reserved for orders, and an audit log.

Units move through three states:
  on hand   -> physically in the warehouse
  reserved  -> promised to an order that has not shipped yet (still on hand)
  committed -> shipped; no longer on hand and no longer reserved
"""


class InsufficientStock(Exception):
    """Raised when an order asks for more units than can be promised."""

    def __init__(self, sku, wanted, free):
        Exception.__init__(self, "%s: wanted %d, only %d free" % (sku, wanted, free))
        self.sku = sku
        self.wanted = wanted
        self.free = free


class UnknownSku(KeyError):
    """Raised when a SKU has never been received."""


class Stock:
    def __init__(self, low_stock_level=5):
        self._on_hand = {}
        self._reserved = {}
        self._log = []
        self.low_stock_level = low_stock_level

    # ---- bookkeeping helpers -------------------------------------------

    def _check(self, sku):
        if sku not in self._on_hand:
            raise UnknownSku(sku)

    def _record(self, action, sku, qty, ref=None):
        self._log.append({"action": action, "sku": sku, "qty": qty, "ref": ref})

    # ---- reading the state ---------------------------------------------

    def on_hand(self, sku):
        """Units physically in the warehouse, reserved or not."""
        self._check(sku)
        return self._on_hand[sku]

    def reserved(self, sku):
        """Units promised to orders that have not shipped yet."""
        self._check(sku)
        return self._reserved.get(sku, 0)

    def available(self, sku):
        """Units that can still be promised to a new order.

        This is what is on hand minus what is already reserved.
        """
        self._check(sku)
        return self._on_hand[sku]

    def skus(self):
        return sorted(self._on_hand)

    def history(self, sku=None):
        """Return the audit log, optionally for one SKU only."""
        if sku is None:
            return list(self._log)
        return [entry for entry in self._log if entry["sku"] == sku]

    # ---- changing the state --------------------------------------------

    def receive(self, sku, qty):
        """Add units delivered by a supplier."""
        if qty < 1:
            raise ValueError("qty must be at least 1")
        self._on_hand[sku] = self._on_hand.get(sku, 0) + qty
        self._record("receive", sku, qty)

    def reserve(self, sku, qty, ref=None):
        """Promise units to an order. Raises InsufficientStock when too few are free."""
        if qty < 1:
            raise ValueError("qty must be at least 1")
        free = self.available(sku)
        if qty > free:
            raise InsufficientStock(sku, qty, free)
        self._reserved[sku] = self._reserved.get(sku, 0) + qty
        self._record("reserve", sku, qty, ref)

    def release(self, sku, qty, ref=None):
        """Give back units that were reserved, for example when an order is cancelled."""
        self._check(sku)
        held = self._reserved.get(sku, 0)
        if qty > held:
            raise ValueError("cannot release %d of %s, only %d reserved" % (qty, sku, held))
        self._reserved[sku] = held - qty
        self._record("release", sku, qty, ref)

    def commit(self, sku, qty, ref=None):
        """Ship reserved units: they leave the warehouse and the reservation ends."""
        self._check(sku)
        held = self._reserved.get(sku, 0)
        if qty > held:
            raise ValueError("cannot commit %d of %s, only %d reserved" % (qty, sku, held))
        self._reserved[sku] = held - qty
        self._on_hand[sku] -= qty
        self._record("commit", sku, qty, ref)

    def adjust(self, sku, new_on_hand, reason="stocktake"):
        """Set the on-hand count after a physical count."""
        self._check(sku)
        if new_on_hand < self._reserved.get(sku, 0):
            raise ValueError("count is below what is already reserved")
        delta = new_on_hand - self._on_hand[sku]
        self._on_hand[sku] = new_on_hand
        self._record("adjust", sku, delta, reason)

    # ---- reports ---------------------------------------------------------

    def low_stock(self):
        """Return the SKUs whose free units are at or below the low stock level."""
        return [sku for sku in self.skus() if self.available(sku) <= self.low_stock_level]

    def snapshot(self):
        """Return a dict of sku -> (on hand, reserved, available)."""
        return {sku: (self.on_hand(sku), self.reserved(sku), self.available(sku)) for sku in self.skus()}

    def reserve_all(self, wanted, ref=None):
        """Reserve several SKUs at once, or none of them.

        `wanted` is a dict of sku -> qty. If any SKU is short, every
        reservation made by this call is released again before the error is raised.
        """
        done = []
        try:
            for sku in sorted(wanted):
                self.reserve(sku, wanted[sku], ref)
                done.append(sku)
        except (InsufficientStock, UnknownSku):
            for sku in done:
                self.release(sku, wanted[sku], ref)
            raise
