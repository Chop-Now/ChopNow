const crypto = require('crypto');
const axios = require('axios');
const logger = require('./logger');

/**
 * pawaPay signs every callback with an RFC-9421 HTTP Message Signature:
 *
 *   Signature-Input: sig-pp=("@method" "@authority" "@path" "content-digest" ...);alg="...";keyid="...";created=...
 *   Signature:       sig-pp=:<base64>:
 *   Content-Digest:  sha-256=:<base64>:   (or sha-512)
 *
 * What this file guarantees (and what the tests cover):
 *  - the signed components must include `content-digest`, and the digest is computed over the
 *    RAW request bytes (never over re-serialised JSON, which can differ by a single space);
 *  - the signature is verified against the key pawaPay published for the `keyid`, with the
 *    right algorithm for that key type (EC P-256 raw r||s, RSA-PSS SHA-512, RSA v1.5 SHA-256,
 *    Ed25519), and a refreshed key list is tried once if verification fails (key rotation);
 *  - a signature older than 5 minutes (or past its `expires`) is rejected, so a captured
 *    callback cannot be replayed later;
 *  - anything that cannot be verified is rejected, unless PAWAPAY_ALLOW_UNSIGNED_WEBHOOKS=true.
 */

let cachedKeys = null; // [{ id, key }]
let lastFetched = 0;
const CACHE_TTL = 24 * 60 * 60 * 1000; // 24 hours
const MAX_SIGNATURE_AGE_SECONDS = 5 * 60;

const apiBase = () =>
  process.env.PAWAPAY_ENVIRONMENT === 'production'
    ? 'https://api.pawapay.io'
    : 'https://api.sandbox.pawapay.io';

/** The API answers with either one key object or a list of them. */
function normaliseKeyList(data) {
  const list = Array.isArray(data) ? data : data && typeof data === 'object' ? [data] : [];
  return list
    .filter((k) => k && typeof k.key === 'string' && k.key.trim())
    .map((k) => ({ id: String(k.id || ''), key: k.key }));
}

/**
 * pawaPay's published public keys (cached for 24 h; `force` skips the cache, used once when a
 * signature fails so a rotated key is picked up straight away).
 */
async function fetchPublicKeys({ force = false } = {}) {
  const now = Date.now();
  if (!force && cachedKeys && cachedKeys.length && now - lastFetched < CACHE_TTL) {
    return cachedKeys;
  }

  const apiKey = process.env.PAWAPAY_API_KEY;
  if (apiKey) {
    try {
      const response = await axios.get(`${apiBase()}/public-key/http`, {
        headers: { Authorization: `Bearer ${apiKey}` },
        timeout: 5000,
      });
      const keys = normaliseKeyList(response.data);
      if (keys.length) {
        cachedKeys = keys;
        lastFetched = now;
        logger.info({ keyIds: keys.map((k) => k.id) }, 'pawaPay public keys fetched and cached.');
        return cachedKeys;
      }
    } catch (error) {
      logger.error({ err: error.message }, 'Failed to fetch pawaPay public keys dynamically.');
    }
  } else {
    logger.warn('PAWAPAY_API_KEY not configured. Cannot fetch public keys dynamically.');
  }

  if (process.env.PAWAPAY_PUBLIC_KEY) {
    logger.info('Using fallback PAWAPAY_PUBLIC_KEY from environment variables.');
    return [{ id: 'env-fallback', key: process.env.PAWAPAY_PUBLIC_KEY }];
  }
  return [];
}

/** Kept for callers that only need "is a key available". */
async function fetchPublicKey() {
  const keys = await fetchPublicKeys();
  return keys.length ? { key: keys[0].key, id: keys[0].id } : null;
}

// M6: whether verification may be skipped requires this EXPLICIT, opt-in
// flag - never inferred from PAWAPAY_ENVIRONMENT alone. That string can be
// left unset or misspelled in a real deployment and still boot the server
// fine (nothing else depends on it being exactly right), which would
// silently fail this check open and accept forged/unsigned payment
// callbacks. Sandbox testing must deliberately set this to 'true'; it
// defaults to not-allowed, so a missing/misconfigured env is the SAFE
// failure mode, not the dangerous one.
const bypassAllowed = () => process.env.PAWAPAY_ALLOW_UNSIGNED_WEBHOOKS === 'true';

/** A KeyObject from either a PEM string or the base64 DER (SPKI) pawaPay publishes. */
function toKeyObject(raw) {
  const text = String(raw).trim();
  if (text.includes('BEGIN')) return crypto.createPublicKey(text);
  return crypto.createPublicKey({
    key: Buffer.from(text.replace(/\s+/g, ''), 'base64'),
    format: 'der',
    type: 'spki',
  });
}

