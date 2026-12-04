/**
 * Cash ("pay in person") is switched OFF platform-wide.
 *
 * Customers pay with MTN Mobile Money or Airtel Money only. The cash code and
 * the admin setting stay in place; cash is offered only when BOTH the
 * ALLOW_CASH_PAYMENTS=true environment variable is set on the server AND the
 * admin "Allow cash payments" setting is on. Without the variable the stored
 * setting is ignored, so a leftover `true` in the database cannot re-open it.
 */
const cashPaymentsAvailable = (settings) =>
  process.env.ALLOW_CASH_PAYMENTS === 'true' && !!settings?.cashPaymentsEnabled;

module.exports = { cashPaymentsAvailable };
