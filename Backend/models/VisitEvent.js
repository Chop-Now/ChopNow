const mongoose = require('mongoose');

/**
 * One website analytics event: a page view, an add-to-cart or reaching checkout.
 *
 * Anonymous on purpose: a random visitor id and session id made by the browser,
 * never an account, an IP address or a full referrer URL (only its host). Country
 * comes from the proxy's country header; device, browser and OS from the user agent.
 *
 * Events are deleted automatically after RETENTION_DAYS so the collection stays
 * small on the shared Atlas database.
 */
const RETENTION_DAYS = 400;

const visitEventSchema = new mongoose.Schema(
  {
    type: { type: String, enum: ['pageview', 'add_to_cart', 'checkout'], required: true },
    visitorId: { type: String, required: true, maxlength: 64 },
    sessionId: { type: String, required: true, maxlength: 64 },
    path: { type: String, required: true, maxlength: 300 },
    referrer: { type: String, default: null, maxlength: 255 },
    country: { type: String, default: null, maxlength: 2 },
    device: { type: String, default: null, maxlength: 10 },
    browser: { type: String, default: null, maxlength: 60 },
    os: { type: String, default: null, maxlength: 60 },
    deviceName: { type: String, default: null, maxlength: 80 },
    createdAt: { type: Date, default: Date.now },
  },
  { versionKey: false }
);

visitEventSchema.index({ createdAt: 1 }, { expireAfterSeconds: RETENTION_DAYS * 24 * 60 * 60 });
visitEventSchema.index({ type: 1, createdAt: -1 });
visitEventSchema.index({ sessionId: 1, createdAt: 1 });
visitEventSchema.index({ visitorId: 1, createdAt: 1 });

module.exports = mongoose.model('VisitEvent', visitEventSchema);
module.exports.RETENTION_DAYS = RETENTION_DAYS;
