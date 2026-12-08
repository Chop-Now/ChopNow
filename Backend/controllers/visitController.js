/**
 * Website visitor analytics: storing page views, and the admin views of them
 * (live visitors, visit history, and the dashboard's day-by-day site stats).
 *
 * Days are Kigali days (the platform's time zone), like the rest of analytics.
 */
const VisitEvent = require('../models/VisitEvent');
const Order = require('../models/Order');
const User = require('../models/User');
const Business = require('../models/Business');
const Dispute = require('../models/Dispute');
const Payout = require('../models/Payout');
const RefundRequest = require('../models/RefundRequest');
const liveVisitors = require('../utils/liveVisitors');
const { describeRequest, referrerHost } = require('../utils/clientInfo');
const { toKigali, fromKigali } = require('../utils/salesSeries');
const logger = require('../utils/logger');

const TZ = 'Africa/Kigali';
const DAY = 24 * 60 * 60 * 1000;
const TYPES = ['pageview', 'add_to_cart', 'checkout'];
const DEVICES = ['mobile', 'tablet', 'desktop', 'tv'];
const ID = /^[A-Za-z0-9_-]{8,64}$/;
const DATE = /^\d{4}-\d{2}-\d{2}$/;

// Our own sites, so internal navigation is not reported as a referrer.
const OWN_HOSTS = ['chopnow.app', 'www.chopnow.app', 'localhost:5173', 'localhost:5199'];

// Orders that were really placed (paid, or cash confirmed) and not cancelled.
const PLACED = [
  'paid',
  'confirmed',
  'preparing',
  'ready_for_pickup',
  'out_for_delivery',
  'completed',
];
const TO_FULFIL = ['paid', 'confirmed', 'preparing', 'ready_for_pickup'];

const badRequest = (res, message) => res.status(400).json({ success: false, message });

// ---------------------------------------------------------------------------
// POST /api/events  (public, rate limited)
// ---------------------------------------------------------------------------
const recordEvent = async (req, res) => {
  const b = req.body || {};
  if (!TYPES.includes(b.type)) return badRequest(res, 'Unknown event type');
  if (typeof b.visitorId !== 'string' || !ID.test(b.visitorId)) {
    return badRequest(res, 'Bad visitor id');
  }
  if (typeof b.sessionId !== 'string' || !ID.test(b.sessionId)) {
    return badRequest(res, 'Bad session id');
  }
  if (typeof b.path !== 'string' || !b.path.startsWith('/') || b.path.length > 300) {
    return badRequest(res, 'Bad path');
  }
  // The dashboards are not part of the website's traffic.
  const path = liveVisitors.cleanPath(b.path);
  if (/^\/(admin|dashboard|rider-dashboard)(\/|$)/.test(path)) return res.status(204).end();

  const info = describeRequest(req.headers, b.hints);
  try {
    await VisitEvent.create({
      type: b.type,
      visitorId: b.visitorId,
      sessionId: b.sessionId,
      path,
      referrer: referrerHost(b.referrer, OWN_HOSTS),
      ...info,
    });
  } catch (err) {
    // Analytics must never break the website: log and move on.
    logger.warn({ err }, 'Could not store a visit event');
  }
  return res.status(204).end();
};

// ---------------------------------------------------------------------------
// Date ranges
// ---------------------------------------------------------------------------
const kigaliMidnight = (ymd) => {
  const [y, m, d] = ymd.split('-').map(Number);
  return fromKigali(new Date(Date.UTC(y, m - 1, d)));
};
const kigaliDay = (date) => toKigali(date).toISOString().slice(0, 10);

/**
 * { days } or { from, to } (YYYY-MM-DD, inclusive) -> the period and the equally
 * long period right before it. `end` is exclusive. Returns { error } when invalid.
 */