/** Does this signature verify for this key? Tries the encodings valid for the key's type. */
function signatureMatches(keyObject, data, signature) {
  const type = keyObject.asymmetricKeyType;
  try {
    if (type === 'ec') {
      // RFC 9421 ecdsa-p256-sha256 is the fixed-width r||s form; DER is accepted too.
      return (
        crypto.verify('sha256', data, { key: keyObject, dsaEncoding: 'ieee-p1363' }, signature) ||
        crypto.verify('sha256', data, { key: keyObject, dsaEncoding: 'der' }, signature)
      );
    }
    if (type === 'rsa') {
      return (
        crypto.verify(
          'sha512',
          data,
          {
            key: keyObject,
            padding: crypto.constants.RSA_PKCS1_PSS_PADDING,
            saltLength: crypto.constants.RSA_PSS_SALTLEN_AUTO,
          },
          signature
        ) || crypto.verify('sha256', data, keyObject, signature)
      );
    }
    if (type === 'rsa-pss') {
      return crypto.verify(
        'sha512',
        data,
        { key: keyObject, saltLength: crypto.constants.RSA_PSS_SALTLEN_AUTO },
        signature
      );
    }
    if (type === 'ed25519') {
      return crypto.verify(null, data, keyObject, signature);
    }
  } catch {
    return false;
  }
  return false;
}

