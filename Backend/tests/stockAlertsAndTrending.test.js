/**
 * "Notify me when available" and "trending searches".
 */
const request = require('supertest');
const app = require('./app');
const Listing = require('../models/Listing');
const Notification = require('../models/Notification');
const StockAlert = require('../models/StockAlert');
const SearchTerm = require('../models/SearchTerm');
const { cleanTerm, trendingTerms, recordSearch } = require('../services/searchTermService');
const { notifyBackInStock } = require('../services/stockAlertService');
const {
  createConsumer,
  createBusinessOwnerWithBusiness,
  createListing,
  enableCashPayments,
  eventually,
} = require('./fixtures');

const auth = (r, token) => r.set('Authorization', `Bearer ${token}`);
const notifyUrl = (listing) => `/api/v1/listings/${listing._id}/notify-me`;

async function soldOut() {
  const vendor = await createBusinessOwnerWithBusiness();
  const listing = await createListing(vendor.business, {
    title: 'Sourdough',
    inventory: { quantity: 0 },
    status: 'sold_out',
  });
  const { token, user } = await createConsumer();
  return { ...vendor, listing, token, user };
}

describe('notify me when available', () => {
  it('needs a signed-in person', async () => {
    const { listing } = await soldOut();
    expect((await request(app).post(notifyUrl(listing))).status).toBe(401);
    expect((await request(app).get(notifyUrl(listing))).status).toBe(401);
    expect((await request(app).delete(notifyUrl(listing))).status).toBe(401);
  });

  it('subscribes, says so, and unsubscribes; asking twice is harmless', async () => {
    const { listing, token } = await soldOut();
    expect((await auth(request(app).get(notifyUrl(listing)), token)).body).toEqual({
      subscribed: false,
    });
    expect((await auth(request(app).post(notifyUrl(listing)), token)).status).toBe(201);
    expect((await auth(request(app).post(notifyUrl(listing)), token)).status).toBe(201);
    expect(await StockAlert.countDocuments({ listing: listing._id })).toBe(1);
    expect((await auth(request(app).get(notifyUrl(listing)), token)).body).toEqual({
      subscribed: true,
    });
    expect((await auth(request(app).delete(notifyUrl(listing)), token)).body).toEqual({
      subscribed: false,
    });
    expect(await StockAlert.countDocuments({ listing: listing._id })).toBe(0);
  });

  it('has nothing to wait for on a deal that is available now', async () => {
    const { business } = await createBusinessOwnerWithBusiness();
    const listing = await createListing(business);
    const { token } = await createConsumer();
    const res = await auth(request(app).post(notifyUrl(listing)), token);
    expect(res.status).toBe(409);
    expect(res.body.message).toMatch(/available now/);
  });

  it('will not wait for a deal whose pickup window has ended', async () => {
    const { business } = await createBusinessOwnerWithBusiness();
    const listing = await createListing(business, {
      inventory: { quantity: 0 },
      status: 'sold_out',
      timeWindow: {
        availableFrom: new Date(Date.now() - 4 * 3600e3),
        availableUntil: new Date(Date.now() - 3600e3),
      },
    });
    const { token } = await createConsumer();
    const res = await auth(request(app).post(notifyUrl(listing)), token);
    expect(res.status).toBe(409);
    expect(res.body.message).toMatch(/ended/);
  });

  it('is a 404 for a listing that does not exist', async () => {
    const { token } = await createConsumer();
    const res = await auth(
      request(app).post('/api/v1/listings/64b000000000000000000000/notify-me'),
      token
    );
    expect(res.status).toBe(404);
  });

  it('tells everyone waiting, once, when the shop restocks', async () => {
    const { listing, vendor, token: ana, user: anaUser } = await restockSetup();
    const { token: ben, user: benUser } = await createConsumer();
    await auth(request(app).post(notifyUrl(listing)), ana);
    await auth(request(app).post(notifyUrl(listing)), ben);

    const res = await request(app)
      .put(`/api/v1/listings/${listing._id}`)
      .set('Authorization', `Bearer ${vendor.token}`)
      .send({ inventory: { quantity: 4 }, status: 'active' });
    expect(res.status).toBe(200);

    expect(
      await eventually(
        async () => (await Notification.countDocuments({ type: 'listing_back_in_stock' })) === 2
      )
    ).toBe(true);
    const n = await Notification.findOne({ user: anaUser._id, type: 'listing_back_in_stock' });
    expect(n.message).toMatch(/Sourdough/);
    expect(String(n.relatedListing)).toBe(String(listing._id));
    expect(
      await Notification.countDocuments({ user: benUser._id, type: 'listing_back_in_stock' })
    ).toBe(1);
    // One-shot: the alerts are gone, and another restock tells nobody.
    expect(await StockAlert.countDocuments({ listing: listing._id })).toBe(0);
    expect(await notifyBackInStock(listing._id)).toBe(0);
  });

  it('does not tell anyone while the listing is still out of stock', async () => {
    const { listing, vendor, token } = await restockSetup();
    await auth(request(app).post(notifyUrl(listing)), token);
    await request(app)
      .put(`/api/v1/listings/${listing._id}`)
      .set('Authorization', `Bearer ${vendor.token}`)
      .send({ title: 'Sourdough (new name)' });
    expect(await Notification.countDocuments({ type: 'listing_back_in_stock' })).toBe(0);
    expect(await StockAlert.countDocuments({ listing: listing._id })).toBe(1);
  });

  it('tells the person when an order is cancelled and its items go back on the shelf', async () => {
    await enableCashPayments();
    const vendor = await createBusinessOwnerWithBusiness();
    const listing = await createListing(vendor.business, {
      title: 'Last loaf',
      inventory: { quantity: 1 },
    });
    const { token: buyer } = await createConsumer();
    const placed = await auth(request(app).post('/api/v1/orders'), buyer).send({
      listing: String(listing._id),
      items: [{ listing: String(listing._id), quantity: 1 }],
      fulfillmentType: 'pickup',
      payment: { paymentMethod: 'cash' },
    });
    expect(placed.status).toBe(201);
    expect((await Listing.findById(listing._id)).status).toBe('sold_out');

    const { token: waiting, user } = await createConsumer();
    expect((await auth(request(app).post(notifyUrl(listing)), waiting)).status).toBe(201);

    const cancelled = await auth(
      request(app).put(`/api/v1/orders/${placed.body._id}/cancel`),
      buyer
    );
    expect(cancelled.status).toBe(200);
    expect(
      await eventually(
        async () =>
          (await Notification.countDocuments({ user: user._id, type: 'listing_back_in_stock' })) ===
          1
      )
    ).toBe(true);
  });

  async function restockSetup() {
    const vendor = await createBusinessOwnerWithBusiness();
    const listing = await createListing(vendor.business, {
      title: 'Sourdough',
      inventory: { quantity: 0 },
      status: 'sold_out',
    });
    const { token, user } = await createConsumer();
    return { vendor, listing, token, user };
  }
});

