/**
 * For the requests that wait on the outside courier while someone holds the line.
 *
 * The server closes a connection that has been quiet for 30 s (server.timeout), but the courier may
 * take up to 120 s to book a rider and two tries of 40 s to price a delivery. Without this, the shop
 * saw an error while its rider was being booked anyway. Node goes back to its normal limit by itself
 * once the answer has been sent.
 */
const COURIER_WAIT_MS = 150_000;

const waitForCourier = (req, res, next) => {
  req.setTimeout(COURIER_WAIT_MS);
  next();
};

module.exports = { waitForCourier, COURIER_WAIT_MS };
