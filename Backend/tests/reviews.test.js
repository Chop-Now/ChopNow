/**
 * Review submission tests (C11)
 *
 * Reviews are written per completed order (from My Orders). The reviewed
 * business is always derived from the order server-side; a client-supplied
 * `business` is ignored, so a buyer can't attach a review to a business they
 * never bought from.
 */
const request = require('supertest');
const app = require('./app');
const Business = require('../models/Business');
const {
  createConsumer,
  createBusinessOwnerWithBusiness,
  createListing,
  createAdmin,
  enableCashPayments,
  completeOrder,
} = require('./fixtures');

// These tests place cash orders; cash is off by default.
beforeEach(enableCashPayments);

async function completedOrderFor(consumerToken) {
  const { token: vendorToken, business } = await createBusinessOwnerWithBusiness();
  const listing = await createListing(business);
  const orderRes = await request(app)
    .post('/api/v1/orders')
    .set('Authorization', `Bearer ${consumerToken}`)
    .send({
      listing: listing._id.toString(),
      items: [{ listing: listing._id.toString(), quantity: 1 }],
      fulfillmentType: 'pickup',
      payment: { paymentMethod: 'cash' },
    });
  await completeOrder(orderRes.body._id, vendorToken);
  return { order: orderRes.body, business };
}

describe('POST /api/v1/reviews (C11)', () => {
  it('should create a review for a completed order and show it on the business', async () => {
    const { token } = await createConsumer();
    const { order, business } = await completedOrderFor(token);

    const res = await request(app)
      .post('/api/v1/reviews')
      .set('Authorization', `Bearer ${token}`)
      .send({ order: order._id, rating: 5, comment: 'Great food' });
    expect(res.status).toBe(201);

    const list = await request(app).get(`/api/v1/reviews/business/${business._id}`);
    expect(list.status).toBe(200);
    const reviews = list.body.reviews || list.body;
    expect(reviews.some((r) => r.comment === 'Great food')).toBe(true);

    const updated = await Business.findById(business._id);
    expect(updated.stats.averageRating).toBe(5);
  });

  it("should attach the review to the order's business, ignoring a spoofed business id", async () => {
    const { token } = await createConsumer();
    const { order, business } = await completedOrderFor(token);
    const { business: otherBusiness } = await createBusinessOwnerWithBusiness();

    const res = await request(app)
      .post('/api/v1/reviews')
      .set('Authorization', `Bearer ${token}`)
      .send({ order: order._id, business: otherBusiness._id, rating: 1 });
    expect(res.status).toBe(201);
    expect(String(res.body.business)).toBe(String(business._id));
  });

  it('should reject a second review for the same order', async () => {
    const { token } = await createConsumer();
    const { order } = await completedOrderFor(token);
    const body = { order: order._id, rating: 4 };

    await request(app).post('/api/v1/reviews').set('Authorization', `Bearer ${token}`).send(body);
    const again = await request(app)
      .post('/api/v1/reviews')
      .set('Authorization', `Bearer ${token}`)
      .send(body);
    expect(again.status).toBe(400);
  });

  it("should not let someone review an order that isn't theirs", async () => {
    const { token: ownerToken } = await createConsumer();
    const { order } = await completedOrderFor(ownerToken);
    const { token: strangerToken } = await createConsumer();

    const res = await request(app)
      .post('/api/v1/reviews')
      .set('Authorization', `Bearer ${strangerToken}`)
      .send({ order: order._id, rating: 1 });
    expect(res.status).toBe(403);
  });
});

