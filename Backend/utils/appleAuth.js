/**
 * Sign in with Apple: verify the identity token the iOS app receives from Apple.
 *
 * The token is a JWT signed by Apple (RS256). We check the signature against Apple's published
 * public keys, plus issuer, expiry and audience. The audience must be one of OUR app identifiers,
 * otherwise a token Apple issued to some other app could be replayed here.
 *
 * If the app sent a nonce (it should), Apple copies a SHA-256 of it into the token; we check that
 * too so a stolen token cannot be replayed by someone who never started the sign-in.
 */
const crypto = require('crypto');
const axios = require('axios');
const jwt = require('jsonwebtoken');
const logger = require('./logger');

const APPLE_ISSUER = 'https://appleid.apple.com';
const APPLE_KEYS_URL = 'https://appleid.apple.com/auth/keys';
const KEY_CACHE_MS = 60 * 60 * 1000;

let cachedKeys = null;
let cachedAt = 0;

/** The app identifiers (iOS bundle id, optionally a web Services ID) allowed as the token audience. */
const allowedAudiences = () =>
  (process.env.APPLE_CLIENT_ID || '')
    .split(',')
    .map((s) => s.trim())
    .filter(Boolean);

const isConfigured = () => allowedAudiences().length > 0;

const fetchKeys = async (forceRefresh = false) => {
  if (!forceRefresh && cachedKeys && Date.now() - cachedAt < KEY_CACHE_MS) return cachedKeys;
  const res = await axios.get(APPLE_KEYS_URL, { timeout: 8000 });
  cachedKeys = (res.data && res.data.keys) || [];
  cachedAt = Date.now();
  return cachedKeys;
};

const sha256Hex = (value) => crypto.createHash('sha256').update(value).digest('hex');

/** Reset the key cache (used by tests). */
const clearKeyCache = () => {
  cachedKeys = null;
  cachedAt = 0;
};

/**
 * @param {string} identityToken the JWT from Apple
 * @param {{ rawNonce?: string }} [options]
 * @returns {Promise<object>} the verified token claims (sub, email, email_verified, ...)
 * @throws if anything about the token is wrong
 */
const verifyAppleIdentityToken = async (identityToken, { rawNonce } = {}) => {
  const audiences = allowedAudiences();
  if (!audiences.length) throw new Error('Sign in with Apple is not configured');

  const decoded = jwt.decode(identityToken, { complete: true });
  if (!decoded || !decoded.header || decoded.header.alg !== 'RS256' || !decoded.header.kid) {
    throw new Error('Malformed Apple identity token');
  }

  // A key id we have not seen may just mean Apple rotated its keys: refresh once.
  let keys = await fetchKeys();
  let jwk = keys.find((k) => k.kid === decoded.header.kid);
  if (!jwk) {
    keys = await fetchKeys(true);
    jwk = keys.find((k) => k.kid === decoded.header.kid);
  }
  if (!jwk) throw new Error('Unknown Apple signing key');

  const publicKey = crypto.createPublicKey({ key: jwk, format: 'jwk' });
  const claims = jwt.verify(identityToken, publicKey, {
    algorithms: ['RS256'],
    issuer: APPLE_ISSUER,
    audience: audiences,
  });

  // If the token carries a nonce the request MUST prove it started the sign-in; skipping the
  // check by leaving rawNonce out would defeat the point.
  if (rawNonce || claims.nonce) {
    const expected = sha256Hex(String(rawNonce || ''));
    const sent = String(claims.nonce || '');
    const a = Buffer.from(sent);
    const b = Buffer.from(expected);
    if (a.length !== b.length || !crypto.timingSafeEqual(a, b)) {
      logger.warn('Apple identity token nonce mismatch');
      throw new Error('Apple identity token nonce mismatch');
    }
  }

  return claims;
};

module.exports = { verifyAppleIdentityToken, isConfigured, clearKeyCache };
