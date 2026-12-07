const mongoose = require('mongoose');
const { normalizeRwandaMobile } = require('../utils/phone');
const { withPresentedDocuments } = require('../utils/kycDocuments');
const Schema = mongoose.Schema;

const businessSchema = new Schema(
  {
    owner: {
      type: Schema.Types.ObjectId,
      ref: 'User',
      required: true,
    },
    name: {
      type: String,
      required: true,
      trim: true,
    },
    description: {
      type: String,
      trim: true,
    },
    type: {
      type: String,
      enum: ['farmer', 'supermarket', 'restaurant', 'bakery', 'cafe', 'other'],
      default: 'restaurant',
    },

    // Contact Info
    email: {
      type: String,
      lowercase: true,
      trim: true,
    },
    phone: {
      type: String,
      trim: true,
    },
    website: {
      type: String,
      trim: true,
      maxlength: 300,
      // Only a real web address: "shop.rw" becomes "https://shop.rw"; anything that is not
      // http(s) (javascript:, data:, ...) is dropped, so it is always safe to show as a link.
      set: (v) => {
        if (typeof v !== 'string') return v;
        const t = v.trim();
        if (!t) return '';
        const withScheme = /^[a-z][a-z0-9+.-]*:/i.test(t) ? t : `https://${t}`;
        return /^https?:\/\/[^\s<>"']+$/i.test(withScheme) ? withScheme : '';
      },
    },
    tagline: {
      type: String,
      trim: true,
      maxlength: 120,
    },
    contactPerson: {
      type: String,
      trim: true,
      maxlength: 100,
    },
    contactEmail: {
      type: String,
      lowercase: true,
      trim: true,
    },

    // The shop's own "pause orders" switch: while false, customers can still look at the shop but
    // cannot place a new order (checkout refuses it). Separate from opening hours, which are
    // only shown to customers.
    acceptingOrders: {
      type: Boolean,
      default: true,
    },

    // Opening hours shown to customers: one entry per weekday, plus dated exceptions
    businessHours: [
      {
        _id: false,
        day: {
          type: String,
          enum: ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'],
          required: true,
        },
        from: { type: String, match: /^(\d{2}:\d{2})?$/ },
        to: { type: String, match: /^(\d{2}:\d{2})?$/ },
        closed: { type: Boolean, default: false },
      },
    ],
    specialHours: [
      {
        _id: false,
        date: { type: String, required: true, match: /^\d{4}-\d{2}-\d{2}$/ },
        description: { type: String, trim: true, maxlength: 100 },
        from: { type: String, match: /^(\d{2}:\d{2})?$/ },
        to: { type: String, match: /^(\d{2}:\d{2})?$/ },
        closed: { type: Boolean, default: false },
      },
    ],

    // Location
    address: {
      type: Schema.Types.Mixed, // Can be string or object
      required: true,
    },
    location: {
      type: {
        type: String,
        enum: ['Point'],
        default: 'Point',
      },
      coordinates: {
        type: [Number],
        default: [0, 0], // [longitude, latitude]
      },
    },

    // Verification
    verification: {
      status: {
        type: String,
        enum: ['unverified', 'pending', 'verified', 'approved', 'rejected', 'info_requested'],
        default: 'unverified',
      },
      documents: [
        {
          type: {
            type: String, // license, health_cert, id_card
            default: 'other',
          },
          url: {
            type: String,
          },
          // Private storage details (see utils/kycDocuments.js). Documents saved before the move to
          // private storage have only `url`.
          publicId: String,
          resourceType: String,
          deliveryType: String,
          format: String,
          uploadedAt: {
            type: Date,
            default: Date.now,
          },
        },
      ],
      submittedAt: Date,
      verifiedAt: Date,
      notes: String,
      // Why an application was rejected / what the reviewer still needs, so the vendor can act on it
      rejectionReason: String,
      infoRequestMessage: String,
      approvalMessage: String,
      reviewedAt: Date,
      reviewedBy: { type: mongoose.Schema.Types.ObjectId, ref: 'User' },
    },

    // Operation
    status: {
      type: String,
      enum: ['active', 'inactive', 'suspended'],
      default: 'active',
    },

    rating: {
      average: {
        type: Number,
        default: 0,
      },
      count: {
        type: Number,
        default: 0,
      },
    },

    metrics: {
      mealsSaved: {
        type: Number,
        default: 0,
      },
      co2Saved: {
        type: Number,
        default: 0,
      },
    },

    // Media/Images
    media: {
      logo: { type: String },
      coverImage: { type: String },
      photos: [{ type: String }],
    },

    // Statistics
    stats: {
      totalOrders: { type: Number, default: 0 },
      totalListings: { type: Number, default: 0 },
      averageRating: { type: Number, default: 0 },
      reviewCount: { type: Number, default: 0 },
      balance: { type: Number, default: 0 },
      // When the last payout was requested - enforces payoutIntervalDays.
      lastPayoutRequestedAt: { type: Date },
      impact: {
        co2Saved: { type: Number, default: 0 },
        mealsRescued: { type: Number, default: 0 },
        waterSaved: { type: Number, default: 0 },
        // kg of food rescued (estimated)
        kgSaved: { type: Number, default: 0 },
      },
    },

    // Delivery Settings
    deliverySettings: {
      enabled: { type: Boolean, default: false },
      fee: { type: Number, default: 0 },
      radius: { type: Number, default: 5 }, // km
      minOrder: { type: Number, default: 0 },
    },

    // Contact Info (structured)
    contact: {
      email: { type: String },
      phone: { type: String },
      whatsapp: { type: String },
    },

    // Payout Information
    payoutInfo: {
      preferredMethod: { type: String, enum: ['bank', 'mobile'], default: 'mobile' },
      bankName: { type: String },
      accountHolder: { type: String },
      accountNumber: { type: String },
      swiftCode: { type: String },
      mobileProvider: { type: String, default: 'MTN' },
      mobilePhone: { type: String },
      mobileAccountName: { type: String },
    },
  },
  {
    timestamps: true,
    toJSON: {
      transform: (doc, ret) => {
        // Mask sensitive payout information
        if (ret.payoutInfo) {
          if (ret.payoutInfo.accountNumber) {
            ret.payoutInfo.accountNumber = '****' + ret.payoutInfo.accountNumber.slice(-4);
          }
          if (ret.payoutInfo.swiftCode) {
            ret.payoutInfo.swiftCode = '****';
          }
        }
        // KYC documents leave only as short-lived signed links
        withPresentedDocuments(ret);
        delete ret.__v;
        return ret;
      },
    },
  }
);

// Indexes for query optimization
// Payout details decide where real money is sent, so reject junk instead of saving it.
businessSchema.pre('validate', function () {
  if (this.isModified('payoutInfo.mobilePhone') && this.payoutInfo?.mobilePhone?.trim()) {
    if (!normalizeRwandaMobile(this.payoutInfo.mobilePhone)) {
      this.invalidate(
        'payoutInfo.mobilePhone',
        'Enter a valid Rwandan mobile number, like 0788 123 456'
      );
    }
  }
  if (this.isModified('payoutInfo.accountNumber') && this.payoutInfo?.accountNumber?.trim()) {
    if (!/^[A-Za-z0-9 -]{5,34}$/.test(this.payoutInfo.accountNumber.trim())) {
      this.invalidate('payoutInfo.accountNumber', 'Enter a valid bank account number');
    }
  }
});

businessSchema.index({ location: '2dsphere' }); // Geospatial queries (nearby businesses)
businessSchema.index({ name: 'text', description: 'text' }); // Full-text search
businessSchema.index({ owner: 1 }); // Owner's businesses lookup
businessSchema.index({ status: 1, type: 1 }); // Filter by status and type
businessSchema.index({ status: 1, createdAt: -1 }); // Active businesses by date
businessSchema.index({ 'verification.status': 1, createdAt: -1 }); // Admin approval queue
businessSchema.index({ type: 1, status: 1, 'rating.average': -1 }); // Top rated by type
businessSchema.index({ 'stats.totalOrders': -1 }); // Top businesses by orders
businessSchema.index({ 'metrics.mealsSaved': -1 }); // Impact leaderboard

const Business = mongoose.model('Business', businessSchema);

module.exports = Business;
