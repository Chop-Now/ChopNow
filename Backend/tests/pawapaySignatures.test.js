/**
 * M6 - pawaPay webhook signature verification must fail CLOSED by default,
 * regardless of PAWAPAY_ENVIRONMENT (which can be left unset/misspelled in a
 * real deployment without the server refusing to start). The two bypass
 * points in verifySignature() now require an explicit, deliberately-named
 * opt-in (PAWAPAY_ALLOW_UNSIGNED_WEBHOOKS=true), never inferred from
 * PAWAPAY_ENVIRONMENT.
 */
const crypto = require('crypto');
const { verifySignature, resetKeyCache } = require('../utils/pawapaySignatures');

// fakeReq() has the body {}, which is sent as the two bytes "{}"
const EMPTY_BODY_DIGEST = `sha-256=:${crypto.createHash('sha256').update('{}').digest('base64')}:`;

const fakeReq = (headers = {}) => ({
  headers,
  path: '/api/v1/payments/webhook',
  method: 'POST',
  originalUrl: '/api/v1/payments/webhook',
  get: () => 'localhost',
  body: {},
});

describe('verifySignature - fail-closed by default (M6)', () => {
  let savedFlag;
  let savedEnv;
  let savedApiKey;
  let savedPublicKey;

  beforeEach(() => {
    savedFlag = process.env.PAWAPAY_ALLOW_UNSIGNED_WEBHOOKS;
    savedEnv = process.env.PAWAPAY_ENVIRONMENT;
    savedApiKey = process.env.PAWAPAY_API_KEY;
    savedPublicKey = process.env.PAWAPAY_PUBLIC_KEY;
    delete process.env.PAWAPAY_API_KEY;
    delete process.env.PAWAPAY_PUBLIC_KEY;
  });

  afterEach(() => {
    if (savedFlag === undefined) delete process.env.PAWAPAY_ALLOW_UNSIGNED_WEBHOOKS;
    else process.env.PAWAPAY_ALLOW_UNSIGNED_WEBHOOKS = savedFlag;
    if (savedEnv === undefined) delete process.env.PAWAPAY_ENVIRONMENT;
    else process.env.PAWAPAY_ENVIRONMENT = savedEnv;
    if (savedApiKey === undefined) delete process.env.PAWAPAY_API_KEY;
    else process.env.PAWAPAY_API_KEY = savedApiKey;
    if (savedPublicKey === undefined) delete process.env.PAWAPAY_PUBLIC_KEY;
    else process.env.PAWAPAY_PUBLIC_KEY = savedPublicKey;
  });

  it('should reject an unsigned request when the bypass flag is unset, even with PAWAPAY_ENVIRONMENT unset (the dangerous old default)', async () => {
    delete process.env.PAWAPAY_ALLOW_UNSIGNED_WEBHOOKS;
    delete process.env.PAWAPAY_ENVIRONMENT;
    const result = await verifySignature(fakeReq());
    expect(result).toBe(false);
  });

  it('should reject an unsigned request when the bypass flag is unset, even with PAWAPAY_ENVIRONMENT explicitly set to sandbox', async () => {
    delete process.env.PAWAPAY_ALLOW_UNSIGNED_WEBHOOKS;
    process.env.PAWAPAY_ENVIRONMENT = 'sandbox';
    const result = await verifySignature(fakeReq());
    expect(result).toBe(false);
  });

  it('should reject an unsigned request when the flag is any value other than the literal string "true"', async () => {
    process.env.PAWAPAY_ALLOW_UNSIGNED_WEBHOOKS = 'yes';
    const result = await verifySignature(fakeReq());
    expect(result).toBe(false);
  });

  it('should allow an unsigned request only when the flag is explicitly "true"', async () => {
    process.env.PAWAPAY_ALLOW_UNSIGNED_WEBHOOKS = 'true';
    const result = await verifySignature(fakeReq());
    expect(result).toBe(true);
  });

  it('should reject when signature headers are present but no public key is resolvable, and the bypass flag is unset', async () => {
    delete process.env.PAWAPAY_ALLOW_UNSIGNED_WEBHOOKS;
    const result = await verifySignature(
      fakeReq({
        signature: 'sig1=:AAAA:',
        'content-digest': EMPTY_BODY_DIGEST,
        'signature-input': 'sig1=("@method" "content-digest");created=1700000000;keyid="key-1"',
      })
    );
    expect(result).toBe(false);
  });

  it('should allow when signature headers are present but no public key is resolvable, with the bypass flag explicitly set', async () => {
    process.env.PAWAPAY_ALLOW_UNSIGNED_WEBHOOKS = 'true';
    const result = await verifySignature(
      fakeReq({
        signature: 'sig1=:AAAA:',
        'content-digest': EMPTY_BODY_DIGEST,
        'signature-input': 'sig1=("@method" "content-digest");created=1700000000;keyid="key-1"',
      })
    );
    expect(result).toBe(true);
  });
});