const resolveRange = (q = {}) => {
  let start;
  let end;
  if (q.from || q.to) {
    if (!DATE.test(q.from || '') || !DATE.test(q.to || '')) {
      return { error: 'from and to must be YYYY-MM-DD' };
    }
    if (q.from > q.to) return { error: 'from must be before to' };
    start = kigaliMidnight(q.from);
    end = new Date(kigaliMidnight(q.to).getTime() + DAY);
    if (Number.isNaN(start.getTime()) || Number.isNaN(end.getTime())) return { error: 'Bad date' };
    if (end - start > 366 * DAY) return { error: 'Pick at most a year' };
  } else {
    const days = q.days === undefined ? 30 : Number(q.days);
    if (!Number.isInteger(days) || days < 1 || days > 366) {
      return { error: 'days must be 1 to 366' };
    }
    end = new Date(kigaliMidnight(kigaliDay(new Date())).getTime() + DAY);
    start = new Date(end.getTime() - days * DAY);
  }
  const length = end - start;
  return { start, end, prevStart: new Date(start - length), prevEnd: start };
};

const dayList = (start, end) => {
  const out = [];
  for (let t = start.getTime(); t < end.getTime(); t += DAY) out.push(kigaliDay(new Date(t)));
  return out;
};

const ratio = (a, b) => (b ? a / b : 0);
const dayKey = (field) => ({ $dateToString: { format: '%Y-%m-%d', date: field, timezone: TZ } });

// ---------------------------------------------------------------------------
// Site stats (GET /api/analytics/admin/site-stats)
// ---------------------------------------------------------------------------
async function totals(start, end) {
  const [orders, visits, users] = await Promise.all([
    Order.aggregate([
      { $match: { createdAt: { $gte: start, $lt: end }, status: { $in: PLACED } } },
      {
        $group: {
          _id: null,
          sales: { $sum: { $ifNull: ['$pricing.subtotal', 0] } },
          orders: { $sum: 1 },
          customers: { $addToSet: '$customer' },
        },
      },
    ]),
    VisitEvent.aggregate([
      { $match: { createdAt: { $gte: start, $lt: end } } },
      {
        $group: {
          _id: '$sessionId',
          visitor: { $first: '$visitorId' },
          added: { $max: { $cond: [{ $eq: ['$type', 'add_to_cart'] }, 1, 0] } },
          checkout: { $max: { $cond: [{ $eq: ['$type', 'checkout'] }, 1, 0] } },
        },
      },
      {
        $group: {
          _id: null,
          sessions: { $sum: 1 },
          visitors: { $addToSet: '$visitor' },
          added: { $sum: '$added' },
          checkout: { $sum: '$checkout' },
        },
      },
      {
        $project: {
          sessions: 1,
          added: 1,
          checkout: 1,
          visitors: { $size: '$visitors' },
        },
      },
    ]),
    User.countDocuments({ createdAt: { $gte: start, $lt: end } }),
  ]);
  const o = orders[0] || { sales: 0, orders: 0, customers: [] };
  const v = visits[0] || { sessions: 0, visitors: 0, added: 0, checkout: 0 };

  // Returning customers: ordered in this period and also before it.
  let returning = 0;
  if (o.customers.length) {
    const before = await Order.distinct('customer', {
      customer: { $in: o.customers },
      createdAt: { $lt: start },
      status: { $in: PLACED },
    });
    returning = before.length;
  }

  return {
    sales: Math.round(o.sales),
    orders: o.orders,
    sessions: v.sessions,
    visitors: v.visitors,
    newUsers: users,
    aov: Math.round(ratio(o.sales, o.orders)),
    conversion: ratio(o.orders, v.sessions),
    returningRate: ratio(returning, o.customers.length),
    funnel: {
      sessions: v.sessions,
      addedToCart: v.added,
      checkoutReached: v.checkout,
      ordered: o.orders,
    },
  };
}

