const mongoose = require('mongoose');
const crypto = require('crypto');
const Schema = mongoose.Schema;

const disputeSchema = new Schema(
  {
    order: {
      type: Schema.Types.ObjectId,
      ref: 'Order',
      required: true,
    },
    customer: {
      type: Schema.Types.ObjectId,
      ref: 'User',
      required: true,
    },
    business: {
      type: Schema.Types.ObjectId,
      ref: 'Business',
      required: true,
    },
    // The reference a customer quotes to support, e.g. TKT-3F9A12C4
    ticketNumber: {
      type: String,
      trim: true,
      unique: true,
      sparse: true,
    },
    type: {
      type: String,
      enum: [
        'refund',
        'missing_item',
        'vendor_unresponsive',
        'delivery_issue',
        'poor_quality',
        'other',
      ],
      required: true,
      default: 'other',
    },
    priority: {
      type: String,
      enum: ['low', 'medium', 'high', 'critical'],
      default: 'medium',
    },
    title: {
      type: String,
      required: true,
      trim: true,
    },
    description: {
      type: String,
      required: true,
      trim: true,
    },
    evidence: [
      {
        type: String, // URLs to photos
        trim: true,
      },
    ],
    status: {
      type: String,
      enum: ['open', 'under_review', 'resolved', 'rejected', 'escalated'],
      default: 'open',
    },
    resolution: {
      action: {
        type: String,
        enum: ['full_refund', 'partial_refund', 'replacement', 'rejected', 'none'],
      },
      amount: Number,
      comment: String,
      // Who paid for a refund and how much came out of the shop's earnings, so the shop
      // (web and app) can see exactly what was taken and why.
      fundedBy: {
        type: String,
        enum: ['vendor', 'platform'],
      },
      vendorDeduction: Number,
      resolvedBy: {
        type: Schema.Types.ObjectId,
        ref: 'User',
      },
      resolvedAt: Date,
    },
    timeline: [
      {
        event: String,
        timestamp: {
          type: Date,
          default: Date.now,
        },
      },
    ],
  },
  {
    timestamps: true,
  }
);

// Give every new dispute a ticket number (8 hex characters, ~4 billion values)
disputeSchema.pre('validate', function () {
  if (this.isNew && !this.ticketNumber) {
    this.ticketNumber = `TKT-${crypto.randomBytes(4).toString('hex').toUpperCase()}`;
  }
});

// Indexes for query optimization
disputeSchema.index({ status: 1, priority: -1, createdAt: -1 }); // Admin queue (high priority first)
disputeSchema.index({ business: 1, status: 1, createdAt: -1 }); // Business disputes
disputeSchema.index({ customer: 1, status: 1, createdAt: -1 }); // Customer disputes
disputeSchema.index({ order: 1 }); // Dispute by order lookup
disputeSchema.index({ type: 1, status: 1, createdAt: -1 }); // Disputes by type
disputeSchema.index({ 'resolution.resolvedBy': 1, 'resolution.resolvedAt': -1 }, { sparse: true }); // Admin resolution tracking

const Dispute = mongoose.model('Dispute', disputeSchema);

module.exports = Dispute;
