/**
 * Emailed one-time codes (login code, password reset, password change, payout-details change).
 *
 * The 6-digit code is only ever stored as a keyed hash. A read of the database (a backup, a
 * shell, a leaked export) therefore does not hand anyone a code that is still live. The code
 * is short, so the hash is keyed (HMAC with the server secret) rather than a bare digest: a
 * bare SHA-256 of a 6-digit number could be reversed in a millisecond, a keyed one cannot be
 * without the server secret.
 */
const crypto = require('crypto');

const secret = () => `${process.env.CODE_HASH_SECRET || process.env.JWT_SECRET || ''}:otp`;

/** A 6-digit numeric code, always 100000-999999 (no leading zero to mistype). */
const generateCode = () => crypto.randomInt(100000, 1000000).toString();

/** The value that is stored and compared. Non-strings never match anything. */
function hashCode(code) {
  if (typeof code !== 'string') return null;
  return crypto.createHmac('sha256', secret()).update(code.trim()).digest('hex');
}

/** Constant-time check of a typed code against the stored hash. */
function codeMatches(storedHash, typedCode) {
  const typed = hashCode(typedCode);
  if (!storedHash || !typed || storedHash.length !== typed.length) return false;
  return crypto.timingSafeEqual(Buffer.from(storedHash), Buffer.from(typed));
}

module.exports = { generateCode, hashCode, codeMatches };
