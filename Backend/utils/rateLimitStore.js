/**
 * A rate-limit store for express-rate-limit that lives in Redis when Redis is connected, so the
 * counts survive a restart or deploy and are shared by every server instance. When Redis is not
 * configured (or is down) it counts in memory instead, exactly as before - a limiter must never
 * start refusing everyone because a cache went away.
 *
 * It follows express-rate-limit's store interface: init, increment, decrement, resetKey.
 */
const redis = require('../config/redis');
const logger = require('./logger');

class HybridRateLimitStore {
  /** @param {string} prefix keeps each limiter's counters apart in Redis */
  constructor(prefix) {
    this.prefix = `rl:${prefix}:`;
    this.windowMs = 60 * 1000;
    this.memory = new Map(); // key -> { hits, resetTime }
    // counts may live in Redis, shared across servers, so this is not a purely local store
    this.localKeys = false;
  }

  init(options) {
    this.windowMs = options.windowMs;
    // Drop expired in-memory counters now and then so the map cannot grow without bound.
    const sweep = setInterval(() => {
      const now = Date.now();
      for (const [key, entry] of this.memory) if (entry.resetTime <= now) this.memory.delete(key);
    }, this.windowMs);
    sweep.unref?.();
  }

  client() {
    try {
      return redis.isAvailable() ? redis.getClient() : null;
    } catch {
      return null;
    }
  }

  async increment(key) {
    const client = this.client();
    if (client) {
      try {
        const redisKey = this.prefix + key;
        const [[, hits], [, ttl]] = await client.multi().incr(redisKey).pttl(redisKey).exec();
        let remaining = ttl;
        if (remaining < 0) {
          // first hit in this window (or a key that lost its expiry): start the window
          await client.pexpire(redisKey, this.windowMs);
          remaining = this.windowMs;
        }
        return { totalHits: Number(hits), resetTime: new Date(Date.now() + remaining) };
      } catch (err) {
        logger.warn({ err: err.message }, 'Rate limit store: Redis failed, counting in memory');
      }
    }
    return this.incrementMemory(key);
  }

  incrementMemory(key) {
    const now = Date.now();
    let entry = this.memory.get(key);
    if (!entry || entry.resetTime <= now) {
      entry = { hits: 0, resetTime: now + this.windowMs };
      this.memory.set(key, entry);
    }
    entry.hits += 1;
    return { totalHits: entry.hits, resetTime: new Date(entry.resetTime) };
  }

  async decrement(key) {
    const client = this.client();
    if (client) {
      try {
        await client.decr(this.prefix + key);
        return;
      } catch {
        // fall through to memory
      }
    }
    const entry = this.memory.get(key);
    if (entry && entry.hits > 0) entry.hits -= 1;
  }

  async resetKey(key) {
    const client = this.client();
    if (client) {
      try {
        await client.del(this.prefix + key);
      } catch {
        // fall through to memory
      }
    }
    this.memory.delete(key);
  }
}

module.exports = { HybridRateLimitStore };
