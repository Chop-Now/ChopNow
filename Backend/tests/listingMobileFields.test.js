/**
 * Listing additions for the mobile app (all optional, so nothing existing breaks):
 *  - dietary tags, ingredients, a per-customer limit
 *  - filters on GET /listings and /listings/nearby (?dietary=, ?fulfillment=)
 *  - the shop's map point on listing responses
 *  - the per-customer limit enforced at checkout, across a person's orders
 */
const request = require('supertest');
const app = require('./app');
const Business = require('../models/Business');
const Listing = require('../models/Listing');
const {
  createConsumer,
  createBusinessOwnerWithBusiness,
  createListing,
  enableCashPayments,
} = require('./fixtures');

const hour = 60 * 60 * 1000;
const windowNow = () => ({
  availableFrom: new Date(Date.now() - hour).toISOString(),
  availableUntil: new Date(Date.now() + 2 * hour).toISOString(),
});

const listingBody = (business, extra = {}) => ({
  title: 'Surplus vegetable box',
  description: 'A box of fresh surplus vegetables',
  business: String(business._id),
  category: 'fruit-veg',
  pricing: { price: 2000, originalPrice: 5000 },
  inventory: { quantity: 5 },
  timeWindow: windowNow(),
  ...extra,
});

const create = (token, body) =>
  request(app).post('/api/v1/listings').set('Authorization', `Bearer ${token}`).send(body);

describe('creating and updating listings with the new fields', () => {
  it('still creates a listing with none of the new fields (what the web sends)', async () => {
    const { token, business } = await createBusinessOwnerWithBusiness();
    const res = await create(token, listingBody(business));
    expect(res.status).toBe(201);
    expect(res.body.dietary).toEqual([]);
    expect(res.body.ingredients).toBeUndefined();
    expect(res.body.limitPerCustomer).toBeUndefined();
  });

  it('stores dietary tags, ingredients and a limit', async () => {
    const { token, business } = await createBusinessOwnerWithBusiness();
    const res = await create(
      token,
      listingBody(business, {
        dietary: ['vegetarian', 'halal'],
        ingredients: 'Carrots, onions, tomatoes',
        limitPerCustomer: 2,
      })
    );
    expect(res.status).toBe(201);
    expect(res.body.dietary).toEqual(['vegetarian', 'halal']);
    expect(res.body.ingredients).toBe('Carrots, onions, tomatoes');
    expect(res.body.limitPerCustomer).toBe(2);
  });

  it.each([
    ['an unknown dietary tag', { dietary: ['keto'] }],
    ['dietary that is not a list', { dietary: 'vegan' }],
    ['ingredients over 500 characters', { ingredients: 'x'.repeat(501) }],
    ['a limit of zero', { limitPerCustomer: 0 }],
    ['a limit over 100', { limitPerCustomer: 101 }],
    ['a fractional limit', { limitPerCustomer: 1.5 }],
  ])('refuses %s', async (_label, extra) => {
    const { token, business } = await createBusinessOwnerWithBusiness();
    const res = await create(token, listingBody(business, extra));
    expect(res.status).toBe(400);
  });

  it('updates the new fields, and clears the limit with null', async () => {
    const { token, business } = await createBusinessOwnerWithBusiness();
    const listing = await createListing(business, { limitPerCustomer: 3 });
    const res = await request(app)
      .put(`/api/v1/listings/${listing._id}`)
      .set('Authorization', `Bearer ${token}`)
      .send({ dietary: ['vegan'], ingredients: 'Rice, beans', limitPerCustomer: null });
    expect(res.status).toBe(200);
    const saved = await Listing.findById(listing._id);
    expect(saved.dietary).toEqual(['vegan']);
    expect(saved.ingredients).toBe('Rice, beans');
    expect(saved.limitPerCustomer ?? null).toBeNull();
  });

  it('refuses a bad dietary tag on update', async () => {
    const { token, business } = await createBusinessOwnerWithBusiness();
    const listing = await createListing(business);
    const res = await request(app)
      .put(`/api/v1/listings/${listing._id}`)
      .set('Authorization', `Bearer ${token}`)
      .send({ dietary: ['keto'] });
    expect(res.status).toBe(400);
  });

  it('an old listing with none of the fields is returned with an empty dietary list', async () => {
    const { business } = await createBusinessOwnerWithBusiness();
    const listing = await createListing(business);
    const res = await request(app).get(`/api/v1/listings/${listing._id}`);
    expect(res.status).toBe(200);
    expect(res.body.dietary ?? []).toEqual([]);
  });
});

