const mongoose = require('mongoose');
const Schema = mongoose.Schema;

/**
 * "Notify me when available": one person waiting for one listing to come back
 * (restocked after selling out, or reactivated). It is one-shot: once the person
 * has been told, the alert is removed.
 */
const stockAlertSchema = new Schema(
  {
    user: { type: Schema.Types.ObjectId, ref: 'User', required: true },
    listing: { type: Schema.Types.ObjectId, ref: 'Listing', required: true },
  },
  { timestamps: true }
);

// A person can wait for a listing only once.
stockAlertSchema.index({ user: 1, listing: 1 }, { unique: true });
stockAlertSchema.index({ listing: 1 });
// An alert nobody was ever fired for does not live forever (a listing's window ends).
stockAlertSchema.index({ createdAt: 1 }, { expireAfterSeconds: 60 * 60 * 24 * 30 });

module.exports = mongoose.model('StockAlert', stockAlertSchema);
