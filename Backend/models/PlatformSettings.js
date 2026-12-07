const mongoose = require('mongoose');

const platformSettingsSchema = new mongoose.Schema(
  {
    // General Settings
    platformName: {
      type: String,
      default: 'ChopNow',
    },
    platformTagline: {
      type: String,
      default: 'Save Food, Save Money, Save the Planet',
    },
    supportEmail: {
      type: String,
      default: 'contact@chopnow.app',
    },
    // Moving Man's dispatch line: shown on a delivery order once the rider is booked.
    courierHelpPhone: {
      type: String,
      default: '+250 781 727 394',
    },
    supportPhone: {
      type: String,
      default: '+250 794 758 542',
    },
    // The oldest mobile app version still allowed to run ("1.2.0"). Empty = no minimum. Older apps
    // show "Update ChopNow" instead of working against an API they no longer understand.
    minimumAppVersion: {
      type: String,
      default: '',
      trim: true,
      match: [/^(\d+\.\d+\.\d+)?$/, 'Use a version like 1.2.0'],
    },

    // Commission & Payout Settings
    platformFeePercent: {
      type: Number,
      default: 10,
      min: 0,
      max: 100,
    },
    minimumWithdrawal: {
      type: Number,
      default: 5000, // RWF
    },
    // Earnings from a completed order are held this many days before they can
    // be withdrawn, so refunds/disputes in that window come out of held money.
    payoutHoldDays: {
      type: Number,
      default: 7,
      min: 0,
      max: 60,
    },
    // A payee can request at most one payout per this many days.
    payoutIntervalDays: {
      type: Number,
      default: 7,
      min: 0,
      max: 60,
    },

    // Checkout pricing & payment options
    // Cash is off by default: the vendor keeps cash in hand, so the platform
    // has no way to collect its commission on it.
    cashPaymentsEnabled: {
      type: Boolean,
      default: false,
    },
    // Flat delivery fee (RWF) charged per vendor order - set by the platform,
    // not by vendors or riders, so customers are never overcharged.
    deliveryFee: {
      type: Number,
      default: 1000,
      min: 0,
    },
    // Platform's share of each delivery fee; the rider earns the rest. ChopNow takes no commission
    // on delivery: the customer pays the courier's price and all of it goes to the courier.
    deliveryCommissionPercent: {
      type: Number,
      default: 0,
      min: 0,
      max: 100,
    },
    // Tax added on top of (items + delivery). 0 = no tax line at checkout.
    taxPercent: {
      type: Number,
      default: 0,
      min: 0,
      max: 100,
    },
    taxLabel: {
      type: String,
      default: 'VAT',
      trim: true,
      maxlength: 30,
    },

    // Feature Toggles
    allowNewRegistrations: {
      type: Boolean,
      default: true,
    },
    requireEmailVerification: {
      type: Boolean,
      default: true,
    },
    allowGuestCheckout: {
      type: Boolean,
      default: false,
    },
    enableReviews: {
      type: Boolean,
      default: true,
    },
    enableNotifications: {
      type: Boolean,
      default: true,
    },
    maintenanceMode: {
      type: Boolean,
      default: false,
    },

    // Admin Notification Settings
    sendOrderConfirmation: {
      type: Boolean,
      default: true,
    },
    sendPayoutNotification: {
      type: Boolean,
      default: true,
    },
    sendNewVendorAlert: {
      type: Boolean,
      default: true,
    },
    sendWeeklyReport: {
      type: Boolean,
      default: true,
    },

    // Metadata
    lastUpdatedBy: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
    },
    updatedAt: {
      type: Date,
      default: Date.now,
    },
  },
  {
    timestamps: true,
  }
);

// Ensure only one settings document exists (singleton pattern)
// Hot-path reads (the maintenance check runs before every request) keep a copy for a few
// seconds instead of asking the database each time: the database is far from the server,
// so each read costs a long round trip. Any save clears it. Read-only: never save it.
const CACHE_MS = 10 * 1000;
let cached = null; // { value, expires }
const clearCachedSettings = () => {
  cached = null;
};
platformSettingsSchema.post('save', clearCachedSettings);
platformSettingsSchema.post('findOneAndUpdate', clearCachedSettings);
platformSettingsSchema.post('updateOne', clearCachedSettings);

platformSettingsSchema.statics.getCachedSettings = async function () {
  if (process.env.NODE_ENV !== 'test' && cached && cached.expires > Date.now()) {
    return cached.value;
  }
  const settings = await this.getSettings();
  const value = settings.toObject();
  cached = { value, expires: Date.now() + CACHE_MS };
  return value;
};
platformSettingsSchema.statics.clearCachedSettings = clearCachedSettings;

platformSettingsSchema.statics.getSettings = async function () {
  let settings = await this.findOne();
  if (!settings) {
    settings = await this.create({});
  }
  return settings;
};

platformSettingsSchema.statics.updateSettings = async function (updates, adminId) {
  let settings = await this.findOne();
  if (!settings) {
    settings = new this({});
  }

  // Update allowed fields only
  const allowedFields = [
    'platformName',
    'platformTagline',
    'supportEmail',
    'supportPhone',
    'courierHelpPhone',
    'minimumAppVersion',
    'platformFeePercent',
    'minimumWithdrawal',
    'payoutHoldDays',
    'payoutIntervalDays',
    'cashPaymentsEnabled',
    'deliveryFee',
    'deliveryCommissionPercent',
    'taxPercent',
    'taxLabel',
    'allowNewRegistrations',
    'requireEmailVerification',
    'allowGuestCheckout',
    'enableReviews',
    'enableNotifications',
    'maintenanceMode',
    'sendOrderConfirmation',
    'sendPayoutNotification',
    'sendNewVendorAlert',
    'sendWeeklyReport',
  ];

  allowedFields.forEach((field) => {
    if (updates[field] !== undefined) {
      settings[field] = updates[field];
    }
  });

  settings.lastUpdatedBy = adminId;
  settings.updatedAt = new Date();

  await settings.save();
  return settings;
};

module.exports = mongoose.model('PlatformSettings', platformSettingsSchema);
