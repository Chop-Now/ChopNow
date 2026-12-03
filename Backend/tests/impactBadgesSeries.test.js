/**
 * Impact badges (with the day each was earned) and impact over time
 * (last 7 days / 12 months / every year). Both are read from the same stored,
 * refund-adjusted order impact as the totals, so they can never disagree.
 */
const request = require('supertest');
const app = require('./app');
const Order = require('../models/Order');
const { standingsFor } = require('../services/impactBadgeService');
const {
  createConsumer,
  createBusinessOwnerWithBusiness,
  createListing,
  placePaidOrder,
  completeOrder,
} = require('./fixtures');

const MEALS = 'meals';

/** One paid, completed order of `quantity` meals for `consumer`, completed at `doneAt`. */
async function completedFor({ consumerToken, vendorToken, business }, quantity, doneAt) {
  const listing = await createListing(business, {
    category: MEALS,
    pricing: { price: 4000, currency: 'RWF' },
    inventory: { quantity: 100 },
  });
  const { order } = await placePaidOrder(consumerToken, listing, { quantity });
  const res = await completeOrder(order._id, vendorToken);
  expect(res.status).toBe(200);
  if (doneAt) {
    await Order.updateOne({ _id: order._id }, { 'statusTimestamps.completedAt': doneAt });
  }
  return order;
}

async function setup() {
  const { token: vendorToken, business } = await createBusinessOwnerWithBusiness();
  const { token: consumerToken, user } = await createConsumer();
  return { vendorToken, business, consumerToken, user };
}

const get = (path, token) => {
  const r = request(app).get(path);
  return token ? r.set('Authorization', `Bearer ${token}`) : r;
};

describe('standingsFor (pure)', () => {
  const day = (n) => new Date(Date.UTC(2026, 0, n));

  it('earns each badge on the order that carried the running total past its target', () => {
    const standings = standingsFor([
      { doneAt: day(1), meals: 1, co2e: 2 },
      { doneAt: day(5), meals: 10, co2e: 20 },
      { doneAt: day(9), meals: 10, co2e: 30 },
    ]);
    const by = Object.fromEntries(standings.map((s) => [s.id, s]));
    expect(by.first_rescue.earnedAt).toEqual(day(1));
    expect(by.food_waste_warrior.earnedAt).toEqual(day(9)); // 1 + 10 + 10 = 21
    expect(by.carbon_crusader.earnedAt).toEqual(day(9)); // 2 + 20 + 30 = 52
    expect(by.kigali_legend.earned).toBe(false);
    expect(by.kigali_legend.earnedAt).toBeNull();
    expect(by.kigali_legend.value).toBe(21);
    expect(by.kigali_legend.percent).toBe(21);
  });

  it('has nothing earned for nobody, and never says 100% before a badge is earned', () => {
    const none = standingsFor([]);
    expect(none.every((s) => !s.earned && s.value === 0 && s.percent === 0)).toBe(true);
    const almost = standingsFor([{ doneAt: day(1), meals: 19.9, co2e: 0 }]);
    expect(almost.find((s) => s.id === 'food_waste_warrior').percent).toBe(99);
    expect(almost.find((s) => s.id === 'food_waste_warrior').earned).toBe(false);
  });
});

describe('GET /api/v1/analytics/impact/badges', () => {
  it('needs a signed-in person', async () => {
    expect((await get('/api/v1/analytics/impact/badges')).status).toBe(401);
  });

  it('is all to-do for someone with no completed orders', async () => {
    const { consumerToken } = await setup();
    const res = await get('/api/v1/analytics/impact/badges', consumerToken);
    expect(res.status).toBe(200);
    expect(res.body.badges.map((b) => b.id)).toEqual([
      'first_rescue',
      'food_waste_warrior',
      'carbon_crusader',
      'kigali_legend',
    ]);
    expect(res.body.badges.every((b) => b.earned === false && b.earnedAt === null)).toBe(true);
  });

  it('earns badges from real completed orders and dates them by completion', async () => {
    const ctx = await setup();
    const first = new Date('2026-03-01T10:00:00Z');
    const second = new Date('2026-03-20T10:00:00Z');
    await completedFor(ctx, 1, first);
    await completedFor(ctx, 19, second);

    const res = await get('/api/v1/analytics/impact/badges', ctx.consumerToken);
    expect(res.status).toBe(200);
    const by = Object.fromEntries(res.body.badges.map((b) => [b.id, b]));
    expect(by.first_rescue.earned).toBe(true);
    expect(new Date(by.first_rescue.earnedAt)).toEqual(first);
    expect(by.food_waste_warrior.earned).toBe(true);
    expect(new Date(by.food_waste_warrior.earnedAt)).toEqual(second);
    expect(by.food_waste_warrior.value).toBe(20);
    expect(by.kigali_legend.earned).toBe(false);
    expect(by.kigali_legend.percent).toBe(20);
  });

  it("never counts someone else's orders", async () => {
    const ctx = await setup();
    await completedFor(ctx, 5);
    const { token: other } = await createConsumer();
    const res = await get('/api/v1/analytics/impact/badges', other);
    expect(res.body.badges.every((b) => !b.earned && b.value === 0)).toBe(true);
  });

  it('agrees with the impact totals', async () => {
    const ctx = await setup();
    await completedFor(ctx, 3);
    const totals = await get('/api/v1/analytics/impact/my', ctx.consumerToken);
    const badges = await get('/api/v1/analytics/impact/badges', ctx.consumerToken);
    const legend = badges.body.badges.find((b) => b.id === 'kigali_legend');
    expect(legend.value).toBe(totals.body.mealsRescued);
    const carbon = badges.body.badges.find((b) => b.id === 'carbon_crusader');
    expect(carbon.value).toBeCloseTo(totals.body.co2Saved, 1);
  });
});

