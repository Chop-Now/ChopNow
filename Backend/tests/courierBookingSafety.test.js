/**
 * Booking a rider can take up to two minutes. While that runs, and when it fails:
 *  - the shop's connection stays open long enough to hear the answer;
 *  - nobody can cancel (and be refunded for) an order a rider may already be coming for;
 *  - the ChopNow team is emailed when a paid order has no rider, without a flood of repeats.
 * The courier is a fake here: no test can reach the real one.
 */
const http = require('http');
const request = require('supertest');
const app = require('./app');
const Order = require('../models/Order');
const RefundRequest = require('../models/RefundRequest');
const courier = require('../services/movingManService');
const { sendOpsCourierFailedEmail } = require('../utils/emailService');
const { cancelOrderAndRestoreInventory } = require('../controllers/orderController');
const {
  createBusinessOwnerWithBusiness,
  createConsumer,
  createListing,
  placePaidOrder,
} = require('./fixtures');

const DROP = {
  address: 'KG 108 Street, Remera',
  location: { lat: -1.958722, lng: 30.119739 },
  recipientPhone: '0788 123 456',
};
const json = (status, body) => ({ ok: status < 400, status, json: async () => body });
const PRICE = { amount_rwf: 1370, distance_km: 3.85, est_minutes: 8 };
const BOOKED = json(201, { ok: true, booking_reference: 'MM-1010-A01', price: PRICE });
const refusal = (code) => json(503, { ok: false, error: { code, message: 'x' } });
const wait = (ms) => new Promise((r) => setTimeout(r, ms));

const realFetch = global.fetch;
let bookings;
let answerBooking;
let quoteDelay;
beforeEach(() => {
  process.env.MOVING_MAN_API_KEY = 'mm_test_key';
  process.env.MOVING_MAN_COMPANY = 'ChopNow';
  courier.resetForTests();
  bookings = 0;
  quoteDelay = 0;
  answerBooking = async () => BOOKED;
  global.fetch = jest.fn(async (url) => {
    if (new URL(url).pathname === '/api/quote') {
      await wait(quoteDelay);
      return json(200, { ok: true, price: PRICE });
    }
    bookings += 1;
    return answerBooking();
  });
  sendOpsCourierFailedEmail?.mockClear();
});
afterEach(() => {
  process.env.MOVING_MAN_API_KEY = '';
  process.env.MOVING_MAN_COMPANY = '';
  global.fetch = realFetch;
});

async function paidDeliveryOrder() {
  const vendor = await createBusinessOwnerWithBusiness({
    name: 'Kigali Bakery',
    location: { type: 'Point', coordinates: [30.0935, -1.9515] },
  });
  const listing = await createListing(vendor.business, {
    fulfillment: 'delivery',
    pricing: { price: 3000 },
  });
  const customer = await createConsumer();
  const { order } = await placePaidOrder(customer.token, listing, {
    fulfillmentType: 'delivery',
    deliveryDetails: DROP,
  });
  return { vendor, customer, listing, order };
}
const send = (vendor, order) =>
  request(app)
    .put(`/api/v1/orders/${order._id}/status`)
    .set('Authorization', `Bearer ${vendor.token}`)
    .send({ status: 'out_for_delivery' });
const cancel = (person, order) =>
  request(app)
    .put(`/api/v1/orders/${order._id}/cancel`)
    .set('Authorization', `Bearer ${person.token}`)
    .send({});

describe('waiting for a slow courier', () => {
  // The real server closes quiet connections after 30 s; here that is shrunk to 600 ms.
  const overSlowServer = async (method, path, token, body) => {
    const server = http.createServer(app);
    server.timeout = 600;
    await new Promise((r) => server.listen(0, '127.0.0.1', r));
    try {
      return await new Promise((resolve, reject) => {
        const data = JSON.stringify(body);
        const req = http.request(
          {
            host: '127.0.0.1',
            port: server.address().port,
            method,
            path,
            agent: false,
            headers: {
              'Content-Type': 'application/json',
              'Content-Length': Buffer.byteLength(data),
              ...(token ? { Authorization: `Bearer ${token}` } : {}),
            },
          },
          (res) => {
            let text = '';
            res.on('data', (c) => (text += c));
            res.on('end', () => resolve({ status: res.statusCode, body: JSON.parse(text) }));
          }
        );
        req.on('error', reject);
        req.end(data);
      });
    } finally {
      server.closeAllConnections();
      await new Promise((r) => server.close(r));
    }
  };

  it('keeps the shop connected until the rider is booked', async () => {
    const { vendor, order } = await paidDeliveryOrder();
    answerBooking = async () => {
      await wait(1800);
      return BOOKED;
    };
    const res = await overSlowServer('PUT', `/api/v1/orders/${order._id}/status`, vendor.token, {
      status: 'out_for_delivery',
    });
    expect(res.status).toBe(200);
    expect(res.body.status).toBe('out_for_delivery');
  });

  it('keeps the customer connected until the delivery is priced', async () => {
    const { listing } = await paidDeliveryOrder();
    courier.resetForTests();
    quoteDelay = 1800;
    const res = await overSlowServer('POST', '/api/v1/orders/quote', null, {
      items: [{ listing: listing._id.toString(), quantity: 1 }],
      fulfillmentType: 'delivery',
      deliveryDetails: DROP,
    });
    expect(res.status).toBe(200);
    expect(res.body.totals.deliveryFee).toBe(1370);
  });
});

