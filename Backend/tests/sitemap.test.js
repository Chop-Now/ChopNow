/**
 * GET /api/v1/sitemap/shops.xml lists the live, approved shops' public pages and nothing else.
 */
const request = require('supertest');
const app = require('./app');
const Business = require('../models/Business');
const { createBusinessOwnerWithBusiness } = require('./fixtures');

describe('shop sitemap', () => {
  it('lists only live, approved shops as XML', async () => {
    const { business: live } = await createBusinessOwnerWithBusiness();
    const { business: pending } = await createBusinessOwnerWithBusiness();
    await Business.updateOne(
      { _id: live._id },
      { status: 'active', 'verification.status': 'approved' }
    );
    await Business.updateOne(
      { _id: pending._id },
      { status: 'active', 'verification.status': 'pending' }
    );

    const res = await request(app).get('/api/v1/sitemap/shops.xml');
    expect(res.status).toBe(200);
    expect(res.headers['content-type']).toMatch(/xml/);
    expect(res.text).toContain(`https://www.chopnow.app/store/${live._id}`);
    expect(res.text).not.toContain(String(pending._id));
  });
});
