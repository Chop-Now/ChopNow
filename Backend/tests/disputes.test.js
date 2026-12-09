/**
 * Dispute resolution money-correctness tests (C8)
 *
 * Covers: resolving a dispute with a refund action must actually create a
 * traceable refund record (there is no real pawaPay refund API integrated,
 * so this is the tracked pending_manual RefundRequest queue) and update the
 * order's payment status - not just flip dispute.status to 'resolved' with
 * nothing behind it.
 *
 * Dispute/Payment fixtures are created directly via their models rather than
 * through POST /disputes, to keep this suite focused on resolveDispute's
 * money-correctness rather than dispute creation. See
 * disputes-creation.test.js for coverage of POST /api/v1/disputes itself
 * (previously broken: the request validator's `type` enum didn't match the
 * Dispute model's enum, title/description weren't validated, and the
 * controller read a nonexistent `orderId` field instead of `order` - now
 * fixed).
 */
const request = require('supertest');
const app = require('./app');
const Dispute = require('../models/Dispute');
const Payment = require('../models/Payment');
const Order = require('../models/Order');
const RefundRequest = require('../models/RefundRequest');
const Notification = require('../models/Notification');
const emailService = require('../utils/emailService');
const {
  createConsumer,
  createBusinessOwnerWithBusiness,
  createListing,
  eventually,
} = require('./fixtures');

async function createDisputedOrder() {
  const { business } = await createBusinessOwnerWithBusiness();
  const listing = await createListing(business, { pricing: { price: 4000, currency: 'RWF' } });
  const { token: consumerToken, user: consumer } = await createConsumer();

  const orderRes = await request(app)
    .post('/api/v1/orders')
    .set('Authorization', `Bearer ${consumerToken}`)
    .send({
      listing: listing._id.toString(),
      items: [{ listing: listing._id.toString(), quantity: 1 }],
      fulfillmentType: 'pickup',
      payment: { paymentMethod: 'mobile_money' },
    });
  const order = orderRes.body;

  const payment = await Payment.create({
    order: order._id,
    depositId: `dep-${order._id}`,
    amount: order.pricing.total,
    currency: order.pricing.currency,
    payerPhoneNumber: '+250700000000',
    correspondent: 'MTN_MOMO_RWA',
    status: 'completed',
  });

  const dispute = await Dispute.create({
    order: order._id,
    customer: consumer._id,
    business: business._id,
    type: 'poor_quality',
    title: 'Food was cold',
    description: 'The order arrived cold and inedible on arrival at pickup time.',
  });

  return { dispute, order, payment, business, consumer, consumerToken };
}

// Admin fixture for resolving disputes.
async function createAdmin() {
  const bcrypt = require('bcrypt');
  const User = require('../models/User');
  const email = `admin-dispute-${Date.now()}-${Math.random()}@example.com`;
  const passwordHash = await bcrypt.hash('Password1', 12);
  await User.create({
    email,
    passwordHash,
    firstName: 'Test',
    lastName: 'Admin',
    roles: ['admin'],
    activeRole: 'admin',
    status: 'active',
  });
  const res = await request(app).post('/api/v1/users/login').send({ email, password: 'Password1' });
  return res.body.token;
}

