/**
 * Data behind the admin vendor / rider profile pages: payouts filtered to one shop or
 * rider, the previous period in a shop's sales series, and document kinds.
 */
const request = require('supertest');
const app = require('./app');
const { createAdmin, createBusinessOwnerWithBusiness } = require('./fixtures');
const { documentKind } = require('../utils/kycDocuments');

describe('admin payouts filter', () => {
  it('accepts a shop or rider id and refuses a malformed one', async () => {
    const { token } = await createAdmin();
    const { business } = await createBusinessOwnerWithBusiness();
    const ok = await request(app)
      .get(`/api/v1/payouts/admin?business=${business._id}`)
      .set('Authorization', `Bearer ${token}`);
    expect(ok.status).toBe(200);
    expect(Array.isArray(ok.body.payouts)).toBe(true);

    const bad = await request(app)
      .get('/api/v1/payouts/admin?user=not-an-id')
      .set('Authorization', `Bearer ${token}`);
    expect(bad.status).toBe(400);
  });
});

describe('shop sales series', () => {
  it('includes the previous period for the trend', async () => {
    const { token } = await createBusinessOwnerWithBusiness();
    for (const range of ['week', 'month', 'year']) {
      const res = await request(app)
        .get(`/api/v1/analytics/business/series?range=${range}`)
        .set('Authorization', `Bearer ${token}`);
      expect(res.status).toBe(200);
      expect(res.body.previous).toEqual({ totalSales: 0, completedOrders: 0 });
    }
  });
});

describe('verification document kind', () => {
  it('tells images, PDFs and other files apart', () => {
    expect(documentKind({ format: 'pdf' })).toBe('pdf');
    expect(documentKind({ format: 'jpg' })).toBe('image');
    expect(documentKind({ url: 'https://x/a.PNG?v=1' })).toBe('image');
    expect(documentKind({ url: 'https://x/blob' })).toBe('file');
  });
});
