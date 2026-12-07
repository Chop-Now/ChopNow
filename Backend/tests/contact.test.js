/**
 * The public Contact page must really deliver the message to the support inbox
 * (the form used to have no handler at all).
 */
const request = require('supertest');
const app = require('./app');
const emailService = require('../utils/emailService');

const send = (body) => request(app).post('/api/v1/contact').send(body);
const valid = {
  name: 'Aline Uwimana',
  email: 'aline@example.org',
  message: 'Hello, how do I become a vendor on ChopNow?',
};

describe('POST /api/v1/contact', () => {
  beforeEach(() => emailService.sendContactMessage.mockClear());

  it('sends the message to the support inbox with the sender as reply-to', async () => {
    const res = await send(valid);
    expect(res.status).toBe(202);
    expect(emailService.sendContactMessage).toHaveBeenCalledTimes(1);
    const [inbox, payload] = emailService.sendContactMessage.mock.calls[0];
    expect(inbox).toBe('chopnow.app@gmail.com');
    expect(payload).toMatchObject(valid);
    expect(payload.reference).toMatch(/^MSG-[0-9A-F]{8}$/);
    expect(res.body.reference).toBe(payload.reference);
    expect(payload.subject).toBeUndefined();
    expect(payload.orderNumber).toBeUndefined();
  });

  it('passes the optional topic and order number to the support inbox, trimmed', async () => {
    const res = await send({
      ...valid,
      subject: '  Payment or Refund Inquiry  ',
      orderNumber: ' #CN-84920 ',
    });
    expect(res.status).toBe(202);
    const [, payload] = emailService.sendContactMessage.mock.calls[0];
    expect(payload.subject).toBe('Payment or Refund Inquiry');
    expect(payload.orderNumber).toBe('#CN-84920');
  });

  it('passes an optional phone number to the support inbox, trimmed and capped', async () => {
    await send({ ...valid, phone: '  +250 788 000 000  ' });
    let [, payload] = emailService.sendContactMessage.mock.calls[0];
    expect(payload.phone).toBe('+250 788 000 000');

    emailService.sendContactMessage.mockClear();
    await send({ ...valid, phone: '1'.repeat(100) });
    [, payload] = emailService.sendContactMessage.mock.calls[0];
    expect(payload.phone).toHaveLength(30);

    emailService.sendContactMessage.mockClear();
    await send({ ...valid, phone: { $gt: '' } });
    [, payload] = emailService.sendContactMessage.mock.calls[0];
    expect(payload.phone).toBeUndefined();
  });

  it('caps the optional fields and ignores non-text values', async () => {
    await send({ ...valid, subject: 'x'.repeat(300), orderNumber: { $gt: '' } });
    const [, payload] = emailService.sendContactMessage.mock.calls[0];
    expect(payload.subject).toHaveLength(80);
    expect(payload.orderNumber).toBeUndefined();
  });

  it.each([
    [{ ...valid, name: '' }, /name/i],
    [{ ...valid, email: 'nope' }, /valid email/i],
    [{ ...valid, message: 'short' }, /message/i],
    [{ ...valid, email: ['a@b.co'] }, /valid email/i],
  ])('refuses invalid input %#', async (body, expected) => {
    const res = await send(body);
    expect(res.status).toBe(400);
    expect(res.body.message).toMatch(expected);
    expect(emailService.sendContactMessage).not.toHaveBeenCalled();
  });

  it('tells the visitor when the mail provider could not deliver it', async () => {
    emailService.sendContactMessage.mockResolvedValueOnce(false);
    const res = await send(valid);
    expect(res.status).toBe(503);
    expect(res.body.message).toMatch(/chopnow\.app@gmail\.com/);
  });
});
