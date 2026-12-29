const request = require('supertest');

// A stand-in for Redis, so the cache rules are tested without a Redis server
const mockStore = new Map();
jest.mock('../config/redis', () => {
  const actual = jest.requireActual('../config/redis');
  return {
    ...actual,
    isAvailable: () => true,
    get: async (key) => mockStore.get(key) ?? null,
    set: async (key, value) => {
      mockStore.set(key, JSON.parse(JSON.stringify(value)));
      return true;
    },
  };
});

const app = require('./app');
const Business = require('../models/Business');
const { createBusinessOwnerWithBusiness } = require('./fixtures');

const bearer = (token) => ({ Authorization: `Bearer ${token}` });

describe('what the public can see about a shop', () => {
  beforeEach(() => mockStore.clear());

  it('never includes its balance or last payout date', async () => {
    const { business } = await createBusinessOwnerWithBusiness();
    await Business.updateOne(
      { _id: business._id },
      { 'stats.balance': 12000, 'stats.lastPayoutRequestedAt': new Date(), 'stats.totalOrders': 3 }
    );

    const list = await request(app).get('/api/v1/businesses');
    const one = await request(app).get(`/api/v1/businesses/${business._id}`);

    for (const shop of [list.body.businesses[0], one.body]) {
      expect(shop.stats.balance).toBeUndefined();
      expect(shop.stats.lastPayoutRequestedAt).toBeUndefined();
      expect(shop.stats.totalOrders).toBe(3);
    }
  });

  it("never serves an owner's private view from the shared cache", async () => {
    const { business, token } = await createBusinessOwnerWithBusiness({
      payoutInfo: { preferredMethod: 'bank', bankName: 'BK', accountNumber: '0001234567890' },
    });
    await Business.updateOne({ _id: business._id }, { 'stats.balance': 12000 });
    const url = `/api/v1/businesses/${business._id}`;

    const owner = await request(app).get(url).set(bearer(token));
    expect(owner.body.payoutInfo).toBeDefined();
    expect(owner.body.stats.balance).toBe(12000);

    const visitor = await request(app).get(url);
    expect(visitor.body.payoutInfo).toBeUndefined();
    expect(visitor.body.stats.balance).toBeUndefined();
  });
});