describe('PATCH /api/v1/disputes/:id/resolve - refunds must move money (C8)', () => {
  it('should create a traceable RefundRequest and mark the order refund-pending on full_refund', async () => {
    const { dispute, order, payment } = await createDisputedOrder();
    const adminToken = await createAdmin();

    const res = await request(app)
      .patch(`/api/v1/disputes/${dispute._id}/resolve`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ action: 'full_refund', comment: 'Confirmed cold food on arrival' });

    expect(res.status).toBe(200);
    expect(res.body.status).toBe('resolved');
    expect(res.body.resolution.amount).toBe(order.pricing.total);

    const refundRequest = await RefundRequest.findOne({ dispute: dispute._id });
    expect(refundRequest).not.toBeNull();
    expect(refundRequest.status).toBe('pending_manual');
    expect(refundRequest.amount).toBe(order.pricing.total);
    expect(refundRequest.payment.toString()).toBe(payment._id.toString());

    const updatedOrder = await Order.findById(order._id);
    expect(updatedOrder.payment.paymentStatus).toBe('refund_pending');
  });

  it('tells the customer how their report was settled', async () => {
    const { dispute, consumer } = await createDisputedOrder();
    const adminToken = await createAdmin();

    await request(app)
      .patch('/api/v1/disputes/' + dispute._id + '/resolve')
      .set('Authorization', 'Bearer ' + adminToken)
      .send({ action: 'full_refund', comment: 'Sorry about that.' });

    const note = await eventually(() =>
      Notification.findOne({ user: consumer._id, type: 'dispute_resolved' })
    );
    expect(note).toBeTruthy();
    expect(note.message).toMatch(/refunded in full/);
    expect(note.message).toContain('Sorry about that.');
  });

  it('should honor a partial_refund amount and reject one exceeding the order total', async () => {
    const { dispute, order } = await createDisputedOrder();
    const adminToken = await createAdmin();

    const tooMuch = await request(app)
      .patch(`/api/v1/disputes/${dispute._id}/resolve`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ action: 'partial_refund', amount: order.pricing.total + 1000 });
    expect(tooMuch.status).toBe(400);

    const ok = await request(app)
      .patch(`/api/v1/disputes/${dispute._id}/resolve`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ action: 'partial_refund', amount: 1000 });
    expect(ok.status).toBe(200);
    expect(ok.body.resolution.amount).toBe(1000);

    const refundRequest = await RefundRequest.findOne({ dispute: dispute._id });
    expect(refundRequest.amount).toBe(1000);
  });

  it('should not allow resolving (and re-refunding) the same dispute twice', async () => {
    const { dispute } = await createDisputedOrder();
    const adminToken = await createAdmin();

    const first = await request(app)
      .patch(`/api/v1/disputes/${dispute._id}/resolve`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ action: 'full_refund' });
    expect(first.status).toBe(200);

    const second = await request(app)
      .patch(`/api/v1/disputes/${dispute._id}/resolve`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ action: 'full_refund' });
    expect(second.status).toBe(400);

    const refundRequests = await RefundRequest.find({ dispute: dispute._id });
    expect(refundRequests).toHaveLength(1);
  });

  it('should queue exactly one refund for two concurrent resolve calls', async () => {
    const { dispute } = await createDisputedOrder();
    const adminToken = await createAdmin();

    const results = await Promise.all(
      [1, 2].map(() =>
        request(app)
          .patch(`/api/v1/disputes/${dispute._id}/resolve`)
          .set('Authorization', `Bearer ${adminToken}`)
          .send({ action: 'full_refund' })
      )
    );
    expect(results.map((r) => r.status).sort()).toEqual([200, 400]);
    expect(await RefundRequest.countDocuments({ dispute: dispute._id })).toBe(1);
  });

  it('should not refund more than the order total across refunds for the same order', async () => {
    const { dispute, order, consumer, business } = await createDisputedOrder();
    const adminToken = await createAdmin();
    // e.g. the order was already refunded in part (or in full, by cancellation).
    await RefundRequest.create({
      order: order._id,
      business: business._id,
      customer: consumer._id,
      amount: order.pricing.total - 1000,
      requestedBy: consumer._id,
    });

    const full = await request(app)
      .patch(`/api/v1/disputes/${dispute._id}/resolve`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ action: 'full_refund' });
    expect(full.status).toBe(400);
    // The failed attempt must not leave the dispute stuck as resolved.
    expect((await Dispute.findById(dispute._id)).status).toBe('open');

    const rest = await request(app)
      .patch(`/api/v1/disputes/${dispute._id}/resolve`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ action: 'partial_refund', amount: 1000 });
    expect(rest.status).toBe(200);
  });

  it('should resolve non-refund actions (e.g. rejected) without creating a RefundRequest', async () => {
    const { dispute } = await createDisputedOrder();
    const adminToken = await createAdmin();

    const res = await request(app)
      .patch(`/api/v1/disputes/${dispute._id}/resolve`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ action: 'rejected', comment: 'No evidence of an issue' });

    expect(res.status).toBe(200);
    const refundRequest = await RefundRequest.findOne({ dispute: dispute._id });
    expect(refundRequest).toBeNull();
  });
});

