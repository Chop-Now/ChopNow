/**
 * A shop's sales over time, for the vendor Analytics screen: this week (one
 * bar a day), this month (four weekly bars) or the last 12 months.
 *
 * Pure functions, no database: the controller loads the shop's completed
 * orders for the window and hands them here. Days and months are Kigali time
 * (UTC+2, no daylight saving), so a pickup at 11 pm counts for the day the
 * shop lived it.
 *
 * "Sales" is what the shop receives (pricing.vendorAmount), falling back to
 * the items subtotal, and never includes the delivery fee. "Meals rescued" is
 * the stored impact net of refunds.
 */
const KIGALI_OFFSET_MS = 2 * 60 * 60 * 1000;
const DAY_MS = 24 * 60 * 60 * 1000;

const RANGES = ['week', 'month', 'year'];
const MONTHS = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const WEEKDAYS = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

/** A moment shifted so its UTC fields read as Kigali wall-clock time. */
const toKigali = (date) => new Date(date.getTime() + KIGALI_OFFSET_MS);
/** The inverse of toKigali. */
const fromKigali = (date) => new Date(date.getTime() - KIGALI_OFFSET_MS);

const startOfKigaliDay = (date) => {
  const k = toKigali(date);
  return fromKigali(new Date(Date.UTC(k.getUTCFullYear(), k.getUTCMonth(), k.getUTCDate())));
};

/**
 * The buckets of a range, oldest first: [{ label, start, end }] where start is
 * inclusive and end exclusive, both real instants.
 */
function bucketsFor(range, now = new Date()) {
  if (!RANGES.includes(range)) throw new Error(`Unknown range: ${range}`);
  const k = toKigali(now);

  if (range === 'week') {
    const today = startOfKigaliDay(now);
    const out = [];
    for (let i = 6; i >= 0; i -= 1) {
      const start = new Date(today.getTime() - i * DAY_MS);
      const end = new Date(start.getTime() + DAY_MS);
      out.push({ label: WEEKDAYS[toKigali(start).getUTCDay()], start, end });
    }
    return out;
  }

  if (range === 'month') {
    const y = k.getUTCFullYear();
    const m = k.getUTCMonth();
    const first = (day) => fromKigali(new Date(Date.UTC(y, m, day)));
    // W1 = days 1-7, W2 = 8-14, W3 = 15-21, W4 = 22 to the end of the month.
    return [
      { label: 'W1', start: first(1), end: first(8) },
      { label: 'W2', start: first(8), end: first(15) },
      { label: 'W3', start: first(15), end: first(22) },
      { label: 'W4', start: first(22), end: fromKigali(new Date(Date.UTC(y, m + 1, 1))) },
    ];
  }

  // year: the last 12 months, this month last
  const out = [];
  for (let i = 11; i >= 0; i -= 1) {
    const start = fromKigali(new Date(Date.UTC(k.getUTCFullYear(), k.getUTCMonth() - i, 1)));
    const end = fromKigali(new Date(Date.UTC(k.getUTCFullYear(), k.getUTCMonth() - i + 1, 1)));
    out.push({ label: MONTHS[toKigali(start).getUTCMonth()], start, end });
  }
  return out;
}

/** The whole window a range covers: { start, end }. */
function windowFor(range, now = new Date()) {
  const b = bucketsFor(range, now);
  return { start: b[0].start, end: b[b.length - 1].end };
}

/** When an order counts: the day it completed, else the day it was placed. */
const doneAt = (order) => {
  const t = order?.statusTimestamps?.completedAt || order?.createdAt;
  const d = t ? new Date(t) : null;
  return d && !Number.isNaN(d.getTime()) ? d : null;
};

/** What the shop receives for an order. */
const earnings = (order) => {
  const p = order?.pricing || {};
  const v = typeof p.vendorAmount === 'number' ? p.vendorAmount : p.subtotal;
  return typeof v === 'number' && Number.isFinite(v) ? v : 0;
};

/** Meals rescued by an order, net of any refund. */
const meals = (order) => {
  const i = order?.impact || {};
  const m = typeof i.meals === 'number' ? i.meals : 0;
  const reversed = typeof i.reversedFraction === 'number' ? i.reversedFraction : 0;
  return m * (1 - reversed);
};

/**
 * Totals and per-bucket figures from the shop's orders. Only completed orders
 * count; an order outside the window is ignored.
 *
 * @returns {{ range, totalSales, completedOrders, mealsRescued, buckets: {label, start, sales, orders}[] }}
 */
function buildSalesSeries(orders, range, now = new Date()) {
  const buckets = bucketsFor(range, now).map((b) => ({ ...b, sales: 0, orders: 0, meals: 0 }));

  for (const order of orders || []) {
    if (order?.status !== 'completed') continue;
    const when = doneAt(order);
    if (!when) continue;
    const hit = buckets.find((b) => when >= b.start && when < b.end);
    if (!hit) continue;
    hit.sales += earnings(order);
    hit.orders += 1;
    hit.meals += meals(order);
  }

  return {
    range,
    totalSales: Math.round(buckets.reduce((s, b) => s + b.sales, 0)),
    completedOrders: buckets.reduce((s, b) => s + b.orders, 0),
    mealsRescued: Math.round(buckets.reduce((s, b) => s + b.meals, 0)),
    buckets: buckets.map((b) => ({
      label: b.label,
      start: b.start.toISOString(),
      sales: Math.round(b.sales),
      orders: b.orders,
    })),
  };
}

module.exports = { RANGES, bucketsFor, windowFor, buildSalesSeries, toKigali, fromKigali };
