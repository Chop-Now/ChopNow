/**
 * Sign in with Apple: POST /api/v1/users/apple-login
 *
 * Real RS256 tokens are signed with a throwaway key and Apple's public-key list is served from a
 * stand-in, so the signature, issuer, audience, expiry and nonce checks all run for real.
 */
process.env.APPLE_CLIENT_ID = 'com.chopnow.chopnow';

const crypto = require('crypto');
const axios = require('axios');
const jwt = require('jsonwebtoken');
const request = require('supertest');
const app = require('./app');
const User = require('../models/User');
const appleAuth = require('../utils/appleAuth');

const KID = 'test-key-1';
const { privateKey, publicKey } = crypto.generateKeyPairSync('rsa', { modulusLength: 2048 });
const otherKey = crypto.generateKeyPairSync('rsa', { modulusLength: 2048 }).privateKey;
const jwk = { ...publicKey.export({ format: 'jwk' }), kid: KID, alg: 'RS256', use: 'sig' };

const sha256Hex = (v) => crypto.createHash('sha256').update(v).digest('hex');

const makeToken = (claims = {}, { key = privateKey, kid = KID, expiresIn = '10m' } = {}) =>
  jwt.sign(
    {
      iss: 'https://appleid.apple.com',
      aud: 'com.chopnow.chopnow',
      sub: 'apple-user-001',
      email: 'apple.person@example.com',
      email_verified: 'true',
      ...claims,
    },
    key,
    { algorithm: 'RS256', keyid: kid, expiresIn }
  );

let getSpy;
beforeEach(() => {
  appleAuth.clearKeyCache();
  process.env.APPLE_CLIENT_ID = 'com.chopnow.chopnow';
  getSpy = jest.spyOn(axios, 'get').mockResolvedValue({ data: { keys: [jwk] } });
});
afterEach(() => getSpy.mockRestore());

const post = (body) => request(app).post('/api/v1/users/apple-login').send(body);

