/**
 * Sign-up signs a person in before their email is confirmed, so an attacker could register
 * someone else's address with their own password. When the real owner then proves they hold the
 * address (Apple, Google or an emailed login code), the attacker's password and sessions must die.
 * Also: codes are bound to what they were emailed for, and Apple sign-up obeys the admin switch.
 */
process.env.APPLE_CLIENT_ID = 'com.chopnow.chopnow';

const crypto = require('crypto');
const axios = require('axios');
const jwt = require('jsonwebtoken');
const request = require('supertest');
const app = require('./app');
const User = require('../models/User');
const PlatformSettings = require('../models/PlatformSettings');
const appleAuth = require('../utils/appleAuth');
const emailService = require('../utils/emailService');
const { hashCode } = require('../utils/codes');

const VICTIM = 'victim-claim@example.com';
const emailedCode = (sender) => sender.mock.calls.at(-1)[2];

const attackerRegisters = () =>
  request(app)
    .post('/api/v1/users/register')
    .send({ email: VICTIM, password: 'AttackerPass1', firstName: 'Mallory', lastName: 'Mallory' });

const loginWith = (password) =>
  request(app).post('/api/v1/users/login').send({ email: VICTIM, password });

describe('an unverified account claimed by its real owner', () => {
  it('loses the earlier registrant password and sessions after an emailed-code login', async () => {
    // Production runs with verification not required, which is what lets an unverified
    // password login work at all (and so what makes the claim attack possible).
    const settings = await PlatformSettings.getSettings();
    settings.requireEmailVerification = false;
    await settings.save();

    const reg = await attackerRegisters();
    expect(reg.status).toBe(201);
    const attackerToken = reg.body.token;
    expect((await loginWith('AttackerPass1')).status).toBe(200);

    await request(app).post('/api/v1/users/send-otp').send({ email: VICTIM });
    await new Promise((r) => setTimeout(r, 20));
    const code = emailedCode(emailService.sendOTPEmail);
    const owner = await request(app)
      .post('/api/v1/users/verify-otp')
      .send({ email: VICTIM, otp: code });
    expect(owner.status).toBe(200);

    expect((await loginWith('AttackerPass1')).status).toBe(401);
    const stale = await request(app)
      .get('/api/v1/users/profile')
      .set('Authorization', `Bearer ${attackerToken}`);
    expect(stale.status).toBe(401);
    const fresh = await request(app)
      .get('/api/v1/users/profile')
      .set('Authorization', `Bearer ${owner.body.token}`);
    expect(fresh.status).toBe(200);
  });

  it('keeps the password of an account that was already verified', async () => {
    const reg = await attackerRegisters();
    await User.updateOne({ _id: reg.body._id }, { emailVerified: true });

    await request(app).post('/api/v1/users/send-otp').send({ email: VICTIM });
    await new Promise((r) => setTimeout(r, 20));
    const code = emailedCode(emailService.sendOTPEmail);
    await request(app).post('/api/v1/users/verify-otp').send({ email: VICTIM, otp: code });

    expect((await loginWith('AttackerPass1')).status).toBe(200);
  });
});

describe('codes are bound to their purpose', () => {
  it('a login code cannot authorise a payout-details change or a password change', async () => {
    const reg = await attackerRegisters();
    const bearer = { Authorization: `Bearer ${reg.body.token}` };
    await User.updateOne(
      { _id: reg.body._id },
      { otpCode: hashCode('123456'), otpExpires: new Date(Date.now() + 60 * 1000) }
    );

    const sensitive = await request(app)
      .post('/api/v1/users/verify-sensitive-change-otp')
      .set(bearer)
      .send({ otp: '123456' });
    expect(sensitive.status).toBe(400);

    const password = await request(app)
      .put('/api/v1/users/profile/password')
      .set(bearer)
      .send({ otp: '123456', newPassword: 'BrandNewPass9' });
    expect(password.status).toBe(400);
  });
});

describe('Apple sign-up and the registrations switch', () => {
  const KID = 'claim-key';
  const { privateKey, publicKey } = crypto.generateKeyPairSync('rsa', { modulusLength: 2048 });
  const jwk = { ...publicKey.export({ format: 'jwk' }), kid: KID, alg: 'RS256', use: 'sig' };
  const token = (claims = {}) =>
    jwt.sign(
      {
        iss: 'https://appleid.apple.com',
        aud: 'com.chopnow.chopnow',
        sub: 'apple-claim-1',
        email: 'new.apple@example.com',
        email_verified: 'true',
        ...claims,
      },
      privateKey,
      { algorithm: 'RS256', keyid: KID, expiresIn: '10m' }
    );

  let getSpy;
  beforeEach(() => {
    appleAuth.clearKeyCache();
    getSpy = jest.spyOn(axios, 'get').mockResolvedValue({ data: { keys: [jwk] } });
  });
  afterEach(() => getSpy.mockRestore());

  it('refuses to create an account while registrations are switched off', async () => {
    const settings = await PlatformSettings.getSettings();
    settings.allowNewRegistrations = false;
    await settings.save();

    const res = await request(app)
      .post('/api/v1/users/apple-login')
      .send({ identityToken: token() });
    expect(res.status).toBe(403);
    expect(res.body.registrationDisabled).toBe(true);
    expect(await User.countDocuments({ appleId: 'apple-claim-1' })).toBe(0);
  });

  it('wipes the earlier registrant password when Apple links an unverified account', async () => {
    const reg = await request(app).post('/api/v1/users/register').send({
      email: 'new.apple@example.com',
      password: 'AttackerPass1',
      firstName: 'Mallory',
      lastName: 'Mallory',
    });
    expect(reg.status).toBe(201);

    const res = await request(app)
      .post('/api/v1/users/apple-login')
      .send({ identityToken: token() });
    expect(res.status).toBe(200);

    const attacker = await request(app)
      .post('/api/v1/users/login')
      .send({ email: 'new.apple@example.com', password: 'AttackerPass1' });
    expect(attacker.status).toBe(401);
  });
});