describe('GET /api/v1/analytics/impact/series', () => {
  it('needs a signed-in person and a known range', async () => {
    expect((await get('/api/v1/analytics/impact/series')).status).toBe(401);
    const { consumerToken } = await setup();
    expect((await get('/api/v1/analytics/impact/series?range=decade', consumerToken)).status).toBe(
      400
    );
  });

  it('week: seven days, today last, with an order on the day it completed', async () => {
    const ctx = await setup();
    const now = Date.now();
    await completedFor(ctx, 2, new Date(now));
    await completedFor(ctx, 3, new Date(now - 3 * 24 * 60 * 60 * 1000));
    await completedFor(ctx, 9, new Date(now - 20 * 24 * 60 * 60 * 1000)); // outside the week

    const res = await get('/api/v1/analytics/impact/series?range=week', ctx.consumerToken);
    expect(res.status).toBe(200);
    expect(res.body.range).toBe('week');
    expect(res.body.buckets).toHaveLength(7);
    expect(res.body.buckets[6].meals).toBe(2);
    expect(res.body.buckets[3].meals).toBe(3);
    expect(res.body.totals.meals).toBe(5);
    expect(res.body.buckets[6].co2).toBeGreaterThan(0);
    expect(res.body.estimated).toBe(true);
    const labels = res.body.buckets.map((b) => b.label);
    expect(labels.every((l) => ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'].includes(l))).toBe(
      true
    );
  });

  it('month (the default): twelve months, this month last', async () => {
    const ctx = await setup();
    await completedFor(ctx, 4, new Date());
    const res = await get('/api/v1/analytics/impact/series', ctx.consumerToken);
    expect(res.status).toBe(200);
    expect(res.body.range).toBe('month');
    expect(res.body.buckets).toHaveLength(12);
    expect(res.body.buckets[11].meals).toBe(4);
    expect(res.body.totals.meals).toBe(4);
  });

  it('month matches the monthlyData the totals endpoint already gives', async () => {
    const ctx = await setup();
    await completedFor(ctx, 2, new Date());
    await completedFor(ctx, 5, new Date(Date.now() - 70 * 24 * 60 * 60 * 1000));
    const mine = await get('/api/v1/analytics/impact/my', ctx.consumerToken);
    const series = await get('/api/v1/analytics/impact/series?range=month', ctx.consumerToken);
    expect(series.body.buckets.map((b) => b.meals)).toEqual(
      mine.body.monthlyData.map((m) => m.meals)
    );
  });

  it('year: every year from the first order to this one', async () => {
    const ctx = await setup();
    const thisYear = new Date().getUTCFullYear();
    await completedFor(ctx, 2, new Date(Date.UTC(thisYear - 2, 5, 15, 12)));
    await completedFor(ctx, 3, new Date());
    const res = await get('/api/v1/analytics/impact/series?range=year', ctx.consumerToken);
    expect(res.status).toBe(200);
    expect(res.body.buckets.map((b) => b.label)).toEqual([
      String(thisYear - 2),
      String(thisYear - 1),
      String(thisYear),
    ]);
    expect(res.body.buckets.map((b) => b.meals)).toEqual([2, 0, 3]);
    expect(res.body.totals.meals).toBe(5);
  });

  it('year with no orders is just this year, empty', async () => {
    const { consumerToken } = await setup();
    const res = await get('/api/v1/analytics/impact/series?range=year', consumerToken);
    expect(res.body.buckets).toHaveLength(1);
    expect(res.body.buckets[0].meals).toBe(0);
  });

  it("never includes someone else's orders", async () => {
    const ctx = await setup();
    await completedFor(ctx, 6, new Date());
    const { token: other } = await createConsumer();
    const res = await get('/api/v1/analytics/impact/series?range=week', other);
    expect(res.body.totals.meals).toBe(0);
  });
});
