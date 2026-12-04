/**
 * A shop's "pause orders" switch: while it is off, customers can still see the shop but a new
 * order is refused with a clear message; turning it back on lets orders through again.
 */
jest.mock('../utils/cloudinaryUpload', () => ({
  uploadToCloudinary: jest.fn().mockResolvedValue({ secure_url: 'https://cdn.example/doc.pdf' }),
  uploadMultipleToCloudinary: jest.fn(),
}));
const request = require('supertest');
const app = require('./app');
const Business = require('../models/Business');
const {
  createConsumer,
  createBusinessOwnerWithBusiness,
  createListing,
  enableCashPayments,
} = require('./fixtures');

const putShop = (token, id, body) =>
  request(app).put(`/api/v1/businesses/${id}`).set('Authorization', `Bearer ${token}`).send(body);

const order = (token, listing) =>
  request(app)
    .post('/api/v1/orders')
    .set('Authorization', `Bearer ${token}`)
    .send({
      listing: String(listing._id),
      items: [{ listing: String(listing._id), quantity: 1 }],
      fulfillmentType: 'pickup',
      payment: { paymentMethod: 'cash' },
    });

describe('shop pause switch (acceptingOrders)', () => {
  beforeEach(enableCashPayments);

  it('is on by default', async () => {
    const { business } = await createBusinessOwnerWithBusiness();
    const saved = await Business.findById(business._id).lean();
    expect(saved.acceptingOrders).not.toBe(false);
  });

  it('lets the owner pause and resume, and refuses orders only while paused', async () => {
    const { token: ownerToken, business } = await createBusinessOwnerWithBusiness();
    const listing = await createListing(business, { inventory: { quantity: 10 } });
    const { token } = await createConsumer();

    expect((await putShop(ownerToken, business._id, { acceptingOrders: false })).status).toBe(200);
    expect((await Business.findById(business._id).lean()).acceptingOrders).toBe(false);

    const refused = await order(token, listing);
    expect(refused.status).toBe(400);
    expect(JSON.stringify(refused.body)).toMatch(/not taking new orders/);

    // a price check is refused the same way, so the cart tells the customer before they pay
    const quote = await request(app)
      .post('/api/v1/orders/quote')
      .send({
        items: [{ listing: String(listing._id), quantity: 1 }],
        fulfillmentType: 'pickup',
        paymentMethod: 'cash',
      });
    expect(quote.status).toBe(400);

    expect((await putShop(ownerToken, business._id, { acceptingOrders: true })).status).toBe(200);
    expect((await order(token, listing)).status).toBe(201);
  });

  it('rejects a value that is not true or false', async () => {
    const { token, business } = await createBusinessOwnerWithBusiness();
    const res = await putShop(token, business._id, { acceptingOrders: 'maybe' });
    expect(res.status).toBe(400);
  });

  it("does not let another shop owner pause someone else's shop", async () => {
    const { business } = await createBusinessOwnerWithBusiness();
    const { token: stranger } = await createBusinessOwnerWithBusiness();
    const res = await putShop(stranger, business._id, { acceptingOrders: false });
    expect(res.status).toBe(403);
    expect((await Business.findById(business._id).lean()).acceptingOrders).not.toBe(false);
  });
});
