/**
 * DB-free tests for the security helpers: login tokens, emailed codes, single-use refresh
 * tokens (the decision rule) and the rate-limit store.
 */
const jwt = require('jsonwebtoken');
const crypto = require('crypto');

describe('tokens', () => {
  const OLD = { ...process.env };
  beforeEach(() => {
    process.env.JWT_SECRET = 'a'.repeat(40);
    delete process.env.JWT_REFRESH_SECRET;
    jest.resetModules();
  });
  afterEach(() => {
    process.env = { ...OLD };
  });

  it('round-trips an access token and an id-carrying refresh token', () => {
    const t = require('../utils/tokens');
    const access = t.verifyAccessToken(t.signAccessToken('u1', 3));
    expect(access).toMatchObject({ id: 'u1', tokenVersion: 3 });
    expect(access.type).toBeUndefined();

    const { token, jti, expiresAt } = t.signRefreshToken('u1', 3);
    const refresh = t.verifyRefreshToken(token);
    expect(refresh).toMatchObject({ id: 'u1', tokenVersion: 3, type: 'refresh', jti });
    expect(expiresAt.getTime()).toBeGreaterThan(Date.now() + 6 * 24 * 3600 * 1000);
  });

  it('gives every refresh token its own id', () => {
    const t = require('../utils/tokens');
    const a = t.verifyRefreshToken(t.signRefreshToken('u1').token).jti;
    const b = t.verifyRefreshToken(t.signRefreshToken('u1').token).jti;
    expect(a).not.toBe(b);
  });

  it('refuses a token signed with the "none" algorithm', () => {
    const t = require('../utils/tokens');
    const unsigned = jwt.sign({ id: 'u1', tokenVersion: 0 }, '', { algorithm: 'none' });
    expect(() => t.verifyAccessToken(unsigned)).toThrow();
  });

  it('refuses a token signed with another HMAC algorithm (algorithm is pinned)', () => {
    const t = require('../utils/tokens');
    const hs512 = jwt.sign({ id: 'u1', tokenVersion: 0 }, process.env.JWT_SECRET, {
      algorithm: 'HS512',
    });
    expect(() => t.verifyAccessToken(hs512)).toThrow();
  });

  it('refuses a token signed with the wrong secret', () => {
    const t = require('../utils/tokens');
    const forged = jwt.sign({ id: 'u1', tokenVersion: 0 }, 'b'.repeat(40));
    expect(() => t.verifyAccessToken(forged)).toThrow();
  });

  it('with JWT_REFRESH_SECRET set, a refresh token is not an access token and vice versa', () => {
    process.env.JWT_REFRESH_SECRET = 'c'.repeat(40);
    jest.resetModules();
    const t = require('../utils/tokens');
    const refresh = t.signRefreshToken('u1').token;
    const access = t.signAccessToken('u1');
    expect(() => t.verifyAccessToken(refresh)).toThrow();
    expect(() => t.verifyRefreshToken(access)).toThrow();
    expect(t.verifyRefreshToken(refresh).type).toBe('refresh');
  });
});

describe('emailed codes', () => {
  const { generateCode, hashCode, codeMatches } = require('../utils/codes');
  beforeAll(() => {
    process.env.JWT_SECRET = process.env.JWT_SECRET || 'a'.repeat(40);
  });

  it('are always six digits, never starting with zero', () => {
    for (let i = 0; i < 500; i += 1) expect(generateCode()).toMatch(/^[1-9]\d{5}$/);
  });

  it('are stored as a keyed hash, not the digits', () => {
    const hash = hashCode('123456');
    expect(hash).toMatch(/^[0-9a-f]{64}$/);
    expect(hash).not.toContain('123456');
    expect(hash).not.toBe(crypto.createHash('sha256').update('123456').digest('hex'));
    expect(hashCode('123456')).toBe(hash); // deterministic, so it can be looked up
  });

  it('match only the right code', () => {
    const stored = hashCode('654321');
    expect(codeMatches(stored, '654321')).toBe(true);
    expect(codeMatches(stored, ' 654321 ')).toBe(true); // stray spaces from a paste
    expect(codeMatches(stored, '654322')).toBe(false);
    expect(codeMatches(stored, '')).toBe(false);
    expect(codeMatches(null, '654321')).toBe(false);
  });

  it('never match a non-string (no object / array tricks)', () => {
    const stored = hashCode('654321');
    expect(hashCode({ $ne: '' })).toBeNull();
    expect(hashCode(['654321'])).toBeNull();
    expect(hashCode(654321)).toBeNull();
    expect(codeMatches(stored, { $ne: '' })).toBe(false);
  });
});

