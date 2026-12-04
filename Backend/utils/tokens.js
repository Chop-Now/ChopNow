/**
 * Signing and verifying the login tokens, in one place.
 *
 *  - Only HS256 is accepted when verifying (the algorithm is pinned, so a token that names
 *    any other algorithm - "none" included - is refused).
 *  - Refresh tokens may use their own secret: set JWT_REFRESH_SECRET to make a stolen access
 *    token (or a leaked access-token secret) useless for minting refresh tokens. Until it is
 *    set they fall back to JWT_SECRET, so turning this on is a pure config change - note that
 *    setting it signs everyone out once (their old refresh tokens no longer verify).
 *  - Every refresh token carries a `jti` (its own id) so it can be single-use: see
 *    utils/refreshSessions.js.
 */
const jwt = require('jsonwebtoken');
const crypto = require('crypto');

const ALGORITHMS = ['HS256'];
const ACCESS_TTL = '1h';
const REFRESH_TTL = '7d';
const REFRESH_TTL_MS = 7 * 24 * 60 * 60 * 1000;

const accessSecret = () => process.env.JWT_SECRET;
const refreshSecret = () => process.env.JWT_REFRESH_SECRET || process.env.JWT_SECRET;

function signAccessToken(id, tokenVersion = 0) {
  return jwt.sign({ id, tokenVersion }, accessSecret(), {
    algorithm: 'HS256',
    expiresIn: ACCESS_TTL,
  });
}

/** @returns {{ token: string, jti: string, expiresAt: Date }} */
function signRefreshToken(id, tokenVersion = 0, jti = crypto.randomUUID()) {
  const token = jwt.sign({ id, tokenVersion, type: 'refresh', jti }, refreshSecret(), {
    algorithm: 'HS256',
    expiresIn: REFRESH_TTL,
  });
  return { token, jti, expiresAt: new Date(Date.now() + REFRESH_TTL_MS) };
}

const verifyAccessToken = (token) => jwt.verify(token, accessSecret(), { algorithms: ALGORITHMS });

const verifyRefreshToken = (token) =>
  jwt.verify(token, refreshSecret(), { algorithms: ALGORITHMS });

module.exports = {
  signAccessToken,
  signRefreshToken,
  verifyAccessToken,
  verifyRefreshToken,
  REFRESH_TTL_MS,
};
