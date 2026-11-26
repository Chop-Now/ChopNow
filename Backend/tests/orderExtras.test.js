/**
 * Order-related additions for the mobile app (all optional, so nothing existing breaks):
 *  - review highlight tags
 *  - dispute ticket numbers and photo evidence (upload + validation)
 *  - the reason a customer gives when cancelling
 *  - the pickup window on the listings inside an order
 */
const request = require('supertest');
const app = require('./app');
const Dispute = require('../models/Dispute');
const Order = require('../models/Order');
const Review = require('../models/Review');
const {
  createConsumer,
  createBusinessOwnerWithBusiness,
  createListing,
  enableCashPayments,
  completeOrder,
} = require('./fixtures');

// Photo uploads go to Cloudinary; no test may reach it.
jest.mock('../utils/cloudinaryUpload', () => ({
  uploadToCloudinary: jest.fn(),
  uploadMultipleToCloudinary: jest.fn(async (files) =>
    files.map(
      (_, i) => `https://res.cloudinary.com/demo/image/upload/chopnow/disputes/photo${i + 1}.jpg`
    )
  ),
  deleteFromCloudinary: jest.fn(),
}));

const auth = (r, token) => r.set('Authorization', `Bearer ${token}`);

beforeEach(enableCashPayments);

async function place({ quantity = 1, paymentMethod = 'cash' } = {}) {
  const vendor = await createBusinessOwnerWithBusiness();
  const listing = await createListing(vendor.business, { inventory: { quantity: 10 } });
  const buyer = await createConsumer();
  const res = await auth(request(app).post('/api/v1/orders'), buyer.token).send({
    listing: String(listing._id),
    items: [{ listing: String(listing._id), quantity }],
    fulfillmentType: 'pickup',
    payment: { paymentMethod },
  });
  expect(res.status).toBe(201);
  return { vendor, listing, buyer, order: res.body };
}

async function completed() {
  const ctx = await place();
  const done = await completeOrder(ctx.order._id, ctx.vendor.token);
  expect(done.status).toBe(200);
  return ctx;
}

// ── Review tags ─────────────────────────────────────────────────────────────
describe('review highlight tags', () => {
  const review = (ctx, body) =>
    auth(request(app).post('/api/v1/reviews'), ctx.buyer.token).send({
      order: ctx.order._id,
      rating: 5,
      ...body,
    });

  it('lists the tags the apps can offer, publicly', async () => {
    const res = await request(app).get('/api/v1/reviews/tags');
    expect(res.status).toBe(200);
    expect(res.body.tags).toEqual([
      { id: 'fresh_delicious', label: 'Fresh & Delicious' },
      { id: 'fast_delivery', label: 'Fast Delivery' },
      { id: 'great_packaging', label: 'Great Packaging' },
      { id: 'great_value', label: 'Great Value' },
    ]);
  });

  it('still takes a review with no tags (what the web sends)', async () => {
    const ctx = await completed();
    const res = await review(ctx, { comment: 'Great food' });
    expect(res.status).toBe(201);
    expect(res.body.tags ?? []).toEqual([]);
  });

  it('stores tags, once each, and shows them with the business reviews', async () => {
    const ctx = await completed();
    const res = await review(ctx, { tags: ['fresh_delicious', 'great_value', 'fresh_delicious'] });
    expect(res.status).toBe(201);
    expect(res.body.tags).toEqual(['fresh_delicious', 'great_value']);

    const list = await request(app).get(`/api/v1/reviews/business/${ctx.order.business}`);
    const reviews = list.body.reviews || list.body;
    expect(reviews[0].tags).toEqual(['fresh_delicious', 'great_value']);
  });

  it.each([
    ['an unknown tag', ['tasty']],
    ['tags that are not a list', 'great_value'],
    [
      'too many tags',
      ['fresh_delicious', 'fast_delivery', 'great_packaging', 'great_value', 'fresh_delicious_x'],
    ],
  ])('refuses %s', async (_l, tags) => {
    const ctx = await completed();
    const res = await review(ctx, { tags });
    expect(res.status).toBe(400);
    expect(await Review.countDocuments()).toBe(0);
  });
});

