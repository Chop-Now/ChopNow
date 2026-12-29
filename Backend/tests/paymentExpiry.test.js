/**
 * Pending-payment expiry + payment test-mode gating.
 *
 * - The expiry job must not cancel an order that got paid (or was already
 *   cancelled) between its find and its write, and must release stock once.
 * - A COMPLETED callback arriving after the expiry job timed the payment out
 *   is real money: it must be queued for refund, not ignored.
 * - C5: simulated payments are never allowed in pawaPay production, whatever
 *   PAYMENT_TEST_MODE says.
 */
const axios = require('axios');
const mongoose = require('mongoose');
const request = require('supertest');
const app = require('./app');
const Order = require('../models/Order');
const Payment = require('../models/Payment');
const Listing = require('../models/Listing');
const RefundRequest = require('../models/RefundRequest');
const { expirePendingPayments } = require('../services/pendingPaymentExpiryJob');
const { isPaymentTestMode } = require('../controllers/paymentController');
const {
  createConsumer,
  createBusinessOwnerWithBusiness,
  createListing,
  placePendingMobileMoneyOrder,
} = require('./fixtures');

const HOUR_AGO = new Date(Date.now() - 60 * 60 * 1000);

async function stalePendingOrder() {
  const { business } = await createBusinessOwnerWithBusiness();
  const listing = await createListing(business, { inventory: { quantity: 5 } });
  const { token } = await createConsumer();
  const { order, depositId } = await placePendingMobileMoneyOrder(token, listing, { quantity: 2 });
  await Order.collection.updateOne(
    { _id: new mongoose.Types.ObjectId(order._id) },
    { $set: { createdAt: HOUR_AGO } }
  );
  return { order, listing, depositId };
}

describe('pendingPaymentExpiryJob', () => {
  it('should cancel a stale unpaid order, fail its payment and release stock once', async () => {
    const { order, listing, depositId } = await stalePendingOrder();

    await Promise.all([expirePendingPayments(), expirePendingPayments()]);

    const updatedOrder = await Order.findById(order._id);
    expect(updatedOrder.status).toBe('cancelled');
    expect(updatedOrder.payment.paymentStatus).toBe('failed');
    const payment = await Payment.findOne({ depositId });
    expect(payment.status).toBe('failed');
    expect(payment.failureReason.code).toBe('TIMEOUT');
    expect((await Listing.findById(listing._id)).inventory.quantity).toBe(5);
  });

  it('should leave an order alone if it was paid before the job wrote', async () => {
    const { order, listing, depositId } = await stalePendingOrder();
    await request(app).post('/api/v1/payments/webhook').send({ depositId, status: 'COMPLETED' });

    await expirePendingPayments();

    expect((await Order.findById(order._id)).status).toBe('paid');
    expect((await Listing.findById(listing._id)).inventory.quantity).toBe(3);
  });

  it('should queue a refund when the payment completes after being timed out', async () => {
    const { order, depositId } = await stalePendingOrder();
    await expirePendingPayments();

    const res = await request(app)
      .post('/api/v1/payments/webhook')
      .send({ depositId, status: 'COMPLETED', providerTransactionId: 'late' });
    expect(res.status).toBe(200);

    const updatedOrder = await Order.findById(order._id);
    expect(updatedOrder.status).toBe('cancelled');
    expect(updatedOrder.payment.paymentStatus).toBe('refund_pending');
    expect(await RefundRequest.countDocuments({ order: order._id })).toBe(1);
    expect((await Payment.findOne({ depositId })).status).toBe('completed');
  });
});

describe('pendingPaymentExpiryJob asks pawaPay before cancelling', () => {
  const saved = {};
  const KEYS = ['PAWAPAY_ENVIRONMENT', 'PAYMENT_TEST_MODE', 'PAWAPAY_API_KEY'];
  let stale;
  let ask;

  beforeEach(async () => {
    stale = await stalePendingOrder();
    KEYS.forEach((k) => (saved[k] = process.env[k]));
    process.env.PAWAPAY_ENVIRONMENT = 'sandbox';
    process.env.PAYMENT_TEST_MODE = 'false';
    process.env.PAWAPAY_API_KEY = 'test-key';
    ask = jest.spyOn(axios, 'get');
  });
  afterEach(() => {
    ask.mockRestore();
    KEYS.forEach((k) => {
      if (saved[k] === undefined) delete process.env[k];
      else process.env[k] = saved[k];
    });
  });
  const answer = (status) => ask.mockResolvedValue({ data: { status: 'FOUND', data: { status } } });
  const orderStatus = async () => (await Order.findById(stale.order._id)).status;

  it('keeps an order that was paid but whose callback never arrived', async () => {
    answer('COMPLETED');
    await expirePendingPayments();

    expect(await orderStatus()).toBe('paid');
    expect((await Payment.findOne({ depositId: stale.depositId })).status).toBe('completed');
    expect((await Listing.findById(stale.listing._id)).inventory.quantity).toBe(3);
    expect(await RefundRequest.countDocuments()).toBe(0);
  });

  it('cancels when pawaPay says the payment failed or was never made', async () => {
    answer('FAILED');
    await expirePendingPayments();
    expect(await orderStatus()).toBe('cancelled');
  });

  it.each([
    ['is still processing it', () => answer('PROCESSING')],
    ['cannot be reached', () => ask.mockRejectedValue(new Error('timeout'))],
  ])('waits while pawaPay %s, then gives the stock back after 2 hours', async (_name, setUp) => {
    setUp();
    await expirePendingPayments();
    expect(await orderStatus()).toBe('pending_payment');

    await Order.collection.updateOne(
      { _id: new mongoose.Types.ObjectId(stale.order._id) },
      { $set: { createdAt: new Date(Date.now() - 3 * 60 * 60 * 1000) } }
    );
    await expirePendingPayments();
    expect(await orderStatus()).toBe('cancelled');
    expect((await Listing.findById(stale.listing._id)).inventory.quantity).toBe(5);
  });
});

describe('isPaymentTestMode (C5)', () => {
  const saved = {};
  beforeEach(() => {
    saved.env = process.env.PAWAPAY_ENVIRONMENT;
    saved.mode = process.env.PAYMENT_TEST_MODE;
  });
  afterEach(() => {
    if (saved.env === undefined) delete process.env.PAWAPAY_ENVIRONMENT;
    else process.env.PAWAPAY_ENVIRONMENT = saved.env;
    if (saved.mode === undefined) delete process.env.PAYMENT_TEST_MODE;
    else process.env.PAYMENT_TEST_MODE = saved.mode;
  });

  it('is never on in pawaPay production, even with PAYMENT_TEST_MODE=true', () => {
    process.env.PAWAPAY_ENVIRONMENT = 'production';
    process.env.PAYMENT_TEST_MODE = 'true';
    expect(isPaymentTestMode()).toBe(false);
  });

  it('is on in sandbox unless explicitly disabled', () => {
    process.env.PAWAPAY_ENVIRONMENT = 'sandbox';
    delete process.env.PAYMENT_TEST_MODE;
    expect(isPaymentTestMode()).toBe(true);
    process.env.PAYMENT_TEST_MODE = 'false';
    expect(isPaymentTestMode()).toBe(false);
  });
});
