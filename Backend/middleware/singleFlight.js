/**
 * One at a time, per person, for the requests that spend or move money.
 *
 * A double tap (or an impatient retry) on "Place order", "Pay" or "Request payout" sends the same
 * request twice within milliseconds. The second one is turned away with a 409 while the first is
 * still running, so nothing is created twice; once the first finishes the person can act again.
 *
 * The lock lives in Redis when it is connected (so it holds across server instances) and in
 * memory otherwise. It always expires on its own (LOCK_SECONDS), so a crash cannot leave anyone
 * locked out.
 */
const redis = require('../config/redis');

// Longer than the slowest request it guards (a checkout may wait 150 s for the courier's price).
const LOCK_SECONDS = 180;
const memoryLocks = new Map(); // key -> expiry time (ms)

async function acquire(key) {
  try {
    if (redis.isAvailable()) {
      const ok = await redis.getClient().set(key, '1', 'EX', LOCK_SECONDS, 'NX');
      return ok === 'OK';
    }
  } catch {
    // Redis hiccup: fall back to the in-memory lock rather than blocking the request
  }
  const now = Date.now();
  const expiry = memoryLocks.get(key);
  if (expiry && expiry > now) return false;
  memoryLocks.set(key, now + LOCK_SECONDS * 1000);
  return true;
}

async function release(key) {
  memoryLocks.delete(key);
  try {
    if (redis.isAvailable()) await redis.getClient().del(key);
  } catch {
    // the lock expires by itself
  }
}

/** @param {string} name what is being protected, e.g. 'checkout' */
const singleFlight = (name) => async (req, res, next) => {
  const who = req.user?._id ? String(req.user._id) : req.ip;
  const key = `sf:${name}:${who}`;

  if (!(await acquire(key))) {
    return res.status(409).json({
      message: 'Your previous request is still being processed. Please wait a moment.',
      code: 'REQUEST_IN_PROGRESS',
    });
  }

  let released = false;
  const done = () => {
    if (released) return;
    released = true;
    release(key);
  };
  res.on('finish', done);
  res.on('close', done);
  next();
};

module.exports = { singleFlight };