describe('Review visibility and moderation', () => {
  async function reviewed(rating = 2, comment = 'Cold on arrival') {
    const { token } = await createConsumer();
    const { order, business } = await completedOrderFor(token);
    const res = await request(app)
      .post('/api/v1/reviews')
      .set('Authorization', `Bearer ${token}`)
      .send({ order: order._id, rating, comment });
    return { review: res.body, business, token };
  }

  it('shows a customer as first name and last initial, never the full surname', async () => {
    const { business } = await reviewed();
    const list = await request(app).get(`/api/v1/reviews/business/${business._id}`);
    expect(list.body.reviews[0].customer.firstName).toBe('Test');
    expect(list.body.reviews[0].customer.lastName).toBe('C.');
  });

  it('an admin can hide a review: it leaves the public list and the shop rating, and comes back', async () => {
    const { review, business } = await reviewed(2);
    const { token: adminToken } = await createAdmin();

    const hide = await request(app)
      .patch(`/api/v1/reviews/${review._id}/moderate`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ status: 'hidden', reason: 'Not about the food' });
    expect(hide.status).toBe(200);

    let list = await request(app).get(`/api/v1/reviews/business/${business._id}`);
    expect(list.body.total).toBe(0);
    // A client cannot ask for hidden reviews through the public route
    list = await request(app).get(`/api/v1/reviews/business/${business._id}?status=hidden`);
    expect(list.body.total).toBe(0);
    expect((await request(app).get(`/api/v1/reviews/${review._id}`)).status).toBe(404);
    expect((await Business.findById(business._id)).stats.reviewCount).toBe(0);

    await request(app)
      .patch(`/api/v1/reviews/${review._id}/moderate`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ status: 'active' });
    list = await request(app).get(`/api/v1/reviews/business/${business._id}`);
    expect(list.body.total).toBe(1);
    expect((await Business.findById(business._id)).stats.averageRating).toBe(2);
  });

  it('only an admin can moderate, and the status must be valid', async () => {
    const { review, token } = await reviewed();
    const denied = await request(app)
      .patch(`/api/v1/reviews/${review._id}/moderate`)
      .set('Authorization', `Bearer ${token}`)
      .send({ status: 'hidden' });
    expect(denied.status).toBe(403);

    const { token: adminToken } = await createAdmin();
    const bad = await request(app)
      .patch(`/api/v1/reviews/${review._id}/moderate`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ status: 'deleted' });
    expect(bad.status).toBe(400);
  });

  it('the admin list shows every review with its shop and customer, and filters', async () => {
    const { review } = await reviewed(1, 'Terrible');
    await reviewed(5, 'Lovely');
    const { token: adminToken } = await createAdmin();

    const all = await request(app)
      .get('/api/v1/reviews/admin/list')
      .set('Authorization', `Bearer ${adminToken}`);
    expect(all.status).toBe(200);
    expect(all.body.total).toBe(2);
    expect(all.body.reviews[0].business.name).toBe('Test Business');
    expect(all.body.counts.lowRated).toBe(1);

    const low = await request(app)
      .get('/api/v1/reviews/admin/list?rating=low')
      .set('Authorization', `Bearer ${adminToken}`);
    expect(low.body.reviews.map((r) => r._id)).toEqual([review._id]);

    const { token } = await createConsumer();
    const denied = await request(app)
      .get('/api/v1/reviews/admin/list')
      .set('Authorization', `Bearer ${token}`);
    expect(denied.status).toBe(403);
  });

  it("the shop's reply is saved, shown publicly, and too long a reply is a 400", async () => {
    const { review, business } = await reviewed(3);
    const owner = await require('../models/User').findById(business.owner);
    const login = await request(app)
      .post('/api/v1/users/login')
      .send({ email: owner.email, password: 'Password1' });
    const vendorToken = login.body.token;

    const tooLong = await request(app)
      .post(`/api/v1/reviews/${review._id}/response`)
      .set('Authorization', `Bearer ${vendorToken}`)
      .send({ comment: 'x'.repeat(501) });
    expect(tooLong.status).toBe(400);

    const ok = await request(app)
      .post(`/api/v1/reviews/${review._id}/response`)
      .set('Authorization', `Bearer ${vendorToken}`)
      .send({ comment: '  Sorry about that!  ' });
    expect(ok.status).toBe(200);

    const list = await request(app).get(`/api/v1/reviews/business/${business._id}`);
    expect(list.body.reviews[0].businessResponse.comment).toBe('Sorry about that!');
  });
});
