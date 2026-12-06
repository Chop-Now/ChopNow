/**
 * Backend additions for the vendor mobile screens:
 *  - a listing can be saved as a draft (and is not public until published)
 *  - GET /analytics/business/series (sales over a week / month / year)
 *  - the order number on a shop's reviews
 *  - minimumAppVersion in the public settings (forced app update)
 */
const request = require('supertest');
const app = require('./app');
const Order = require('../models/Order');
const Review = require('../models/Review');
const PlatformSettings = require('../models/PlatformSettings');
const {
  createAdmin,
  createConsumer,
  createBusinessOwnerWithBusiness,
  createListing,
} = require('./fixtures');

const hour = 60 * 60 * 1000;
const windowNow = () => ({
  availableFrom: new Date(Date.now() - hour).toISOString(),
  availableUntil: new Date(Date.now() + 2 * hour).toISOString(),
});

const body = (business, extra = {}) => ({
  title: 'Sourdough loaf',
  description: 'Fresh baked this morning',
  business: String(business._id),
  category: 'baked-goods',
  pricing: { price: 1800, originalPrice: 4500 },
  inventory: { quantity: 10, unit: 'loaves' },
  timeWindow: windowNow(),
  ...extra,
});

const auth = (token) => ({ Authorization: `Bearer ${token}` });

describe('draft listings', () => {
  it('saves a draft, keeps it out of the public list, and goes live when published', async () => {
    const { token, business } = await createBusinessOwnerWithBusiness();

    const made = await request(app)
      .post('/api/v1/listings')
      .set(auth(token))
      .send(body(business, { status: 'draft' }));
    expect(made.status).toBe(201);
    expect(made.body.status).toBe('draft');

    const publicList = await request(app).get('/api/v1/listings');
    expect(publicList.body.listings.map((l) => String(l._id))).not.toContain(String(made.body._id));

    // The shop still sees it among its own listings (signed in); the public does not.
    const mine = await request(app)
      .get(`/api/v1/listings/business/${business._id}`)
      .set(auth(token));
    expect(mine.body.listings.map((l) => l.status)).toContain('draft');
    const publicShop = await request(app).get(`/api/v1/listings/business/${business._id}`);
    expect(publicShop.body.listings.map((l) => l.status)).not.toContain('draft');

    const live = await request(app)
      .put(`/api/v1/listings/${made.body._id}`)
      .set(auth(token))
      .send({ status: 'active' });
    expect(live.status).toBe(200);
    expect(live.body.status).toBe('active');
    const publicAfter = await request(app).get('/api/v1/listings');
    expect(publicAfter.body.listings.map((l) => String(l._id))).toContain(String(made.body._id));
  });

  it('only "draft" is accepted as a starting status: anything else starts live', async () => {
    const { token, business } = await createBusinessOwnerWithBusiness();
    const made = await request(app)
      .post('/api/v1/listings')
      .set(auth(token))
      .send(body(business, { status: 'expired' }));
    expect(made.status).toBe(201);
    expect(made.body.status).toBe('active');
  });
});