describe('refresh token reuse rule', () => {
  jest.mock('../models/User', () => ({}));
  const { classifyUnclaimed, GRACE_MS } = require('../utils/refreshSessions');
  const now = new Date('2026-12-04T10:00:00Z');

  it('an id we never issued (or already forgot) is unknown, not an alarm', () => {
    expect(classifyUnclaimed(undefined, now)).toBe('unknown');
  });

  it('a token used a moment ago is a double-use, allowed', () => {
    const replacedAt = new Date(now.getTime() - 5000);
    expect(classifyUnclaimed({ replacedAt }, now)).toBe('grace');
  });

  it('a token used just inside the grace window is still allowed', () => {
    const replacedAt = new Date(now.getTime() - GRACE_MS);
    expect(classifyUnclaimed({ replacedAt }, now)).toBe('grace');
  });

  it('a token used earlier than the grace window and presented again is reuse', () => {
    const replacedAt = new Date(now.getTime() - GRACE_MS - 1);
    expect(classifyUnclaimed({ replacedAt }, now)).toBe('reuse');
  });

  it('a record that was never replaced but could not be claimed is treated as reuse (safe side)', () => {
    expect(classifyUnclaimed({}, now)).toBe('reuse');
  });
});

describe('rate limit store (no Redis: counts in memory)', () => {
  jest.mock('../config/redis', () => ({ isAvailable: () => false, getClient: () => null }));
  const { HybridRateLimitStore } = require('../utils/rateLimitStore');

  it('counts hits per key within a window and resets a key', async () => {
    const store = new HybridRateLimitStore('t1');
    store.init({ windowMs: 60000 });
    expect((await store.increment('a')).totalHits).toBe(1);
    expect((await store.increment('a')).totalHits).toBe(2);
    expect((await store.increment('b')).totalHits).toBe(1);
    await store.decrement('a');
    expect((await store.increment('a')).totalHits).toBe(2);
    await store.resetKey('a');
    expect((await store.increment('a')).totalHits).toBe(1);
  });

  it('starts a new window once the old one ends', async () => {
    const store = new HybridRateLimitStore('t2');
    store.init({ windowMs: 20 });
    await store.increment('k');
    await store.increment('k');
    await new Promise((r) => setTimeout(r, 40));
    expect((await store.increment('k')).totalHits).toBe(1);
  });

  it('keeps counting in memory if Redis throws', async () => {
    jest.resetModules();
    jest.doMock('../config/redis', () => ({
      isAvailable: () => true,
      getClient: () => ({
        multi: () => {
          throw new Error('redis down');
        },
      }),
    }));
    const { HybridRateLimitStore: Store } = require('../utils/rateLimitStore');
    const store = new Store('t3');
    store.init({ windowMs: 60000 });
    expect((await store.increment('x')).totalHits).toBe(1);
    expect((await store.increment('x')).totalHits).toBe(2);
  });

  it('uses Redis counts when connected, and starts the window on the first hit', async () => {
    jest.resetModules();
    const calls = [];
    const fake = {
      multi: () => ({
        incr: (k) => {
          calls.push(['incr', k]);
          return {
            pttl: (kk) => {
              calls.push(['pttl', kk]);
              return {
                exec: async () => [
                  [null, 1],
                  [null, -1],
                ],
              };
            },
          };
        },
      }),
      pexpire: async (k, ms) => calls.push(['pexpire', k, ms]),
    };
    jest.doMock('../config/redis', () => ({ isAvailable: () => true, getClient: () => fake }));
    const { HybridRateLimitStore: Store } = require('../utils/rateLimitStore');
    const store = new Store('t4');
    store.init({ windowMs: 5000 });
    const result = await store.increment('ip|1.2.3.4');
    expect(result.totalHits).toBe(1);
    expect(calls).toContainEqual(['incr', 'rl:t4:ip|1.2.3.4']);
    expect(calls).toContainEqual(['pexpire', 'rl:t4:ip|1.2.3.4', 5000]);
  });
});
