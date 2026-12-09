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

/**
 * The value that is stored and compared. Non-strings never match anything.
 * A `purpose` ties the code to one use ('password', 'sensitive'), so a code emailed for one
 * thing (say, signing in) can never be typed in to authorise another (changing the password
 * or the payout details), even though they share a storage slot.
 */
function hashCode(code, purpose = '') {
  if (typeof code !== 'string') return null;
  const input = purpose ? `${purpose}:${code.trim()}` : code.trim();
  return crypto.createHmac('sha256', secret()).update(input).digest('hex');
}

/** Constant-time check of a typed code against the stored hash. */
function codeMatches(storedHash, typedCode, purpose = '') {
  const typed = hashCode(typedCode, purpose);
  if (!storedHash || !typed || storedHash.length !== typed.length) return false;
  return crypto.timingSafeEqual(Buffer.from(storedHash), Buffer.from(typed));
}

module.exports = { generateCode, hashCode, codeMatches };
