/**
 * Website visitor analytics: POST /events stores anonymous page views, and the
 * website admin (only) can read site stats, visit history and live visitors.
 */
const request = require('supertest');
const app = require('./app');
const Order = require('../models/Order');
const VisitEvent = require('../models/VisitEvent');
const liveVisitors = require('../utils/liveVisitors');
const { deviceFor, countryFor, referrerHost } = require('../utils/clientInfo');
const { resolveRange } = require('../controllers/visitController');
const {
  createAdmin,
  createConsumer,
  createBusinessOwnerWithBusiness,
  createListing,
} = require('./fixtures');

const IPHONE =
  'Mozilla/5.0 (iPhone; CPU iPhone OS 18_1 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.1 Mobile/15E148 Safari/604.1';
const MAC_CHROME =
  'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';

const send = (body, ua = IPHONE, headers = {}) =>
  request(app)
    .post('/api/v1/events')
    .set('User-Agent', ua)
    .set(headers)
    .send({ visitorId: 'visitor_000001', sessionId: 'session_000001', ...body });

describe('POST /api/v1/events', () => {
  it('stores a page view without the query string, keeping only the referrer host', async () => {
    const res = await send(
      {
        type: 'pageview',
        path: '/shop?q=rice#top',
        referrer: 'https://www.google.com/search?q=chopnow',
      },
      IPHONE,
      { 'x-vercel-ip-country': 'rw' }
    );
    expect(res.status).toBe(204);
    const [e] = await VisitEvent.find().lean();
    expect(e).toMatchObject({
      type: 'pageview',
      path: '/shop',
      referrer: 'www.google.com',
      country: 'RW',
      device: 'mobile',
      deviceName: 'iPhone',
      browser: 'Safari',
    });
    expect(e).not.toHaveProperty('ip');
  });

  it('does not count dashboard pages as website traffic', async () => {
    expect((await send({ type: 'pageview', path: '/admin' })).status).toBe(204);
    expect((await send({ type: 'pageview', path: '/dashboard/x' })).status).toBe(204);
    expect(await VisitEvent.countDocuments()).toBe(0);
  });

  it('refuses malformed events', async () => {
    expect((await send({ type: 'click', path: '/' })).status).toBe(400);
    expect((await send({ type: 'pageview', path: 'https://evil.example' })).status).toBe(400);
    expect((await send({ type: 'pageview', path: '/', visitorId: 'x' })).status).toBe(400);
    expect((await send({ type: 'pageview', path: '/', sessionId: { $gt: '' } })).status).toBe(400);
    expect(await VisitEvent.countDocuments()).toBe(0);
  });
});