describe('while a rider is being booked', () => {
  // Starts a booking that stays open until release() is called.
  async function bookingInProgress() {
    const made = await paidDeliveryOrder();
    let release;
    const held = new Promise((r) => (release = r));
    answerBooking = () => held;
    const sending = send(made.vendor, made.order).then((r) => r);
    for (let i = 0; i < 100 && !bookings; i++) await wait(20);
    expect(bookings).toBe(1);
    return { ...made, release, sending };
  }

  it('the customer cannot cancel, and the booking still completes', async () => {
    const { customer, order, release, sending } = await bookingInProgress();
    const refused = await cancel(customer, order);
    expect(refused.status).toBe(409);
    expect(refused.body.code).toBe('COURIER_BOOKING_IN_PROGRESS');

    release(BOOKED);
    expect((await sending).status).toBe(200);
    const stored = await Order.findById(order._id).lean();
    expect(stored.status).toBe('out_for_delivery');
    expect(stored.courier.bookingReference).toBe('MM-1010-A01');
    expect(await RefundRequest.countDocuments()).toBe(0);
  });

  it('an automatic cancellation leaves the order alone', async () => {
    const { order, release, sending } = await bookingInProgress();
    const fresh = await Order.findById(order._id).populate('listing');
    expect(await cancelOrderAndRestoreInventory(fresh, { reason: 'job' })).toBe(false);
    release(BOOKED);
    expect((await sending).status).toBe(200);
  });

  it('a second tap does not start a second booking', async () => {
    const { vendor, order, release, sending } = await bookingInProgress();
    const second = await send(vendor, order);
    expect(second.status).toBe(409);
    expect(second.body.code).toBe('COURIER_BOOKING_IN_PROGRESS');
    release(BOOKED);
    expect((await sending).status).toBe(200);
    expect(bookings).toBe(1);
  });

  it('a booking cut off by a restart does not lock the order for good', async () => {
    const { vendor, order } = await paidDeliveryOrder();
    await Order.updateOne(
      { _id: order._id },
      { $set: { courierBookingStartedAt: new Date(Date.now() - 10 * 60 * 1000) } }
    );
    expect((await send(vendor, order)).status).toBe(200);
  });
});

describe('when no rider could be booked', () => {
  it('emails the team with the order and the reason, and the customer can still cancel', async () => {
    const { vendor, customer, order } = await paidDeliveryOrder();
    answerBooking = async () => refusal('UPSTREAM_REJECTED');
    expect((await send(vendor, order)).status).toBe(503);

    expect(sendOpsCourierFailedEmail).toHaveBeenCalledTimes(1);
    const [inbox, details] = sendOpsCourierFailedEmail.mock.calls[0];
    expect(inbox).toMatch(/@/);
    expect(details).toMatchObject({
      orderNumber: order.orderNumber,
      shopName: 'Kigali Bakery',
      code: 'UPSTREAM_REJECTED',
      uncertain: false,
    });
    expect((await cancel(customer, order)).status).toBe(200);
  });

  it('sends one email for repeated tries, and another if it is still failing later', async () => {
    const { vendor, order } = await paidDeliveryOrder();
    answerBooking = async () => refusal('NOT_ACCEPTING_ORDERS');
    await send(vendor, order);
    await send(vendor, order);
    expect(sendOpsCourierFailedEmail).toHaveBeenCalledTimes(1);

    await Order.updateOne(
      { _id: order._id },
      { $set: { courierAlertSentAt: new Date(Date.now() - 31 * 60 * 1000) } }
    );
    await send(vendor, order);
    expect(sendOpsCourierFailedEmail).toHaveBeenCalledTimes(2);
  });

  it('says a rider may still be coming when the courier never answered', async () => {
    const { vendor, order } = await paidDeliveryOrder();
    answerBooking = async () => {
      throw new Error('The operation was aborted due to timeout');
    };
    const res = await send(vendor, order);
    expect(res.status).toBe(503);
    expect(res.body.message).toMatch(/may still be on the way/);
    expect(sendOpsCourierFailedEmail.mock.calls[0][1].uncertain).toBe(true);
  });

  it('still answers the shop when the email itself cannot be sent', async () => {
    const { vendor, order } = await paidDeliveryOrder();
    answerBooking = async () => refusal('UPSTREAM_REJECTED');
    sendOpsCourierFailedEmail.mockRejectedValueOnce(new Error('mail down'));
    const res = await send(vendor, order);
    expect(res.status).toBe(503);
    expect(res.body.code).toBe('COURIER_BOOKING_FAILED');
  });

  it('sends no email when the rider is booked', async () => {
    const { vendor, order } = await paidDeliveryOrder();
    expect((await send(vendor, order)).status).toBe(200);
    expect(sendOpsCourierFailedEmail).not.toHaveBeenCalled();
  });
});