describe('GET /api/v1/disputes/refund-requests - ops queue', () => {
  it('should list pending refund requests for admins', async () => {
    const { dispute } = await createDisputedOrder();
    const adminToken = await createAdmin();

    await request(app)
      .patch(`/api/v1/disputes/${dispute._id}/resolve`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ action: 'full_refund' });

    const res = await request(app)
      .get('/api/v1/disputes/refund-requests')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(res.status).toBe(200);
    expect(res.body.refundRequests.length).toBeGreaterThanOrEqual(1);
    expect(res.body.refundRequests[0].status).toBe('pending_manual');
  });

  it('should record a refund as paid exactly once and mark a fully refunded order refunded', async () => {
    const { dispute, order } = await createDisputedOrder();
    const adminToken = await createAdmin();
    await request(app)
      .patch(`/api/v1/disputes/${dispute._id}/resolve`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ action: 'full_refund' });
    const refund = await RefundRequest.findOne({ dispute: dispute._id });

    const settle = () =>
      request(app)
        .patch(`/api/v1/disputes/refund-requests/${refund._id}`)
        .set('Authorization', `Bearer ${adminToken}`)
        .send({ status: 'completed', notes: 'MTN ref 123' });
    const [first, second] = await Promise.all([settle(), settle()]);
    expect([first.status, second.status].sort()).toEqual([200, 400]);

    const updated = await RefundRequest.findById(refund._id);
    expect(updated.status).toBe('completed');
    expect(updated.notes).toBe('MTN ref 123');
    expect((await Order.findById(order._id)).payment.paymentStatus).toBe('refunded');
  });

  it('settles a part-refunded order back to completed with the amount paid back', async () => {
    const { dispute, order } = await createDisputedOrder();
    const adminToken = await createAdmin();
    await request(app)
      .patch(`/api/v1/disputes/${dispute._id}/resolve`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ action: 'partial_refund', amount: 1000 });
    expect((await Order.findById(order._id)).payment.paymentStatus).toBe('refund_pending');

    const refund = await RefundRequest.findOne({ dispute: dispute._id });
    const res = await request(app)
      .patch(`/api/v1/disputes/refund-requests/${refund._id}`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ status: 'completed' });
    expect(res.status).toBe(200);

    const settled = await Order.findById(order._id);
    expect(settled.payment.paymentStatus).toBe('completed');
    expect(settled.payment.refundedAmount).toBe(1000);
  });

  it('lets an admin correct the note on a settled refund without touching the money or status', async () => {
    const { dispute, order } = await createDisputedOrder();
    const adminToken = await createAdmin();
    await request(app)
      .patch(`/api/v1/disputes/${dispute._id}/resolve`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ action: 'full_refund' });
    const refund = await RefundRequest.findOne({ dispute: dispute._id });
    const patch = (body) =>
      request(app)
        .patch(`/api/v1/disputes/refund-requests/${refund._id}`)
        .set('Authorization', `Bearer ${adminToken}`)
        .send(body);

    // Still waiting: a note alone is refused (it must be settled with a status).
    expect((await patch({ notes: 'too early' })).status).toBe(400);

    expect((await patch({ status: 'completed', notes: '0795758542' })).status).toBe(200);
    const fixed = await patch({ notes: '0794758542' });
    expect(fixed.status).toBe(200);

    const after = await RefundRequest.findById(refund._id);
    expect(after.notes).toBe('0794758542');
    expect(after.status).toBe('completed');
    expect((await Order.findById(order._id)).payment.paymentStatus).toBe('refunded');
  });

  it('should reject an invalid refund outcome', async () => {
    const adminToken = await createAdmin();
    const { dispute } = await createDisputedOrder();
    await request(app)
      .patch(`/api/v1/disputes/${dispute._id}/resolve`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ action: 'full_refund' });
    const refund = await RefundRequest.findOne({ dispute: dispute._id });
    const res = await request(app)
      .patch(`/api/v1/disputes/refund-requests/${refund._id}`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ status: 'pending_manual' });
    expect(res.status).toBe(400);
  });
});

