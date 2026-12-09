const mongoose = require('mongoose');
const Schema = mongoose.Schema;

/**
 * C8 fix: there is no real pawaPay refund/reversal API integration in this
 * codebase (mobile money refunds aren't something we can safely fire off
 * automatically without one). Resolving a dispute as a refund creates one of
 * these instead of silently claiming success with nothing behind it - it is
 * the ops team's queue of refunds that still need to be executed manually
 * (bank/mobile transfer, or a real pawaPay refund call once that integration
 * exists) and tracked to completion.
 */
const refundRequestSchema = new Schema(
  {
    order: {
      type: Schema.Types.ObjectId,
      ref: 'Order',
      required: true,
    },
    // Set when the refund came from a resolved dispute; absent when it came
    // from cancelling an already-paid order.
    dispute: {
      type: Schema.Types.ObjectId,
      ref: 'Dispute',
    },
    payment: {
      // Absent for cash orders - there's no gateway payment to reverse, the
      // refund is purely a manual hand-back to the customer.
      type: Schema.Types.ObjectId,
      ref: 'Payment',
    },
    business: {
      type: Schema.Types.ObjectId,
      ref: 'Business',
      required: true,
    },
    customer: {
      type: Schema.Types.ObjectId,
      ref: 'User',
      required: true,
    },
    amount: {
      type: Number,
      required: true,
      min: [0.01, 'Refund amount must be greater than 0'],
    },
    currency: {
      type: String,
      default: 'RWF',
    },
    reason: {
      type: String,
      trim: true,
    },
    // Who bears the cost: 'vendor' (their share comes out of their payout
    // balance) or 'platform' (goodwill - ChopNow absorbs it).
    fundedBy: {
      type: String,
      enum: ['vendor', 'platform'],
      default: 'platform',
    },
    vendorDeduction: {
      type: Number,
      default: 0,
      min: 0,
    },
    status: {
      type: String,
      enum: ['pending_manual', 'completed', 'failed'],
      default: 'pending_manual',
    },
    requestedBy: {
      type: Schema.Types.ObjectId,
      ref: 'User',
      required: true,
    },
    completedBy: {
      type: Schema.Types.ObjectId,
      ref: 'User',
    },
    completedAt: Date,
    notes: {
      type: String,
      trim: true,
    },
  },
  {
    timestamps: true,
  }
);

refundRequestSchema.index({ status: 1, createdAt: -1 }); // Ops queue
refundRequestSchema.index({ order: 1 });
refundRequestSchema.index({ dispute: 1 });

// Refunds are paid back by hand, so the team is emailed the moment one is queued. Done from the
// model so every way a refund can be queued (a resolved report, a cancelled paid order, money
// arriving for an order that can no longer take it) tells them, and never blocks the caller.
refundRequestSchema.pre('save', function markNew() {
  this.$locals.wasNew = this.isNew;
});
refundRequestSchema.post('save', function tellOps(doc) {
  if (!doc.$locals?.wasNew || process.env.NODE_ENV === 'test') return;
  // Wait a moment: the save may be inside a transaction that is still open, and an email must
  // never go out for a refund that then rolled back.
  setTimeout(async () => {
    try {
      const RefundRequest = mongoose.model('RefundRequest');
      const saved = await RefundRequest.findOne({ _id: doc._id, status: 'pending_manual' })
        .populate('order', 'orderNumber')
        .populate('payment', 'payerPhoneNumber')
        .lean();
      if (!saved) return;
      const { sendOpsRefundQueuedEmail } = require('../utils/emailService');
      await sendOpsRefundQueuedEmail(process.env.CONTACT_INBOX || 'chopnow.app@gmail.com', {
        orderNumber: saved.order?.orderNumber || String(saved.order),
        amount: saved.amount,
        currency: saved.currency,
        payerPhone: saved.payment?.payerPhoneNumber,
        reason: saved.reason,
      });
    } catch (err) {
      require('../utils/logger').error({ err }, 'Could not email the team about a queued refund');
    }
  }, 3000).unref();
});

module.exports = mongoose.model('RefundRequest', refundRequestSchema);