describe('POST /api/v1/users/apple-login', () => {
  it('rejects a request without an identityToken', async () => {
    const res = await post({});
    expect(res.status).toBe(400);
    expect(getSpy).not.toHaveBeenCalled();
  });

  it('answers 503 (not a crash) when Apple sign-in is not configured on the server', async () => {
    delete process.env.APPLE_CLIENT_ID;
    const res = await post({ identityToken: makeToken() });
    expect(res.status).toBe(503);
    expect(res.body).not.toHaveProperty('token');
  });

  it('creates a new account from a valid token, using the name the app passes along', async () => {
    const res = await post({
      identityToken: makeToken(),
      firstName: 'Amina',
      lastName: 'Uwase',
    });

    expect(res.status).toBe(200);
    expect(res.body).toHaveProperty('token');
    expect(res.body).toHaveProperty('refreshToken');
    expect(res.body.email).toBe('apple.person@example.com');
    expect(res.body.firstName).toBe('Amina');
    expect(res.body.lastName).toBe('Uwase');
    expect(res.body.roles).toEqual(['consumer']);

    const user = await User.findOne({ email: 'apple.person@example.com' });
    expect(user.appleId).toBe('apple-user-001');
    expect(user.emailVerified).toBe(true);
  });

  it('accepts email_verified as a real boolean as well as the string "true"', async () => {
    const res = await post({
      identityToken: makeToken({
        sub: 'apple-bool',
        email: 'bool@example.com',
        email_verified: true,
      }),
    });
    expect(res.status).toBe(200);
  });

  it('logs the same person back in by their Apple id, with no second account', async () => {
    await post({ identityToken: makeToken(), firstName: 'Amina', lastName: 'Uwase' });
    // Later sign-ins: Apple sends no name, and the app may not send the email either.
    const second = await post({ identityToken: makeToken({ email: undefined }) });

    expect(second.status).toBe(200);
    expect(second.body.firstName).toBe('Amina');
    expect(await User.countDocuments({ appleId: 'apple-user-001' })).toBe(1);
  });

  it('links to an existing account with the same VERIFIED email instead of duplicating it', async () => {
    const existing = await User.create({
      email: 'apple.person@example.com',
      passwordHash: 'x'.repeat(20),
      firstName: 'Existing',
      lastName: 'Buyer',
      roles: ['consumer'],
      activeRole: 'consumer',
    });

    const res = await post({ identityToken: makeToken() });

    expect(res.status).toBe(200);
    expect(String(res.body._id)).toBe(String(existing._id));
    expect(res.body.firstName).toBe('Existing');
    const reloaded = await User.findById(existing._id);
    expect(reloaded.appleId).toBe('apple-user-001');
    expect(await User.countDocuments({ email: 'apple.person@example.com' })).toBe(1);
  });

  it('never logs an UNVERIFIED email into an existing account', async () => {
    await User.create({
      email: 'victim@example.com',
      passwordHash: 'x'.repeat(20),
      firstName: 'Victim',
      lastName: 'Buyer',
      roles: ['consumer'],
      activeRole: 'consumer',
    });

    const res = await post({
      identityToken: makeToken({
        sub: 'apple-attacker',
        email: 'victim@example.com',
        email_verified: 'false',
      }),
    });

    expect(res.status).toBe(400);
    expect(res.body).not.toHaveProperty('token');
    const victim = await User.findOne({ email: 'victim@example.com' });
    expect(victim.appleId).toBeUndefined();
  });

  it('will not create an account when Apple shares no verified email', async () => {
    const res = await post({
      identityToken: makeToken({ sub: 'apple-noemail', email: undefined }),
    });
    expect(res.status).toBe(400);
    expect(await User.countDocuments({ appleId: 'apple-noemail' })).toBe(0);
  });

  it('refuses a suspended account', async () => {
    await post({ identityToken: makeToken() });
    await User.updateOne({ appleId: 'apple-user-001' }, { status: 'suspended' });

    const res = await post({ identityToken: makeToken() });
    expect(res.status).toBe(403);
    expect(res.body).not.toHaveProperty('token');
  });

  describe('rejects tokens that fail verification (401, no session)', () => {
    const rejected = async (token, extra = {}) => {
      const res = await post({ identityToken: token, ...extra });
      expect(res.status).toBe(401);
      expect(res.body).not.toHaveProperty('token');
      expect(await User.countDocuments({})).toBe(0);
    };

    it('signed with a key Apple does not publish', async () => {
      await rejected(makeToken({}, { key: otherKey }));
    });
    it('issued to a different app (wrong audience)', async () => {
      await rejected(makeToken({ aud: 'com.someone.else' }));
    });
    it('from the wrong issuer', async () => {
      await rejected(makeToken({ iss: 'https://evil.example.com' }));
    });
    it('expired', async () => {
      await rejected(makeToken({}, { expiresIn: '-1m' }));
    });
    it('that is not a token at all', async () => {
      await rejected('not.a.jwt');
    });
    it('with an unsigned (alg none) token', async () => {
      const none = jwt.sign(
        {
          iss: 'https://appleid.apple.com',
          aud: 'com.chopnow.chopnow',
          sub: 'x',
          email: 'a@b.co',
          email_verified: true,
        },
        '',
        { algorithm: 'none' }
      );
      await rejected(none);
    });
    it('whose nonce does not match the one the app started with', async () => {
      await rejected(makeToken({ nonce: sha256Hex('the-real-nonce') }), {
        rawNonce: 'a-different-nonce',
      });
    });
    it('that carries a nonce when the request leaves it out (replay of a stolen token)', async () => {
      await rejected(makeToken({ nonce: sha256Hex('the-real-nonce') }));
    });
  });

  it('accepts a token whose nonce matches the one the app started with', async () => {
    const res = await post({
      identityToken: makeToken({ nonce: sha256Hex('my-nonce') }),
      rawNonce: 'my-nonce',
    });
    expect(res.status).toBe(200);
  });

  it("re-fetches Apple's keys once when it sees a key id it does not know (key rotation)", async () => {
    const rotated = { ...jwk, kid: 'rotated-key' };
    getSpy
      .mockResolvedValueOnce({ data: { keys: [jwk] } }) // stale list
      .mockResolvedValueOnce({ data: { keys: [jwk, rotated] } }); // fresh list

    const res = await post({ identityToken: makeToken({}, { kid: 'rotated-key' }) });

    expect(res.status).toBe(200);
    expect(getSpy).toHaveBeenCalledTimes(2);
  });

  it("caches Apple's keys between sign-ins", async () => {
    await post({ identityToken: makeToken({ sub: 'a1', email: 'a1@example.com' }) });
    await post({ identityToken: makeToken({ sub: 'a2', email: 'a2@example.com' }) });
    expect(getSpy).toHaveBeenCalledTimes(1);
  });

  it("is a 401, not a 500, when Apple's key list cannot be fetched", async () => {
    getSpy.mockRejectedValue(new Error('network down'));
    const res = await post({ identityToken: makeToken() });
    expect(res.status).toBe(401);
  });
});