describe('refund outcome notices', () => {
  const settleWith = async (status) => {
    const { dispute, order } = await createDisputedOrder();
    const adminToken = await createAdmin();
    await request(app)
      .patch(`/api/v1/disputes/${dispute._id}/resolve`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ action: 'full_refund' });
    const refund = await RefundRequest.findOne({ dispute: dispute._id });
    emailService.sendRefundCompletedEmail.mockClear();
    const res = await request(app)
      .patch(`/api/v1/disputes/refund-requests/${refund._id}`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ status });
    expect(res.status).toBe(200);
    return { order, refund };
  };

  it('tells the customer, in the app and by email, once the refund has been sent', async () => {
    const { order, refund } = await settleWith('completed');
    const note = await Notification.findOne({ user: order.customer, type: 'refund_completed' });
    expect(note).not.toBeNull();
    expect(note.message).toContain(order.orderNumber);
    expect(emailService.sendRefundCompletedEmail).toHaveBeenCalledTimes(1);
    const [, , sentOrder, amount] = emailService.sendRefundCompletedEmail.mock.calls[0];
    expect(sentOrder.orderNumber).toBe(order.orderNumber);
    expect(amount).toBe(refund.amount);
  });

  it('tells the customer in the app (no refund email) when the refund could not be sent', async () => {
    const { order } = await settleWith('failed');
    expect(
      await Notification.findOne({ user: order.customer, type: 'refund_failed' })
    ).not.toBeNull();
    expect(
      await Notification.findOne({ user: order.customer, type: 'refund_completed' })
    ).toBeNull();
    expect(emailService.sendRefundCompletedEmail).not.toHaveBeenCalled();
  });
});