async function daily(start, end) {
  const [orders, visits, users] = await Promise.all([
    Order.aggregate([
      { $match: { createdAt: { $gte: start, $lt: end }, status: { $in: PLACED } } },
      {
        $group: {
          _id: dayKey('$createdAt'),
          sales: { $sum: { $ifNull: ['$pricing.subtotal', 0] } },
          orders: { $sum: 1 },
        },
      },
    ]),
    VisitEvent.aggregate([
      { $match: { createdAt: { $gte: start, $lt: end } } },
      {
        $group: {
          _id: dayKey('$createdAt'),
          sessions: { $addToSet: '$sessionId' },
          visitors: { $addToSet: '$visitorId' },
        },
      },
      { $project: { sessions: { $size: '$sessions' }, visitors: { $size: '$visitors' } } },
    ]),
    User.aggregate([
      { $match: { createdAt: { $gte: start, $lt: end } } },
      { $group: { _id: dayKey('$createdAt'), n: { $sum: 1 } } },
    ]),
  ]);
  const byDay = (rows) => new Map(rows.map((r) => [r._id, r]));
  const o = byDay(orders);
  const v = byDay(visits);
  const u = byDay(users);
  return dayList(start, end).map((date) => {
    const sales = Math.round(o.get(date)?.sales || 0);
    const count = o.get(date)?.orders || 0;
    const sessions = v.get(date)?.sessions || 0;
    return {
      date,
      sales,
      orders: count,
      sessions,
      visitors: v.get(date)?.visitors || 0,
      newUsers: u.get(date)?.n || 0,
      aov: Math.round(ratio(sales, count)),
      conversion: ratio(count, sessions),
    };
  });
}

// `field` is one of the fixed names passed below, never user input.
const breakdown = (field, start, end, limit = 8) =>
  VisitEvent.aggregate([
    { $match: { type: 'pageview', createdAt: { $gte: start, $lt: end } } },
    { $group: { _id: { k: `$${field}`, s: '$sessionId' } } },
    { $group: { _id: '$_id.k', sessions: { $sum: 1 } } },
    { $sort: { sessions: -1 } },
    { $limit: limit },
    { $project: { _id: 0, name: { $ifNull: ['$_id', 'Unknown'] }, sessions: 1 } },
  ]);

const getSiteStats = async (req, res) => {
  const range = resolveRange(req.query);
  if (range.error) return badRequest(res, range.error);
  const { start, end, prevStart, prevEnd } = range;
  try {
    const [
      current,
      previous,
      series,
      prevSeries,
      topPages,
      countries,
      devices,
      models,
      systems,
      referrers,
      queue,
    ] = await Promise.all([
      totals(start, end),
      totals(prevStart, prevEnd),
      daily(start, end),
      daily(prevStart, prevEnd),
      breakdown('path', start, end),
      breakdown('country', start, end),
      breakdown('device', start, end, 5),
      breakdown('deviceName', start, end),
      breakdown('os', start, end),
      breakdown('referrer', start, end),
      Promise.all([
        Order.countDocuments({ status: { $in: TO_FULFIL } }),
        Order.countDocuments({ status: 'pending_payment' }),
        Business.countDocuments({ 'verification.status': 'pending' }),
        Dispute.countDocuments({ status: { $in: ['open', 'under_review', 'escalated'] } }),
        Payout.countDocuments({ status: 'requested' }),
        RefundRequest.countDocuments({ status: 'pending_manual' }),
      ]),
    ]);
    return res.json({
      success: true,
      // Kigali calendar days, inclusive.
      range: {
        from: kigaliDay(start),
        to: kigaliDay(new Date(end - 1)),
        prevFrom: kigaliDay(prevStart),
        prevTo: kigaliDay(new Date(prevEnd - 1)),
      },
      current,
      previous,
      // The previous period lined up day by day with this one.
      series: series.map((d, i) => ({ ...d, prev: prevSeries[i] ?? null })),
      topPages,
      countries,
      devices,
      deviceModels: models,
      operatingSystems: systems,
      referrers,
      queue: {
        ordersToFulfil: queue[0],
        awaitingPayment: queue[1],
        vendorApplications: queue[2],
        openDisputes: queue[3],
        payoutRequests: queue[4],
        refundsToSend: queue[5],
      },
    });
  } catch (err) {
    logger.error({ err }, 'Site stats failed');
    return res.status(500).json({ success: false, message: 'Could not load site stats' });
  }
};