describe('GET /api/v1/analytics/business/series', () => {
  const completed = async (business, listing, customer, extra = {}) =>
    Order.create({
      customer: customer._id,
      business: business._id,
      listing: listing._id,
      items: [
        {
          listing: listing._id,
          title: listing.title,
          quantity: 1,
          unitPrice: 5000,
          subtotal: 5000,
        },
      ],
      pricing: {
        subtotal: 5000,
        deliveryFee: 0,
        platformFee: 500,
        vendorAmount: 4500,
        total: 5000,
      },
      fulfillmentType: 'pickup',
      status: 'completed',
      payment: { paymentMethod: 'cash', paymentStatus: 'completed' },
      impact: { meals: 2, reversedFraction: 0 },
      ...extra,
    });

  it('sums what the shop receives, only completed orders, for the week', async () => {
    const { token, business } = await createBusinessOwnerWithBusiness();
    const listing = await createListing(business);
    const { user: customer } = await createConsumer();
    await completed(business, listing, customer);
    await completed(business, listing, customer);
    await completed(business, listing, customer, { status: 'cancelled' });

    const res = await request(app)
      .get('/api/v1/analytics/business/series?range=week')
      .set(auth(token));
    expect(res.status).toBe(200);
    expect(res.body.range).toBe('week');
    expect(res.body.totalSales).toBe(9000);
    expect(res.body.completedOrders).toBe(2);
    expect(res.body.mealsRescued).toBe(4);
    expect(res.body.buckets).toHaveLength(7);
    expect(res.body.buckets[6].orders).toBe(2);
    expect(res.body.shopName).toBe('Test Business');
  });

  it('an order completed long ago is not in the week but is in the year', async () => {
    const { token, business } = await createBusinessOwnerWithBusiness();
    const listing = await createListing(business);
    const { user: customer } = await createConsumer();
    const fortyDaysAgo = new Date(Date.now() - 40 * 24 * hour);
    await completed(business, listing, customer, {
      statusTimestamps: { completedAt: fortyDaysAgo },
    });

    const week = await request(app)
      .get('/api/v1/analytics/business/series?range=week')
      .set(auth(token));
    expect(week.body.completedOrders).toBe(0);
    const year = await request(app)
      .get('/api/v1/analytics/business/series?range=year')
      .set(auth(token));
    expect(year.body.completedOrders).toBe(1);
    expect(year.body.buckets).toHaveLength(12);
  });

  it("never shows another shop's sales", async () => {
    const a = await createBusinessOwnerWithBusiness();
    const b = await createBusinessOwnerWithBusiness();
    const listing = await createListing(a.business);
    const { user: customer } = await createConsumer();
    await completed(a.business, listing, customer);

    const res = await request(app)
      .get('/api/v1/analytics/business/series?range=week')
      .set(auth(b.token));
    expect(res.body.totalSales).toBe(0);
  });

  it('rejects an unknown range, and a customer, and no login', async () => {
    const { token } = await createBusinessOwnerWithBusiness();
    const bad = await request(app)
      .get('/api/v1/analytics/business/series?range=decade')
      .set(auth(token));
    expect(bad.status).toBe(400);
    const { token: customerToken } = await createConsumer();
    const forbidden = await request(app)
      .get('/api/v1/analytics/business/series')
      .set(auth(customerToken));
    expect(forbidden.status).toBe(403);
    expect((await request(app).get('/api/v1/analytics/business/series')).status).toBe(401);
  });
});

describe("a shop's reviews carry the order number", () => {
  it('populates the order on GET /reviews/business/:id', async () => {
    const { business } = await createBusinessOwnerWithBusiness();
    const listing = await createListing(business);
    const { user: customer } = await createConsumer();
    const order = await Order.create({
      customer: customer._id,
      business: business._id,
      listing: listing._id,
      items: [
        {
          listing: listing._id,
          title: listing.title,
          quantity: 1,
          unitPrice: 5000,
          subtotal: 5000,
        },
      ],
      pricing: {
        subtotal: 5000,
        deliveryFee: 0,
        platformFee: 500,
        vendorAmount: 4500,
        total: 5000,
      },
      fulfillmentType: 'pickup',
      status: 'completed',
      payment: { paymentMethod: 'cash', paymentStatus: 'completed' },
    });
    await Review.create({
      order: order._id,
      customer: customer._id,
      business: business._id,
      rating: 5,
      comment: 'Lovely',
    });

    const res = await request(app).get(`/api/v1/reviews/business/${business._id}`);
    expect(res.status).toBe(200);
    expect(res.body.reviews).toHaveLength(1);
    expect(res.body.reviews[0].order.orderNumber).toBe(order.orderNumber);
  });
});

describe('minimumAppVersion', () => {
  it('is empty by default, public, and settable by an admin', async () => {
    const before = await request(app).get('/api/v1/settings/public');
    expect(before.status).toBe(200);
    expect(before.body.minimumAppVersion).toBe('');

    const { token } = await createAdmin();
    const set = await request(app)
      .put('/api/v1/settings')
      .set(auth(token))
      .send({ minimumAppVersion: '1.2.0' });
    expect(set.status).toBe(200);
    const after = await request(app).get('/api/v1/settings/public');
    expect(after.body.minimumAppVersion).toBe('1.2.0');
  });

  it('refuses something that is not a version', async () => {
    const { token } = await createAdmin();
    const bad = await request(app)
      .put('/api/v1/settings')
      .set(auth(token))
      .send({ minimumAppVersion: 'soon' });
    expect(bad.status).toBeGreaterThanOrEqual(400);
    const settings = await PlatformSettings.getSettings();
    expect(settings.minimumAppVersion || '').toBe('');
  });
});