describe('admin site analytics', () => {
  it('is for the website admin only', async () => {
    const { token } = await createConsumer();
    const { token: ownerToken } = await createBusinessOwnerWithBusiness();
    for (const path of ['site-stats', 'visits', 'live']) {
      const anon = await request(app).get(`/api/v1/analytics/admin/${path}`);
      expect(anon.status).toBe(401);
      for (const t of [token, ownerToken]) {
        const res = await request(app)
          .get(`/api/v1/analytics/admin/${path}`)
          .set('Authorization', `Bearer ${t}`);
        expect(res.status).toBe(403);
      }
    }
  });

  it('counts sessions, visitors, orders and sales for the range, day by day', async () => {
    const { token } = await createAdmin();
    const { business } = await createBusinessOwnerWithBusiness();
    const listing = await createListing(business);
    const { user: customer } = await createConsumer();

    await send({ type: 'pageview', path: '/' });
    await send({ type: 'pageview', path: '/shop' });
    await send({ type: 'add_to_cart', path: '/shop' });
    await send(
      { type: 'pageview', path: '/', visitorId: 'visitor_000002', sessionId: 'session_000002' },
      MAC_CHROME
    );

    const order = (status, subtotal) =>
      Order.create({
        customer: customer._id,
        business: business._id,
        listing: listing._id,
        items: [
          {
            listing: listing._id,
            title: listing.title,
            quantity: 1,
            unitPrice: subtotal,
            subtotal,
          },
        ],
        pricing: {
          subtotal,
          deliveryFee: 0,
          platformFee: 0,
          vendorAmount: subtotal,
          total: subtotal,
        },
        fulfillmentType: 'pickup',
        status,
        payment: { paymentMethod: 'cash', paymentStatus: 'completed' },
      });
    await order('completed', 4000);
    await order('paid', 2000);
    await order('cancelled', 9000); // not a sale
    await order('pending_payment', 9000); // not a sale

    const res = await request(app)
      .get('/api/v1/analytics/admin/site-stats?days=7')
      .set('Authorization', `Bearer ${token}`);
    expect(res.status).toBe(200);
    expect(res.body.current).toMatchObject({
      sales: 6000,
      orders: 2,
      sessions: 2,
      visitors: 2,
      aov: 3000,
      conversion: 1,
      funnel: { sessions: 2, addedToCart: 1, ordered: 2 },
    });
    expect(res.body.series).toHaveLength(7);
    const today = res.body.series[6];
    expect(today).toMatchObject({ sales: 6000, orders: 2, sessions: 2, visitors: 2 });
    expect(today.prev).toMatchObject({ sales: 0, sessions: 0 });
    expect(res.body.topPages[0]).toEqual({ name: '/', sessions: 2 });
    expect(res.body.devices).toEqual(
      expect.arrayContaining([
        { name: 'mobile', sessions: 1 },
        { name: 'desktop', sessions: 1 },
      ])
    );
    expect(res.body.queue).toMatchObject({ ordersToFulfil: 1, awaitingPayment: 1 });
  });

  it('lists visits one row per session, newest first, filterable by device', async () => {
    const { token } = await createAdmin();
    await send({ type: 'pageview', path: '/' });
    await send({ type: 'pageview', path: '/shop' });
    await send(
      { type: 'pageview', path: '/faq', visitorId: 'visitor_000002', sessionId: 'session_000002' },
      MAC_CHROME
    );

    const all = await request(app)
      .get('/api/v1/analytics/admin/visits?days=1')
      .set('Authorization', `Bearer ${token}`);
    expect(all.status).toBe(200);
    expect(all.body.total).toBe(2);
    expect(all.body.visits[0].pages).toEqual(['/faq']);
    expect(all.body.visits[1]).toMatchObject({ pages: ['/', '/shop'], device: 'mobile' });
    expect(all.body.visits[1]).not.toHaveProperty('visitorId');

    const phones = await request(app)
      .get('/api/v1/analytics/admin/visits?days=1&device=mobile')
      .set('Authorization', `Bearer ${token}`);
    expect(phones.body.total).toBe(1);

    const bad = await request(app)
      .get('/api/v1/analytics/admin/visits?device=fridge')
      .set('Authorization', `Bearer ${token}`);
    expect(bad.status).toBe(400);
  });
});

describe('live visitors and helpers', () => {
  afterEach(() => liveVisitors.clear());

  it('counts a person with several tabs once, at their latest page', () => {
    liveVisitors.add('s1', { visitorId: 'visitor_000001', path: '/' });
    liveVisitors.add('s2', { visitorId: 'visitor_000001', path: '/shop' });
    liveVisitors.add('s3', { visitorId: 'visitor_000002', path: '/shop' });
    liveVisitors.move('s1', '/checkout?step=2');
    const snap = liveVisitors.snapshot();
    expect(snap.count).toBe(2);
    expect(snap.pages).toEqual(
      expect.arrayContaining([
        { name: '/checkout', count: 1 },
        { name: '/shop', count: 1 },
      ])
    );
    liveVisitors.remove('s3');
    expect(liveVisitors.snapshot().count).toBe(1);
  });

  it('describes devices, countries and referrers', () => {
    expect(deviceFor(MAC_CHROME)).toMatchObject({
      device: 'desktop',
      deviceName: 'Mac',
      browser: 'Chrome',
    });
    expect(countryFor({ 'cf-ipcountry': 'XX' })).toBeNull();
    expect(countryFor({ 'cf-ipcountry': 'ke' })).toBe('KE');
    // Forwarded by Vercel: Cloudflare's header is the Vercel data centre's country, not the visitor's.
    expect(countryFor({ 'x-vercel-id': 'cpt1::abc', 'cf-ipcountry': 'ZA' })).toBeNull();
    expect(
      countryFor({ 'x-vercel-id': 'cpt1::abc', 'x-vercel-ip-country': 'RW', 'cf-ipcountry': 'ZA' })
    ).toBe('RW');
    expect(referrerHost('https://www.chopnow.app/shop', ['www.chopnow.app'])).toBeNull();
    expect(referrerHost('not a url')).toBeNull();
  });

  it('validates date ranges', () => {
    expect(resolveRange({ days: '0' }).error).toBeTruthy();
    expect(resolveRange({ from: '2026-12-05', to: '2026-12-01' }).error).toBeTruthy();
    const r = resolveRange({ from: '2026-12-01', to: '2026-12-07' });
    expect(r.end - r.start).toBe(7 * 24 * 60 * 60 * 1000);
    expect(r.prevEnd).toEqual(r.start);
  });
});