// ---------------------------------------------------------------------------
// GET /api/analytics/admin/live
// ---------------------------------------------------------------------------
const getLiveVisitors = (req, res) => res.json({ success: true, ...liveVisitors.snapshot() });

// ---------------------------------------------------------------------------
// GET /api/analytics/admin/visits  - one row per session, newest first
// ---------------------------------------------------------------------------
const getVisits = async (req, res) => {
  const range = resolveRange(req.query);
  if (range.error) return badRequest(res, range.error);
  const limit = req.query.limit === undefined ? 50 : Number(req.query.limit);
  const offset = req.query.offset === undefined ? 0 : Number(req.query.offset);
  if (!Number.isInteger(limit) || limit < 1 || limit > 100) {
    return badRequest(res, 'limit must be 1 to 100');
  }
  if (!Number.isInteger(offset) || offset < 0 || offset > 100000) {
    return badRequest(res, 'Bad offset');
  }
  const { country, device, path } = req.query;
  if (country !== undefined && !/^[A-Z]{2}$/.test(country)) return badRequest(res, 'Bad country');
  if (device !== undefined && !DEVICES.includes(device)) return badRequest(res, 'Bad device');
  if (
    path !== undefined &&
    (typeof path !== 'string' || !path.startsWith('/') || path.length > 300)
  ) {
    return badRequest(res, 'Bad path');
  }

  const { start, end } = range;
  const filter = {};
  if (country) filter.country = country;
  if (device) filter.device = device;
  if (path) filter.pages = path;

  try {
    const [result] = await VisitEvent.aggregate([
      { $match: { createdAt: { $gte: start, $lt: end } } },
      { $sort: { createdAt: 1 } },
      {
        $group: {
          _id: '$sessionId',
          visitorId: { $first: '$visitorId' },
          startedAt: { $first: '$createdAt' },
          lastAt: { $last: '$createdAt' },
          country: { $first: '$country' },
          device: { $first: '$device' },
          browser: { $first: '$browser' },
          os: { $first: '$os' },
          deviceName: { $first: '$deviceName' },
          referrers: { $push: '$referrer' },
          pages: { $push: { $cond: [{ $eq: ['$type', 'pageview'] }, '$path', '$$REMOVE'] } },
          addedToCart: { $max: { $cond: [{ $eq: ['$type', 'add_to_cart'] }, true, false] } },
          checkout: { $max: { $cond: [{ $eq: ['$type', 'checkout'] }, true, false] } },
        },
      },
      { $match: { 'pages.0': { $exists: true }, ...filter } },
      { $sort: { lastAt: -1 } },
      {
        $facet: {
          total: [{ $count: 'n' }],
          rows: [{ $skip: offset }, { $limit: limit }],
        },
      },
    ]).allowDiskUse(true);

    const rows = result?.rows || [];
    // Returning: the same browser had visited before this period.
    const seenBefore = new Set(
      rows.length
        ? await VisitEvent.distinct('visitorId', {
            visitorId: { $in: rows.map((r) => r.visitorId) },
            createdAt: { $lt: start },
          })
        : []
    );

    return res.json({
      success: true,
      total: result?.total?.[0]?.n || 0,
      visits: rows.map((r) => ({
        startedAt: r.startedAt,
        lastAt: r.lastAt,
        country: r.country,
        device: r.device,
        browser: r.browser,
        os: r.os,
        deviceName: r.deviceName,
        referrer: r.referrers.find(Boolean) || null,
        pages: r.pages.slice(0, 50),
        addedToCart: r.addedToCart,
        checkout: r.checkout,
        returning: seenBefore.has(r.visitorId),
      })),
    });
  } catch (err) {
    logger.error({ err }, 'Visit history failed');
    return res.status(500).json({ success: false, message: 'Could not load visits' });
  }
};

module.exports = { recordEvent, getSiteStats, getLiveVisitors, getVisits, resolveRange };