/** `sig-pp=(...);params, other=(...)` -> [{ label, value }] */
function parseSignatureInput(header) {
  return String(header)
    .split(/,\s*(?=[\w-]+=\()/)
    .map((member) => {
      const match = member.trim().match(/^([\w-]+)=(\(.*)$/s);
      return match ? { label: match[1], value: match[2] } : null;
    })
    .filter(Boolean);
}

/** The base64 signature for one label out of the Signature header. */
function signatureFor(label, signatureHeader) {
  const escaped = label.replace(/[.*+?^${}()|[\]\\-]/g, '\\$&');
  const match = String(signatureHeader).match(new RegExp(`(?:^|[\\s,])${escaped}=:([^:]+):`));
  return match ? match[1] : null;
}

/** The Content-Digest check over the raw bytes. Every supported algorithm present must match. */
function contentDigestMatches(header, bodyBuffer) {
  const algorithms = { 'sha-256': 'sha256', 'sha-512': 'sha512' };
  let checked = 0;
  for (const [name, nodeName] of Object.entries(algorithms)) {
    const match = String(header).match(new RegExp(`${name}=:([^:]+):`, 'i'));
    if (!match) continue;
    checked += 1;
    const computed = crypto.createHash(nodeName).update(bodyBuffer).digest('base64');
    if (computed !== match[1]) return false;
  }
  return checked > 0;
}

/** The exact bytes pawaPay sent: the captured raw body, else the string / re-serialised body. */
function rawBodyOf(req) {
  if (Buffer.isBuffer(req.rawBody)) return req.rawBody;
  if (typeof req.rawBody === 'string') return Buffer.from(req.rawBody, 'utf8');
  if (typeof req.body === 'string') return Buffer.from(req.body, 'utf8');
  return Buffer.from(JSON.stringify(req.body ?? {}), 'utf8');
}

function headerValue(req, name) {
  const raw = req.headers[name.toLowerCase()];
  return raw === undefined ? '' : String(raw).trim();
}

/** The candidates for @authority (the public host, as pawaPay called it). */
function authorityCandidates(req) {
  const forwarded = headerValue(req, 'x-forwarded-host').split(',')[0].trim();
  const host = headerValue(req, 'host') || (typeof req.get === 'function' ? req.get('host') : '');
  return [...new Set([host, forwarded].filter(Boolean).map((h) => h.toLowerCase()))];
}

function buildSignatureBase(req, components, signatureParams, authority) {
  const url = req.originalUrl || req.url || req.path || '';
  const queryIndex = url.indexOf('?');
  const pathname = queryIndex === -1 ? url : url.slice(0, queryIndex);
  const scheme =
    headerValue(req, 'x-forwarded-proto').split(',')[0].trim() || req.protocol || 'https';

  let base = '';
  for (const component of components) {
    let value;
    switch (component) {
      case '@method':
        value = String(req.method || '').toUpperCase();
        break;
      case '@authority':
        value = authority;
        break;
      case '@path':
        value = pathname;
        break;
      case '@query':
        value = queryIndex === -1 ? '?' : url.slice(queryIndex);
        break;
      case '@scheme':
        value = scheme;
        break;
      case '@target-uri':
        value = `${scheme}://${authority}${url}`;
        break;
      default:
        value = headerValue(req, component);
    }
    base += `"${component}": ${value}\n`;
  }
  return `${base}"@signature-params": ${signatureParams}`;
}

/**
 * Verify RFC-9421 HTTP Message Signature for pawaPay callbacks
 * @param {object} req Express request object (`req.rawBody` = the exact body bytes)
 * @returns {Promise<boolean>} True if the signature is valid, or explicitly allowed by PAWAPAY_ALLOW_UNSIGNED_WEBHOOKS
 */
async function verifySignature(req) {
  const signatureHeader = req.headers['signature'];
  const signatureInputHeader = req.headers['signature-input'];

  // 1. If headers are missing, handle based on the explicit bypass flag
  if (!signatureHeader || !signatureInputHeader) {
    if (!bypassAllowed()) {
      logger.error(
        'Rejecting callback: missing signature headers and PAWAPAY_ALLOW_UNSIGNED_WEBHOOKS is not set.'
      );
      return false;
    }
    logger.warn(
      'Signature headers missing. Allowing because PAWAPAY_ALLOW_UNSIGNED_WEBHOOKS=true.'
    );
    return true;
  }

  try {
    // 2. Which signature (label) to check: the first one that has a matching Signature entry.
    const members = parseSignatureInput(signatureInputHeader);
    const chosen = members.find((m) => signatureFor(m.label, signatureHeader));
    if (!chosen) {
      logger.error('Invalid Signature-Input / Signature format.');
      return false;
    }

    const signatureBuffer = Buffer.from(signatureFor(chosen.label, signatureHeader), 'base64');
    const componentsMatch = chosen.value.match(/^\(([^)]*)\)/);
    if (!componentsMatch) {
      logger.error('Invalid Signature-Input components.');
      return false;
    }
    const components = componentsMatch[1]
      .split(/\s+/)
      .filter(Boolean)
      .map((c) => c.replace(/"/g, ''));
    const keyId = (chosen.value.match(/;\s*keyid="([^"]*)"/) || [])[1];
    const created = Number((chosen.value.match(/;\s*created=(\d+)/) || [])[1]);
    const expires = Number((chosen.value.match(/;\s*expires=(\d+)/) || [])[1]);

    // 3. The body must be covered by the signature, and match its digest. A signature over
    // headers alone could be replayed with a different body (e.g. "FAILED" -> "COMPLETED").
    if (!components.includes('content-digest')) {
      logger.error('Rejecting callback: content-digest is not among the signed components.');
      return false;
    }
    const contentDigestHeader = headerValue(req, 'content-digest');
    if (!contentDigestHeader) {
      logger.error('content-digest listed in signed params but header is missing.');
      return false;
    }
    if (!contentDigestMatches(contentDigestHeader, rawBodyOf(req))) {
      logger.error('Content-Digest mismatch. Payload may have been tampered with.');
      return false;
    }

    // 4. Public keys
    let keys = await fetchPublicKeys();
    if (!keys.length) {
      if (!bypassAllowed()) {
        logger.error(
          'Rejecting callback: public key unavailable and PAWAPAY_ALLOW_UNSIGNED_WEBHOOKS is not set.'
        );
        return false;
      }
      logger.warn('Public key unavailable. Allowing because PAWAPAY_ALLOW_UNSIGNED_WEBHOOKS=true.');
      return true;
    }

    // 5. Freshness: a captured callback must not be replayable later.
    const nowSeconds = Math.floor(Date.now() / 1000);
    if (Number.isFinite(created) && Math.abs(nowSeconds - created) > MAX_SIGNATURE_AGE_SECONDS) {
      logger.error({ created }, 'Rejecting callback: signature is too old or from the future.');
      return false;
    }
    if (Number.isFinite(expires) && nowSeconds > expires) {
      logger.error('Rejecting callback: signature has expired.');
      return false;
    }

    // 6. Cryptographic check, for the key that signed it (or each key when the id is unknown).
    const signatureParams = chosen.value;
    const authorities = authorityCandidates(req);
    if (!authorities.length) authorities.push('');
    const bases = authorities.map((authority) =>
      Buffer.from(buildSignatureBase(req, components, signatureParams, authority), 'utf8')
    );

    const check = (keyList) => {
      const matching = keyList.filter((k) => !keyId || k.id === keyId);
      const candidates = matching.length ? matching : keyList;
      for (const candidate of candidates) {
        let keyObject;
        try {
          keyObject = toKeyObject(candidate.key);
        } catch (err) {
          logger.error({ err: err.message, keyId: candidate.id }, 'Unreadable pawaPay public key.');
          continue;
        }
        if (bases.some((base) => signatureMatches(keyObject, base, signatureBuffer))) return true;
      }
      return false;
    };

    let verified = check(keys);
    if (!verified && process.env.PAWAPAY_API_KEY) {
      // Maybe pawaPay rotated its key since we cached it: look once more, then give up.
      keys = await fetchPublicKeys({ force: true });
      verified = check(keys);
    }

    if (!verified) {
      logger.error({ keyId }, 'Cryptographic signature verification failed.');
      return false;
    }

    logger.debug('pawaPay signature verified successfully.');
    return true;
  } catch (error) {
    logger.error({ err: error.message }, 'Error during signature verification.');
    return false;
  }
}

/** Test hook: forget cached keys. */
function resetKeyCache() {
  cachedKeys = null;
  lastFetched = 0;
}

module.exports = {
  verifySignature,
  fetchPublicKey,
  fetchPublicKeys,
  resetKeyCache,
};
