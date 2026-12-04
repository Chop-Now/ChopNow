/**
 * A suspended (or not yet approved) shop must not be able to put a listing back on sale by editing
 * it. Creating one is already refused; the edit route must not be a way round that.
 */
jest.mock('../utils/cloudinaryUpload', () => ({
  uploadToCloudinary: jest.fn().mockResolvedValue({ secure_url: 'https://cdn.example/x.jpg' }),
  uploadMultipleToCloudinary: jest.fn(),
}));
const request = require('supertest');
const app = require('./app');
const Business = require('../models/Business');
const Listing = require('../models/Listing');
const { createBusinessOwnerWithBusiness, createListing } = require('./fixtures');

const put = (token, id, body) =>
  request(app).put(`/api/v1/listings/${id}`).set('Authorization', `Bearer ${token}`).send(body);

describe('editing a listing of a shop that is not allowed to sell', () => {
  it('refuses to set it active while the shop is suspended', async () => {
    const { token, business } = await createBusinessOwnerWithBusiness();
    const listing = await createListing(business, { status: 'inactive' });
    await Business.updateOne({ _id: business._id }, { status: 'suspended' });

    const res = await put(token, listing._id, { status: 'active' });
    expect(res.status).toBe(403);
    expect((await Listing.findById(listing._id).lean()).status).toBe('inactive');
  });

  it('still lets the shop pause or edit text while suspended', async () => {
    const { token, business } = await createBusinessOwnerWithBusiness();
    const listing = await createListing(business);
    await Business.updateOne({ _id: business._id }, { status: 'suspended' });

    const res = await put(token, listing._id, { description: 'Updated text' });
    expect(res.status).toBe(200);
  });

  it('lets an approved shop activate as before', async () => {
    const { token, business } = await createBusinessOwnerWithBusiness();
    const listing = await createListing(business, { status: 'inactive' });
    const res = await put(token, listing._id, { status: 'active' });
    expect(res.status).toBe(200);
    expect(res.body.status).toBe('active');
  });
});