describe('search term cleaning', () => {
  it('lower-cases, trims and collapses spaces', () => {
    expect(cleanTerm('  Fresh   BREAD ')).toBe('fresh bread');
    expect(cleanTerm("Mama's Cafe & Co")).toBe("mama's cafe & co");
  });

  it('drops what is not worth keeping', () => {
    expect(cleanTerm('a')).toBeNull();
    expect(cleanTerm('x'.repeat(41))).toBeNull();
    expect(cleanTerm('')).toBeNull();
    expect(cleanTerm(undefined)).toBeNull();
    expect(cleanTerm({ $ne: 1 })).toBeNull();
    expect(cleanTerm('<script>alert(1)</script>')).toBeNull();
    // looks like a phone number or an email
    expect(cleanTerm('0788123456')).toBeNull();
    expect(cleanTerm('+250 788 123 456')).toBeNull();
    expect(cleanTerm('me@example.com')).toBeNull();
  });
});

describe('trending searches', () => {
  const searchTimes = async (term, times) => {
    for (let i = 0; i < times; i++) await recordSearch(term);
  };

  it('is public, and empty at first', async () => {
    const res = await request(app).get('/api/v1/listings/trending');
    expect(res.status).toBe(200);
    expect(res.body.terms).toEqual([]);
  });

  it('shows the most searched terms, most popular first, and hides one-offs', async () => {
    await searchTimes('avocado', 5);
    await searchTimes('Bread', 3);
    await searchTimes('bread', 2);
    await searchTimes('rare thing', 2);
    const res = await request(app).get('/api/v1/listings/trending');
    // Equal counts are listed alphabetically.
    expect(res.body.terms).toEqual([
      { term: 'avocado', count: 5 },
      { term: 'bread', count: 5 },
    ]);
  });

  it('respects ?limit=', async () => {
    await searchTimes('one', 3);
    await searchTimes('two', 4);
    await searchTimes('three', 5);
    const res = await request(app).get('/api/v1/listings/trending?limit=2');
    expect(res.body.terms.map((t) => t.term)).toEqual(['three', 'two']);
  });

  it('only looks at the last week', async () => {
    await SearchTerm.create({ term: 'stale', day: new Date(Date.now() - 10 * 86400e3), count: 50 });
    await searchTimes('fresh', 3);
    const terms = await trendingTerms();
    expect(terms.map((t) => t.term)).toEqual(['fresh']);
  });

  it('stores nothing about who searched', async () => {
    await searchTimes('mango', 1);
    const row = (await SearchTerm.find().lean())[0];
    expect(Object.keys(row).sort()).toEqual(['__v', '_id', 'count', 'day', 'term']);
    expect(row.day.getUTCHours()).toBe(0);
  });

  it('is fed by real searches on GET /listings', async () => {
    await Listing.init();
    for (let i = 0; i < 3; i++) await request(app).get('/api/v1/listings?search=Mango%20juice');
    expect(
      await eventually(async () => {
        const res = await request(app).get('/api/v1/listings/trending');
        return res.body.terms.length === 1 && res.body.terms[0].count === 3;
      })
    ).toBe(true);
    const res = await request(app).get('/api/v1/listings/trending');
    expect(res.body.terms).toEqual([{ term: 'mango juice', count: 3 }]);
  });

  it('searching still works when there is nothing to record', async () => {
    expect((await request(app).get('/api/v1/listings')).status).toBe(200);
    expect((await request(app).get('/api/v1/listings?search=')).status).toBe(200);
  });
});