describe('the shop is told everything about a complaint (transparency emails)', () => {
  const resolveWith = async (body) => {
    const made = await createDisputedOrder();
    const adminToken = await createAdmin();
    emailService.sendVendorComplaintResolvedEmail.mockClear();
    const res = await request(app)
      .patch(`/api/v1/disputes/${made.dispute._id}/resolve`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send(body);
    expect(res.status).toBe(200);
    await eventually(() => emailService.sendVendorComplaintResolvedEmail.mock.calls.length > 0);
    return { ...made, res, args: emailService.sendVendorComplaintResolvedEmail.mock.calls[0] };
  };

  it('emails the shop a copy of the complaint when a customer files it', async () => {
    const { order, consumerToken, consumer } = await createDisputedOrder();
    await Dispute.deleteMany({ order: order._id });
    // The fixture's payment is settled but the order is still waiting on the callback; a customer
    // can only report a paid order, so move it on as the payment callback would.
    await Order.updateOne({ _id: order._id }, { status: 'confirmed' });
    emailService.sendVendorComplaintOpenedEmail.mockClear();

    const res = await request(app)
      .post('/api/v1/disputes')
      .set('Authorization', `Bearer ${consumerToken}`)
      .send({
        order: order._id,
        reason: 'Food quality issue',
        description: 'It came in spoilt and smelling bad.',
      });
    expect(res.status).toBe(201);

    await eventually(() => emailService.sendVendorComplaintOpenedEmail.mock.calls.length > 0);
    const [, , details] = emailService.sendVendorComplaintOpenedEmail.mock.calls[0];
    expect(details.order.orderNumber).toBe(order.orderNumber);
    expect(details.dispute.description).toContain('spoilt');
    expect(details.customerName).toContain(consumer.firstName);
  });

  it('can send the shop a fresh copy of a complaint, once a minute, and only for staff or the shop', async () => {
    const { dispute, order, consumerToken } = await createDisputedOrder();
    const adminToken = await createAdmin();
    emailService.sendVendorComplaintOpenedEmail.mockClear();

    const denied = await request(app)
      .post(`/api/v1/disputes/${dispute._id}/resend-shop-email`)
      .set('Authorization', `Bearer ${consumerToken}`);
    expect(denied.status).toBe(403);
    expect(emailService.sendVendorComplaintOpenedEmail).not.toHaveBeenCalled();

    const res = await request(app)
      .post(`/api/v1/disputes/${dispute._id}/resend-shop-email`)
      .set('Authorization', `Bearer ${adminToken}`);
    expect(res.status).toBe(200);
    expect(res.body.sent).toEqual(['complaint']);
    const [, , details] = emailService.sendVendorComplaintOpenedEmail.mock.calls[0];
    expect(details.order.orderNumber).toBe(order.orderNumber);

    const again = await request(app)
      .post(`/api/v1/disputes/${dispute._id}/resend-shop-email`)
      .set('Authorization', `Bearer ${adminToken}`);
    expect(again.status).toBe(429);
    expect(emailService.sendVendorComplaintOpenedEmail).toHaveBeenCalledTimes(1);
  });

  it("emails the shop what was taken, why and how it was worked out when it is the shop's fault", async () => {
    const { res, order, args } = await resolveWith({
      action: 'partial_refund',
      amount: 1000,
      comment: 'Food was bad',
    });
    const [, , d] = args;
    expect(d.fundedBy).toBe('vendor');
    expect(d.vendorDeduction).toBeGreaterThan(0);
    expect(d.refundAmount).toBe(1000);
    expect(d.order.orderNumber).toBe(order.orderNumber);
    expect(d.dispute.resolution.comment).toBe('Food was bad');
    // And the same figures are on the dispute the shop can open in the app.
    expect(res.body.resolution.vendorDeduction).toBe(d.vendorDeduction);
    expect(res.body.resolution.fundedBy).toBe('vendor');
  });

  it('emails the shop that nothing was taken when ChopNow covers the refund', async () => {
    const { args } = await resolveWith({
      action: 'partial_refund',
      amount: 1000,
      refundFundedBy: 'platform',
    });
    expect(args[2].fundedBy).toBe('platform');
    expect(args[2].vendorDeduction).toBe(0);
  });

  it('emails the shop even when the complaint is rejected (no money moves)', async () => {
    const { args } = await resolveWith({ action: 'rejected', comment: 'No evidence' });
    expect(args[2].vendorDeduction ?? 0).toBe(0);
    expect(args[2].dispute.resolution.action).toBe('rejected');
  });
});

describe('vendor complaint emails render', () => {
  const axios = require('axios');
  const actual = jest.requireActual('../utils/emailService');
  const order = {
    orderNumber: 'ORD-1',
    pricing: { total: 20, vendorAmount: 18, currency: 'RWF' },
  };
  let post;
  beforeEach(() => {
    process.env.BREVO_API_KEY = 'test-key';
    post = jest.spyOn(axios, 'post').mockResolvedValue({ status: 201 });
  });
  afterEach(() => {
    post.mockRestore();
    delete process.env.BREVO_API_KEY;
  });

  it('spells out the deduction, the customer, the reason and the maths', async () => {
    await actual.sendVendorComplaintResolvedEmail('shop@example.com', 'Luvio', {
      order,
      dispute: {
        ticketNumber: 'TKT-AAAA1111',
        description: 'Food was bad <b>x</b>',
        resolution: { action: 'partial_refund', comment: 'Confirmed with the customer' },
      },
      customerName: 'Ada Obi',
      refundAmount: 10,
      fundedBy: 'vendor',
      vendorDeduction: 9,
      balanceAfter: 162,
      orderCompleted: true,
    });
    const [, body] = post.mock.calls[0];
    expect(body.subject).toContain('ORD-1');
    expect(body.subject).toContain('RWF 9 deducted');
    const html = body.htmlContent;
    expect(html).toContain('Ada Obi');
    expect(html).toContain('TKT-AAAA1111');
    expect(html).toContain('RWF 9 was taken from your earnings');
    expect(html).toContain('10 refunded x RWF 18');
    expect(html).toContain('Your balance after this is RWF 162');
    expect(html).toContain('Confirmed with the customer');
    expect(html).not.toContain('<b>x</b>'); // the customer's text is escaped
  });

  it('says plainly when nothing was taken', async () => {
    await actual.sendVendorComplaintResolvedEmail('shop@example.com', 'Luvio', {
      order,
      dispute: { description: 'Late', resolution: { action: 'partial_refund' } },
      customerName: 'Ada Obi',
      refundAmount: 10,
      fundedBy: 'platform',
      vendorDeduction: 0,
    });
    const html = post.mock.calls[0][1].htmlContent;
    expect(html).toContain('Nothing was taken from you');
    expect(post.mock.calls[0][1].subject).not.toContain('deducted');
  });

  it('gives the shop a copy of a new complaint with no money taken', async () => {
    await actual.sendVendorComplaintOpenedEmail('shop@example.com', 'Luvio', {
      order,
      dispute: {
        ticketNumber: 'TKT-BBBB2222',
        type: 'poor_quality',
        description: 'Spoilt',
        evidence: ['a', 'b'],
      },
      customerName: 'Ada Obi',
    });
    const html = post.mock.calls[0][1].htmlContent;
    expect(html).toContain('Ada Obi');
    expect(html).toContain('ORD-1');
    expect(html).toContain('Food quality');
    expect(html).toContain('no money has been taken');
  });
});
