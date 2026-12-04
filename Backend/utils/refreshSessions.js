/**
 * Single-use refresh tokens.
 *
 * Every refresh token has an id (`jti`) that is recorded on the user when it is issued. Using
 * a refresh token marks its record as replaced and issues a new one. If a token that was
 * ALREADY replaced is presented again, either the owner or a thief is holding a copy, and we
 * cannot tell which - so every session of that account is revoked (the owner signs in again,
 * the thief is out). A short grace window covers the honest double-use: two tabs, or two
 * requests in the app, refreshing at the same moment with the same token.
 *
 * Tokens issued before this existed have no `jti`; they are accepted once and replaced by a
 * tracked one, so nobody is signed out by the upgrade.
 */
const User = require('../models/User');

const MAX_SESSIONS = 10; // devices signed in at once; the oldest record is dropped past this
const GRACE_MS = 30 * 1000;

/**
 * What to do with a presented token whose record could not be claimed.
 * @param {{ replacedAt?: Date } | undefined} entry the user's record for that jti, if any
 * @returns {'unknown' | 'grace' | 'reuse'}
 */
function classifyUnclaimed(entry, now = new Date()) {
  if (!entry) return 'unknown'; // never issued, revoked, expired away or pushed out by newer ones
  if (entry.replacedAt && now.getTime() - new Date(entry.replacedAt).getTime() <= GRACE_MS) {
    return 'grace';
  }
  return 'reuse';
}

/** Remember a newly issued refresh token. */
async function recordSession(userId, jti, expiresAt) {
  await User.updateOne(
    { _id: userId },
    { $push: { refreshSessions: { $each: [{ jti, exp: expiresAt }], $slice: -MAX_SESSIONS } } }
  );
}

/**
 * Use up a refresh token (once).
 * @returns {Promise<'ok' | 'grace' | 'reuse' | 'unknown'>}
 */
async function claimSession(userId, jti, now = new Date()) {
  const claimed = await User.updateOne(
    { _id: userId, refreshSessions: { $elemMatch: { jti, replacedAt: null } } },
    { $set: { 'refreshSessions.$.replacedAt': now } }
  );
  if (claimed.modifiedCount === 1) return 'ok';

  const user = await User.findById(userId).select('+refreshSessions').lean();
  const entry = (user?.refreshSessions || []).find((s) => s.jti === jti);
  return classifyUnclaimed(entry, now);
}

/** Revoke everything for one account: every token issued so far stops working. */
async function revokeAllSessions(userId) {
  await User.updateOne(
    { _id: userId },
    { $inc: { tokenVersion: 1 }, $set: { refreshSessions: [] } }
  );
}

/** Forget one device's token (log out here only). */
async function dropSession(userId, jti) {
  if (!jti) return;
  await User.updateOne({ _id: userId }, { $pull: { refreshSessions: { jti } } });
}

module.exports = {
  MAX_SESSIONS,
  GRACE_MS,
  classifyUnclaimed,
  recordSession,
  claimSession,
  revokeAllSessions,
  dropSession,
};
