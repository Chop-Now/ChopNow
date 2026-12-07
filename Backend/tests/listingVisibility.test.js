/**
 * Listings that are not live (a shop's drafts, paused, expired and deleted ones) belong to that
 * shop and to admins. They used to be readable by anyone through ?status=all, ?status=inactive
 * or the public by-business route.
 */
const request = require('supertest');
const app = require('./app');
const {
  createAdmin,
  createConsumer,
  createBusinessOwnerWithBusiness,
  createListing,
} = require('./fixtures');
const { publicStatusFilter } = require('../utils/listingVisibility');

const titles = (res) => res.body.listings.map((l) => l.title).sort();

describe('which listings a caller may see', () => {
  let owner;
  let other;
  let admin;
  let drafts;

  beforeEach(async () => {
    owner = await createBusinessOwnerWithBusiness();
    other = await createBusinessOwnerWithBusiness();
    admin = await createAdmin();
    drafts = await createListing(owner.business, { title: 'Draft deal', status: 'draft' });
    await createListing(owner.business, { title: 'Live deal', status: 'active' });
    await createListing(owner.business, { title: 'Sold out deal', status: 'sold_out' });
    await createListing(owner.business, { title: 'Paused deal', status: 'inactive' });
    await createListing(owner.business, { title: 'Expired deal', status: 'expired' });
  });

  it('shows the public only live and sold-out listings, whatever status they ask for', async () => {
    for (const status of ['all', 'inactive', 'draft', 'expired', 'deleted']) {
      const res = await request(app).get(`/api/v1/listings?status=${status}&limit=100`);
      expect(res.status).toBe(200);
      const got = titles(res);
      expect(got).not.toContain('Draft deal');
      expect(got).not.toContain('Paused deal');
      expect(got).not.toContain('Expired deal');
    }
    const all = await request(app).get('/api/v1/listings?status=all&limit=100');
    expect(titles(all)).toEqual(['Live deal', 'Sold out deal']);
    const live = await request(app).get('/api/v1/listings?status=active');
    expect(titles(live)).toEqual(['Live deal']);
  });

  it('applies the same rule to the by-shop list, for signed-out and other shops', async () => {
    const url = `/api/v1/listings/business/${owner.business._id}?limit=100`;
    const anon = await request(app).get(url);
    expect(titles(anon)).toEqual(['Live deal', 'Sold out deal']);
    const asOther = await request(app).get(url).set('Authorization', `Bearer ${other.token}`);
    expect(titles(asOther)).toEqual(['Live deal', 'Sold out deal']);
    const asCustomer = await createConsumer();
    const cust = await request(app).get(url).set('Authorization', `Bearer ${asCustomer.token}`);
    expect(titles(cust)).toEqual(['Live deal', 'Sold out deal']);
    const asked = await request(app).get(`${url}&status=draft`);
    expect(asked.body.listings).toHaveLength(0);
  });

  it("lets the shop's owner see all of its own listings, and filter them", async () => {
    const url = `/api/v1/listings/business/${owner.business._id}?limit=100`;
    const mine = await request(app).get(url).set('Authorization', `Bearer ${owner.token}`);
    expect(titles(mine)).toEqual([
      'Draft deal',
      'Expired deal',
      'Live deal',
      'Paused deal',
      'Sold out deal',
    ]);
    const onlyDrafts = await request(app)
      .get(`${url}&status=draft`)
      .set('Authorization', `Bearer ${owner.token}`);
    expect(titles(onlyDrafts)).toEqual(['Draft deal']);
    const viaList = await request(app)
      .get(`/api/v1/listings?status=all&business=${owner.business._id}&limit=100`)
      .set('Authorization', `Bearer ${owner.token}`);
    expect(viaList.body.listings).toHaveLength(5);
  });

  it('lets an admin see everything', async () => {
    const res = await request(app)
      .get('/api/v1/listings?status=all&limit=100')
      .set('Authorization', `Bearer ${admin.token}`);
    expect(titles(res)).toEqual(
      ['Draft deal', 'Expired deal', 'Live deal', 'Paused deal', 'Sold out deal'].sort()
    );
  });

  it('does not let another shop use its own business id to see these', async () => {
    const res = await request(app)
      .get(`/api/v1/listings?status=all&business=${other.business._id}&limit=100`)
      .set('Authorization', `Bearer ${other.token}`);
    expect(res.body.listings).toHaveLength(0);
    const sneaky = await request(app)
      .get(`/api/v1/listings?status=all&business=${owner.business._id}&limit=100`)
      .set('Authorization', `Bearer ${other.token}`);
    expect(titles(sneaky)).toEqual(['Live deal', 'Sold out deal']);
  });

  it('hides a draft from everyone but its shop and admins when opened by id', async () => {
    const url = `/api/v1/listings/${drafts._id}`;
    expect((await request(app).get(url)).status).toBe(404);
    expect((await request(app).get(url).set('Authorization', `Bearer ${other.token}`)).status).toBe(
      404
    );
    expect((await request(app).get(url).set('Authorization', `Bearer ${owner.token}`)).status).toBe(
      200
    );
    expect((await request(app).get(url).set('Authorization', `Bearer ${admin.token}`)).status).toBe(
      200
    );
  });

  it('answers a repeated status key with a normal result, not a server error', async () => {
    const list = await request(app).get('/api/v1/listings?status=active&status=all');
    expect(list.status).toBe(200);
    const customer = await createConsumer();
    const orders = await request(app)
      .get('/api/v1/orders?status=,&status=confirmed')
      .set('Authorization', `Bearer ${customer.token}`);
    expect(orders.status).toBe(200);
    const id = String(owner.business._id);
    const adminOrders = await request(app)
      .get(`/api/v1/orders/admin?status=,&status=confirmed&business=${id}&business=${id}`)
      .set('Authorization', `Bearer ${admin.token}`);
    expect(adminOrders.status).toBe(200);
  });

  it('refuses a malformed shop or customer id on the admin orders list with 400, not 500', async () => {
    const res = await request(app)
      .get('/api/v1/orders/admin?business=not-an-id')
      .set('Authorization', `Bearer ${admin.token}`);
    expect(res.status).toBe(400);
    const res2 = await request(app)
      .get('/api/v1/orders/admin?customer=a&customer=b')
      .set('Authorization', `Bearer ${admin.token}`);
    expect(res2.status).toBe(400);
    expect((await request(app).get('/api/v1/listings?business=abc')).status).toBe(400);
    const riders = await request(app)
      .get('/api/v1/deliveries?riderId=abc')
      .set('Authorization', `Bearer ${admin.token}`);
    expect(riders.status).toBe(400);
  });
});

describe('publicStatusFilter', () => {
  it('maps what was asked for to what the public may see', () => {
    expect(publicStatusFilter(undefined)).toEqual({ $in: ['active', 'sold_out'] });
    expect(publicStatusFilter('all')).toEqual({ $in: ['active', 'sold_out'] });
    expect(publicStatusFilter('active')).toBe('active');
    expect(publicStatusFilter('sold_out')).toBe('sold_out');
    expect(publicStatusFilter('draft')).toEqual({ $in: [] });
    expect(publicStatusFilter(['active', 'draft'])).toEqual({ $in: ['active', 'sold_out'] });
  });
});