describe('verifySignature - real RFC-9421 signatures', () => {
  const HOST = 'chopnow-backend.onrender.com';
  const PATH = '/api/v1/payments/webhook';
  const BODY = '{"depositId":"abc","status":"COMPLETED"}';
  const saved = {};

  const keyPair = (type) =>
    type === 'ec'
      ? crypto.generateKeyPairSync('ec', { namedCurve: 'P-256' })
      : crypto.generateKeyPairSync('rsa', { modulusLength: 2048 });

  const spkiBase64 = (publicKey) =>
    publicKey.export({ type: 'spki', format: 'der' }).toString('base64');

  // Builds a request the way pawaPay would sign it.
  const signedRequest = ({
    privateKey,
    kind,
    body = BODY,
    digest = 'sha-256',
    created = Math.floor(Date.now() / 1000),
    components = ['@method', '@authority', '@path', 'content-digest', 'content-type'],
    label = 'sig-pp',
    keyId = 'HTTP_EC_P256_KEY:1',
  }) => {
    const headers = {
      host: HOST,
      'content-type': 'application/json',
      'content-digest': `${digest}=:${crypto
        .createHash(digest === 'sha-512' ? 'sha512' : 'sha256')
        .update(body)
        .digest('base64')}:`,
    };
    const params = `(${components.map((c) => `"${c}"`).join(' ')});alg="x";keyid="${keyId}";created=${created}`;
    const lines = components.map((c) => {
      const value =
        c === '@method' ? 'POST' : c === '@authority' ? HOST : c === '@path' ? PATH : headers[c];
      return `"${c}": ${value}`;
    });
    const base = Buffer.from(`${lines.join('\n')}\n"@signature-params": ${params}`);
    const signature =
      kind === 'ec'
        ? crypto.sign('sha256', base, { key: privateKey, dsaEncoding: 'ieee-p1363' })
        : crypto.sign('sha512', base, {
            key: privateKey,
            padding: crypto.constants.RSA_PKCS1_PSS_PADDING,
            saltLength: 64,
          });
    headers.signature = `${label}=:${signature.toString('base64')}:`;
    headers['signature-input'] = `${label}=${params}`;
    return {
      headers,
      method: 'POST',
      originalUrl: PATH,
      path: '/webhook',
      get: () => HOST,
      rawBody: Buffer.from(body),
      body: JSON.parse(body),
    };
  };

  beforeEach(() => {
    for (const k of ['PAWAPAY_ALLOW_UNSIGNED_WEBHOOKS', 'PAWAPAY_API_KEY', 'PAWAPAY_PUBLIC_KEY']) {
      saved[k] = process.env[k];
      delete process.env[k];
    }
    resetKeyCache();
  });

  afterEach(() => {
    for (const [k, v] of Object.entries(saved)) {
      if (v === undefined) delete process.env[k];
      else process.env[k] = v;
    }
    resetKeyCache();
  });

  it('accepts a genuine EC P-256 signature (raw r||s, base64 DER key, labelled sig-pp, sha-256)', async () => {
    const { publicKey, privateKey } = keyPair('ec');
    process.env.PAWAPAY_PUBLIC_KEY = spkiBase64(publicKey);
    expect(await verifySignature(signedRequest({ privateKey, kind: 'ec' }))).toBe(true);
  });

  it('accepts a genuine RSA-PSS SHA-512 signature with a sha-512 content digest', async () => {
    const { publicKey, privateKey } = keyPair('rsa');
    process.env.PAWAPAY_PUBLIC_KEY = spkiBase64(publicKey);
    expect(
      await verifySignature(signedRequest({ privateKey, kind: 'rsa', digest: 'sha-512' }))
    ).toBe(true);
  });

  it('accepts a PEM public key too', async () => {
    const { publicKey, privateKey } = keyPair('ec');
    process.env.PAWAPAY_PUBLIC_KEY = publicKey.export({ type: 'spki', format: 'pem' });
    expect(await verifySignature(signedRequest({ privateKey, kind: 'ec' }))).toBe(true);
  });

  it('verifies against the exact bytes: JSON that differs by a space is rejected', async () => {
    const { publicKey, privateKey } = keyPair('ec');
    process.env.PAWAPAY_PUBLIC_KEY = spkiBase64(publicKey);
    const req = signedRequest({ privateKey, kind: 'ec' });
    req.rawBody = Buffer.from(BODY.replace(':"abc"', ': "abc"'));
    expect(await verifySignature(req)).toBe(false);
  });

  it('accepts bytes that are not what JSON.stringify would give (the old false rejection)', async () => {
    const { publicKey, privateKey } = keyPair('ec');
    process.env.PAWAPAY_PUBLIC_KEY = spkiBase64(publicKey);
    const spaced = '{ "depositId": "abc",  "status": "COMPLETED" }';
    expect(await verifySignature(signedRequest({ privateKey, kind: 'ec', body: spaced }))).toBe(
      true
    );
  });

  it('rejects a tampered body even though the headers are genuine', async () => {
    const { publicKey, privateKey } = keyPair('ec');
    process.env.PAWAPAY_PUBLIC_KEY = spkiBase64(publicKey);
    const req = signedRequest({ privateKey, kind: 'ec' });
    req.rawBody = Buffer.from(BODY.replace('COMPLETED', 'FAILED'));
    expect(await verifySignature(req)).toBe(false);
  });

  it('rejects a signature made with a different key', async () => {
    const real = keyPair('ec');
    const attacker = keyPair('ec');
    process.env.PAWAPAY_PUBLIC_KEY = spkiBase64(real.publicKey);
    expect(
      await verifySignature(signedRequest({ privateKey: attacker.privateKey, kind: 'ec' }))
    ).toBe(false);
  });

  it('rejects when the signed path differs (signature replayed on another URL)', async () => {
    const { publicKey, privateKey } = keyPair('ec');
    process.env.PAWAPAY_PUBLIC_KEY = spkiBase64(publicKey);
    const req = signedRequest({ privateKey, kind: 'ec' });
    req.originalUrl = '/api/v1/payments/other';
    expect(await verifySignature(req)).toBe(false);
  });

  it('rejects a callback older than 5 minutes (replay)', async () => {
    const { publicKey, privateKey } = keyPair('ec');
    process.env.PAWAPAY_PUBLIC_KEY = spkiBase64(publicKey);
    const created = Math.floor(Date.now() / 1000) - 6 * 60;
    expect(await verifySignature(signedRequest({ privateKey, kind: 'ec', created }))).toBe(false);
  });

  it('rejects a signature that does not cover the body (no content-digest component)', async () => {
    const { publicKey, privateKey } = keyPair('ec');
    process.env.PAWAPAY_PUBLIC_KEY = spkiBase64(publicKey);
    const req = signedRequest({
      privateKey,
      kind: 'ec',
      components: ['@method', '@authority', '@path', 'content-type'],
    });
    expect(await verifySignature(req)).toBe(false);
  });

  it('rejects an unreadable key instead of crashing', async () => {
    const { privateKey } = keyPair('ec');
    process.env.PAWAPAY_PUBLIC_KEY = 'not-a-key';
    expect(await verifySignature(signedRequest({ privateKey, kind: 'ec' }))).toBe(false);
  });
});