// ── Disputes ────────────────────────────────────────────────────────────────
describe('dispute ticket number and photos', () => {
  async function paid() {
    const ctx = await place({ paymentMethod: 'mobile_money' });
    await Order.findByIdAndUpdate(ctx.order._id, {
      status: 'paid',
      'payment.paymentStatus': 'completed',
    });
    return ctx;
  }

  const report = (ctx, extra = {}) =>
    auth(request(app).post('/api/v1/disputes'), ctx.buyer.token).send({
      order: ctx.order._id,
      reason: 'Food quality issue',
      description: 'The food was cold when I collected it.',
      ...extra,
    });

  it('gives every new dispute a ticket number the customer can quote', async () => {
    const ctx = await paid();
    const res = await report(ctx);
    expect(res.status).toBe(201);
    expect(res.body.ticketNumber).toMatch(/^TKT-[0-9A-F]{8}$/);
  });

  it('gives different disputes different ticket numbers', async () => {
    const a = await report(await paid());
    const b = await report(await paid());
    expect(a.body.ticketNumber).not.toBe(b.body.ticketNumber);
  });

  it('an old dispute with no ticket number is still readable', async () => {
    const ctx = await paid();
    const created = await report(ctx);
    await Dispute.collection.updateOne(
      { _id: new (require('mongoose').Types.ObjectId)(created.body._id) },
      { $unset: { ticketNumber: '' } }
    );
    const res = await auth(
      request(app).get(`/api/v1/disputes/${created.body._id}`),
      ctx.buyer.token
    );
    expect(res.status).toBe(200);
  });

  it('accepts up to 3 photo links from our own Cloudinary account', async () => {
    const ctx = await paid();
    const evidence = [
      'https://res.cloudinary.com/demo/image/upload/chopnow/disputes/a.jpg',
      'https://res.cloudinary.com/demo/image/upload/chopnow/disputes/b.jpg',
    ];
    const res = await report(ctx, { evidence });
    expect(res.status).toBe(201);
    expect(res.body.evidence).toEqual(evidence);
  });

  it.each([
    ['a link that is not Cloudinary', ['https://evil.example.com/a.jpg']],
    ['a plain http link', ['http://res.cloudinary.com/demo/a.jpg']],
    [
      'more than 3 photos',
      Array.from({ length: 4 }, (_, i) => `https://res.cloudinary.com/demo/image/upload/${i}.jpg`),
    ],
    ['evidence that is not a list', 'https://res.cloudinary.com/demo/a.jpg'],
  ])('refuses %s', async (_l, evidence) => {
    const ctx = await paid();
    const res = await report(ctx, { evidence });
    expect(res.status).toBe(400);
    expect(await Dispute.countDocuments()).toBe(0);
  });

  describe('POST /api/v1/disputes/evidence', () => {
    const png = Buffer.from(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
      'base64'
    );

    it('needs a signed-in person', async () => {
      const res = await request(app)
        .post('/api/v1/disputes/evidence')
        .attach('photos', png, 'a.png');
      expect(res.status).toBe(401);
    });

    it('uploads photos and hands back their links', async () => {
      const { token } = await createConsumer();
      const res = await auth(request(app).post('/api/v1/disputes/evidence'), token)
        .attach('photos', png, 'a.png')
        .attach('photos', png, 'b.png');
      expect(res.status).toBe(200);
      expect(res.body.urls).toHaveLength(2);
      expect(res.body.urls[0]).toMatch(/^https:\/\/res\.cloudinary\.com\//);
    });

    it('refuses a request with no photo', async () => {
      const { token } = await createConsumer();
      const res = await auth(request(app).post('/api/v1/disputes/evidence'), token);
      expect(res.status).toBe(400);
    });

    it('refuses a file that is not an image', async () => {
      const { token } = await createConsumer();
      const res = await auth(request(app).post('/api/v1/disputes/evidence'), token).attach(
        'photos',
        Buffer.from('hello'),
        { filename: 'notes.txt', contentType: 'text/plain' }
      );
      expect(res.status).toBe(400);
    });

    it('refuses more than 3 photos at once', async () => {
      const { token } = await createConsumer();
      let req = auth(request(app).post('/api/v1/disputes/evidence'), token);
      for (let i = 0; i < 4; i++) req = req.attach('photos', png, `p${i}.png`);
      const res = await req;
      expect(res.status).toBe(400);
    });

    it('the links it returns are accepted by the dispute', async () => {
      const ctx = await paid();
      const up = await auth(request(app).post('/api/v1/disputes/evidence'), ctx.buyer.token).attach(
        'photos',
        png,
        'a.png'
      );
      const res = await report(ctx, { evidence: up.body.urls });
      expect(res.status).toBe(201);
      expect(res.body.evidence).toEqual(up.body.urls);
    });
  });
});

// ── Cancel reason ───────────────────────────────────────────────────────────
describe('the reason given when cancelling', () => {
  const cancel = (ctx, body) =>
    auth(request(app).put(`/api/v1/orders/${ctx.order._id}/cancel`), ctx.buyer.token).send(body);

  it('still cancels with no reason, and records who cancelled', async () => {
    const ctx = await place();
    const res = await cancel(ctx, {});
    expect(res.status).toBe(200);
    const saved = await Order.findById(ctx.order._id);
    expect(saved.cancellation.by).toBe('customer');
    expect(saved.cancellation.reason).toBeUndefined();
    expect(saved.cancellation.at).toBeInstanceOf(Date);
  });

  it("keeps the customer's reason", async () => {
    const ctx = await place();
    await cancel(ctx, { reason: 'Ordered by mistake' });
    const saved = await Order.findById(ctx.order._id);
    expect(saved.cancellation.reason).toBe('Ordered by mistake');
  });

  it('trims and caps a long reason at 300 characters, and ignores one that is not text', async () => {
    const a = await place();
    await cancel(a, { reason: `  ${'x'.repeat(400)}  ` });
    expect((await Order.findById(a.order._id)).cancellation.reason).toHaveLength(300);
    const b = await place();
    await cancel(b, { reason: { $gt: '' } });
    expect((await Order.findById(b.order._id)).cancellation.reason).toBeUndefined();
  });

  it('shows the reason to the customer and to the shop', async () => {
    const ctx = await place();
    await cancel(ctx, { reason: 'Cannot make it to pickup window' });
    const mine = await auth(request(app).get(`/api/v1/orders/${ctx.order._id}`), ctx.buyer.token);
    expect(mine.body.cancellation.reason).toBe('Cannot make it to pickup window');
    const theirs = await auth(
      request(app).get(`/api/v1/orders/${ctx.order._id}`),
      ctx.vendor.token
    );
    expect(theirs.body.cancellation).toMatchObject({
      by: 'customer',
      reason: 'Cannot make it to pickup window',
    });
  });

  it('records a shop cancelling as the shop, with its own reason', async () => {
    const ctx = await place();
    const res = await auth(
      request(app).put(`/api/v1/orders/${ctx.order._id}/cancel`),
      ctx.vendor.token
    ).send({
      reason: 'Sold out in store',
    });
    expect(res.status).toBe(200);
    const saved = await Order.findById(ctx.order._id);
    expect(saved.cancellation).toMatchObject({ by: 'vendor', reason: 'Sold out in store' });
  });

  it('an order that was never cancelled has no cancellation', async () => {
    const ctx = await place();
    const res = await auth(request(app).get(`/api/v1/orders/${ctx.order._id}`), ctx.buyer.token);
    expect(res.body.cancellation).toBeUndefined();
  });
});

// ── Pickup window ───────────────────────────────────────────────────────────
describe('the pickup window on orders', () => {
  it('is on the listing inside an order, in the list and in the detail', async () => {
    const ctx = await place();
    const detail = await auth(request(app).get(`/api/v1/orders/${ctx.order._id}`), ctx.buyer.token);
    expect(detail.status).toBe(200);
    for (const l of [detail.body.listing, detail.body.items[0].listing]) {
      expect(new Date(l.timeWindow.availableFrom).getTime()).toBe(
        ctx.listing.timeWindow.availableFrom.getTime()
      );
      expect(new Date(l.timeWindow.availableUntil).getTime()).toBe(
        ctx.listing.timeWindow.availableUntil.getTime()
      );
    }
    const list = await auth(request(app).get('/api/v1/orders?role=consumer'), ctx.buyer.token);
    expect(list.body.orders[0].items[0].listing.timeWindow.availableUntil).toBeTruthy();
  });
});