describe('filters on GET /api/v1/listings', () => {
  async function shelf() {
    const { business } = await createBusinessOwnerWithBusiness();
    const vegan = await createListing(business, {
      title: 'Vegan stew',
      dietary: ['vegan', 'vegetarian'],
      fulfillment: 'delivery',
    });
    const halal = await createListing(business, {
      title: 'Halal wrap',
      dietary: ['halal'],
      fulfillment: 'pickup',
    });
    const plain = await createListing(business, { title: 'Plain bread' });
    return { vegan, halal, plain };
  }
  const titles = (res) => res.body.listings.map((l) => l.title).sort();

  it('?dietary= keeps listings with that tag', async () => {
    await shelf();
    const res = await request(app).get('/api/v1/listings?dietary=halal');
    expect(res.status).toBe(200);
    expect(titles(res)).toEqual(['Halal wrap']);
  });

  it('several dietary tags must all match', async () => {
    await shelf();
    expect(titles(await request(app).get('/api/v1/listings?dietary=vegan,vegetarian'))).toEqual([
      'Vegan stew',
    ]);
    expect(titles(await request(app).get('/api/v1/listings?dietary=vegan,halal'))).toEqual([]);
  });

  it('refuses an unknown dietary tag, by name', async () => {
    const res = await request(app).get('/api/v1/listings?dietary=keto');
    expect(res.status).toBe(400);
    expect(res.body.message).toMatch(/keto/);
  });

  it('?fulfillment=delivery keeps what a shop offers for delivery; pickup keeps everything', async () => {
    await shelf();
    expect(titles(await request(app).get('/api/v1/listings?fulfillment=delivery'))).toEqual([
      'Vegan stew',
    ]);
    expect(titles(await request(app).get('/api/v1/listings?fulfillment=pickup'))).toEqual([
      'Halal wrap',
      'Plain bread',
      'Vegan stew',
    ]);
    expect((await request(app).get('/api/v1/listings?fulfillment=teleport')).status).toBe(400);
  });

  it('filters combine with category and with each other', async () => {
    const { business } = await createBusinessOwnerWithBusiness();
    await createListing(business, { title: 'A', category: 'meals', dietary: ['vegan'] });
    await createListing(business, { title: 'B', category: 'dairy', dietary: ['vegan'] });
    const res = await request(app).get('/api/v1/listings?dietary=vegan&category=dairy');
    expect(titles(res)).toEqual(['B']);
  });

  it('no filter returns everything, as before', async () => {
    await shelf();
    expect(titles(await request(app).get('/api/v1/listings'))).toHaveLength(3);
  });
});

describe('GET /api/v1/listings/nearby with the new filters and map point', () => {
  const KIGALI = { lat: -1.9441, lng: 30.0619 };

  async function nearbyShelf() {
    const { business } = await createBusinessOwnerWithBusiness();
    await Business.updateOne(
      { _id: business._id },
      { location: { type: 'Point', coordinates: [KIGALI.lng, KIGALI.lat] } }
    );
    await createListing(business, { title: 'Vegan stew', dietary: ['vegan'] });
    await createListing(business, { title: 'Plain bread' });
    return business;
  }

  it('filters nearby listings by dietary tag', async () => {
    await nearbyShelf();
    const res = await request(app).get(
      `/api/v1/listings/nearby?lat=${KIGALI.lat}&lng=${KIGALI.lng}&dietary=vegan`
    );
    expect(res.status).toBe(200);
    expect(res.body.listings.map((l) => l.title)).toEqual(['Vegan stew']);
  });

  it("includes the shop's map point on listings, so the app can draw a map", async () => {
    await nearbyShelf();
    const res = await request(app).get(
      `/api/v1/listings/nearby?lat=${KIGALI.lat}&lng=${KIGALI.lng}`
    );
    expect(res.status).toBe(200);
    expect(res.body.listings[0].business.location.coordinates).toEqual([KIGALI.lng, KIGALI.lat]);
    const all = await request(app).get('/api/v1/listings');
    expect(all.body.listings[0].business.location.coordinates).toEqual([KIGALI.lng, KIGALI.lat]);
    const one = await request(app).get(`/api/v1/listings/${all.body.listings[0]._id}`);
    expect(one.body.business.location.coordinates).toEqual([KIGALI.lng, KIGALI.lat]);
  });
});

