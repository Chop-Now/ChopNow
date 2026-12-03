/**
 * Impact over time for one customer: the last 7 days, the last 12 months, or
 * every year so far. Reads the same stored, refund-adjusted order impact as
 * the totals (see controllers/analyticsController.js), bucketed by the day the
 * order completed.
 *
 * Days and months are counted in Kigali time (UTC+2, no daylight saving) so a
 * pickup at 11 pm lands on the day the customer lived it.
 */
const Order = require('../models/Order');

const KIGALI_OFFSET_MINUTES = 120;
const DAY_MS = 24 * 60 * 60 * 1000;

const COUNTED = { status: 'completed', 'impact.countedAt': { $exists: true } };
const COMPLETED_AT = { $ifNull: ['$statusTimestamps.completedAt', '$createdAt'] };
const NET = { $subtract: [1, { $ifNull: ['$impact.reversedFraction', 0] }] };
const net = (field) => ({ $multiply: [{ $ifNull: [field, 0] }, NET] });

const round0 = (n) => Math.round(n || 0);
const round1 = (n) => Math.round((n || 0) * 10) / 10;

const MONTHS = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const WEEKDAYS = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

/** A moment shifted so its UTC fields read as Kigali wall-clock time. */
const toKigali = (date) => new Date(date.getTime() + KIGALI_OFFSET_MINUTES * 60 * 1000);
/** The inverse of toKigali. */
const fromKigali = (date) => new Date(date.getTime() - KIGALI_OFFSET_MINUTES * 60 * 1000);

const groupSums = {
  meals: { $sum: net('$impact.meals') },
  kg: { $sum: net('$impact.kg') },
  co2e: { $sum: net('$impact.co2e') },
  water: { $sum: net('$impact.water') },
  orders: { $sum: 1 },
};

const bucket = (label, start, row = {}) => ({
  label,
  start: start.toISOString(),
  meals: round0(row.meals),
  kg: round1(row.kg),
  co2: round1(row.co2e),
  water: round0(row.water),
  orders: row.orders || 0,
});

const totalsOf = (buckets) => ({
  meals: buckets.reduce((s, b) => s + b.meals, 0),
  kg: round1(buckets.reduce((s, b) => s + b.kg, 0)),
  co2: round1(buckets.reduce((s, b) => s + b.co2, 0)),
  water: buckets.reduce((s, b) => s + b.water, 0),
  orders: buckets.reduce((s, b) => s + b.orders, 0),
});

async function aggregateBy(userId, since, unit) {
  const rows = await Order.aggregate([
    { $match: { ...COUNTED, customer: userId } },
    { $addFields: { doneAt: COMPLETED_AT } },
    ...(since ? [{ $match: { doneAt: { $gte: since } } }] : []),
    {
      $group: {
        _id: {
          $dateTrunc: {
            date: '$doneAt',
            unit,
            timezone: '+02:00',
          },
        },
        ...groupSums,
      },
    },
  ]);
  return new Map(rows.map((r) => [new Date(r._id).getTime(), r]));
}

/** The last 7 days, today last. */
async function weekSeries(userId, now = new Date()) {
  const k = toKigali(now);
  const todayStart = fromKigali(
    new Date(Date.UTC(k.getUTCFullYear(), k.getUTCMonth(), k.getUTCDate()))
  );
  const first = new Date(todayStart.getTime() - 6 * DAY_MS);
  const rows = await aggregateBy(userId, first, 'day');
  const buckets = [];
  for (let i = 0; i < 7; i++) {
    const start = new Date(first.getTime() + i * DAY_MS);
    buckets.push(bucket(WEEKDAYS[toKigali(start).getUTCDay()], start, rows.get(start.getTime())));
  }
  return { range: 'week', buckets, totals: totalsOf(buckets) };
}

/** The last 12 months, this month last. */
async function monthSeries(userId, now = new Date()) {
  const k = toKigali(now);
  const first = fromKigali(new Date(Date.UTC(k.getUTCFullYear(), k.getUTCMonth() - 11, 1)));
  const rows = await aggregateBy(userId, first, 'month');
  const buckets = [];
  for (let i = 0; i < 12; i++) {
    const start = fromKigali(new Date(Date.UTC(k.getUTCFullYear(), k.getUTCMonth() - 11 + i, 1)));
    buckets.push(bucket(MONTHS[toKigali(start).getUTCMonth()], start, rows.get(start.getTime())));
  }
  return { range: 'month', buckets, totals: totalsOf(buckets) };
}

/** Every calendar year from the first counted order to this year (at least this year). */
async function yearSeries(userId, now = new Date()) {
  const rows = await aggregateBy(userId, null, 'year');
  const thisYear = toKigali(now).getUTCFullYear();
  const earliest = [...rows.keys()].reduce(
    (min, t) => Math.min(min, toKigali(new Date(t)).getUTCFullYear()),
    thisYear
  );
  const buckets = [];
  for (let y = Math.max(earliest, thisYear - 9); y <= thisYear; y++) {
    const start = fromKigali(new Date(Date.UTC(y, 0, 1)));
    buckets.push(bucket(String(y), start, rows.get(start.getTime())));
  }
  return { range: 'year', buckets, totals: totalsOf(buckets) };
}

async function impactSeries(userId, range, now = new Date()) {
  if (range === 'week') return weekSeries(userId, now);
  if (range === 'year') return yearSeries(userId, now);
  return monthSeries(userId, now);
}

module.exports = { impactSeries, weekSeries, monthSeries, yearSeries };