describe('limit per customer', () => {
  beforeEach(enableCashPayments);

  const order = (token, listing, quantity) =>
    request(app)
      .post('/api/v1/orders')
      .set('Authorization', `Bearer ${token}`)
      .send({
        listing: String(listing._id),
        items: [{ listing: String(listing._id), quantity }],
        fulfillmentType: 'pickup',
        payment: { paymentMethod: 'cash' },
      });

  async function limited(limit = 2) {
    const { business } = await createBusinessOwnerWithBusiness();
    const listing = await createListing(business, {
      title: 'Limited loaf',
      limitPerCustomer: limit,
      inventory: { quantity: 20 },
    });
    const { token } = await createConsumer();
    return { listing, token };
  }

  it('allows up to the limit in one order', async () => {
    const { listing, token } = await limited(2);
    expect((await order(token, listing, 2)).status).toBe(201);
  });

  it('refuses more than the limit in one order, saying what the limit is', async () => {
    const { listing, token } = await limited(2);
    const res = await order(token, listing, 3);
    expect(res.status).toBe(400);
    expect(JSON.stringify(res.body)).toMatch(/at most 2/);
    expect(JSON.stringify(res.body)).toMatch(/Limited loaf/);
  });

  it('counts what the person already has in other orders (no splitting a purchase)', async () => {
    const { listing, token } = await limited(2);
    expect((await order(token, listing, 1)).status).toBe(201);
    expect((await order(token, listing, 1)).status).toBe(201);
    const third = await order(token, listing, 1);
    expect(third.status).toBe(400);
    expect(JSON.stringify(third.body)).toMatch(/already/);
  });

  it('a cancelled order frees its share of the limit', async () => {
    const { listing, token } = await limited(2);
    const first = await order(token, listing, 2);
    expect((await order(token, listing, 1)).status).toBe(400);
    const cancelled = await request(app)
      .put(`/api/v1/orders/${first.body._id}/cancel`)
      .set('Authorization', `Bearer ${token}`);
    expect(cancelled.status).toBe(200);
    expect((await order(token, listing, 2)).status).toBe(201);
  });

  it('the limit is per person: someone else can still buy', async () => {
    const { listing, token } = await limited(1);
    expect((await order(token, listing, 1)).status).toBe(201);
    const { token: other } = await createConsumer();
    expect((await order(other, listing, 1)).status).toBe(201);
  });

  it('two orders fired at the same instant cannot both pass the limit', async () => {
    const { listing, token } = await limited(1);
    const results = await Promise.all([order(token, listing, 1), order(token, listing, 1)]);
    // One order is placed. The other is turned away - by the one-at-a-time guard (409) or by
    // the limit (400) - but never also accepted.
    const statuses = results.map((r) => r.status);
    expect(statuses.filter((s) => s === 201)).toHaveLength(1);
    expect(statuses.filter((s) => s === 400 || s === 409)).toHaveLength(1);
  });

  it('a listing with no limit is unchanged', async () => {
    const { business } = await createBusinessOwnerWithBusiness();
    const listing = await createListing(business, { inventory: { quantity: 50 } });
    const { token } = await createConsumer();
    expect((await order(token, listing, 9)).status).toBe(201);
  });

  it('a quote asked for without signing in still works (it just cannot count past orders)', async () => {
    const { listing } = await limited(2);
    const res = await request(app)
      .post('/api/v1/orders/quote')
      .send({
        items: [{ listing: String(listing._id), quantity: 2 }],
        fulfillmentType: 'pickup',
        paymentMethod: 'cash',
      });
    expect(res.status).toBe(200);
    // ...but one order can never go over the limit, signed in or not.
    const over = await request(app)
      .post('/api/v1/orders/quote')
      .send({
        items: [{ listing: String(listing._id), quantity: 3 }],
        fulfillmentType: 'pickup',
        paymentMethod: 'cash',
      });
    expect(over.status).toBe(400);
  });

  it('the quote says so too, before anyone pays', async () => {
    const { listing, token } = await limited(1);
    const res = await request(app)
      .post('/api/v1/orders/quote')
      .set('Authorization', `Bearer ${token}`)
      .send({
        items: [{ listing: String(listing._id), quantity: 2 }],
        fulfillmentType: 'pickup',
        paymentMethod: 'cash',
      });
    expect(res.status).toBe(400);
    expect(JSON.stringify(res.body)).toMatch(/at most 1/);
  });
});
