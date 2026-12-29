const Business = require('../models/Business');
const Listing = require('../models/Listing');
const { findBusinessDeletionBlocker } = require('../services/accountService');
const User = require('../models/User');
const Notification = require('../models/Notification');
const { notifyPayee } = require('../services/ledgerService');

const PAYOUT_FIELDS = [
  'preferredMethod',
  'bankName',
  'accountHolder',
  'accountNumber',
  'swiftCode',
  'mobileProvider',
  'mobilePhone',
  'mobileAccountName',
];
const { uploadToCloudinary, uploadMultipleToCloudinary } = require('../utils/cloudinaryUpload');
const {
  sendBusinessApprovedEmail,
  sendBusinessRejectedEmail,
  sendBusinessInfoRequestedEmail,
  sendBusinessRescindedEmail,
} = require('../utils/emailService');
const logger = require('../utils/logger');
const { isAdminUser } = require('../utils/roles');
const { friendlyDbError } = require('../utils/dbErrors');
const { missingForApproval } = require('../utils/businessReadiness');
const { normalizeRwandaMobile } = require('../utils/phone');
const { KYC_FOLDER, withPresentedDocuments } = require('../utils/kycDocuments');

// Fields that must never reach the public business endpoints (payout details, balance, KYC
// documents, reviewer notes). `.lean()` skips the model's toJSON masking, so they are
// left out explicitly. verification.status stays public for the "verified" badge.
const PUBLIC_BUSINESS_FIELDS =
  '-payoutInfo -verification.documents -verification.notes -verification.rejectionReason ' +
  '-verification.infoRequestMessage -verification.approvalMessage -verification.reviewedBy ' +
  '-stats.balance -stats.lastPayoutRequestedAt';
const stripPrivateBusinessFields = (business) => {
  delete business.payoutInfo;
  if (business.stats) {
    delete business.stats.balance;
    delete business.stats.lastPayoutRequestedAt;
  }
  if (business.verification) business.verification = { status: business.verification.status };
  return business;
};

// Same masking as the Business model's toJSON, for lean results shown to owners/admins.
const maskPayoutInfo = (business) => {
  // Lean documents skip the model's toJSON: KYC links are signed here for owner/admin responses
  withPresentedDocuments(business);
  if (business?.payoutInfo) {
    const info = { ...business.payoutInfo };
    if (info.accountNumber) info.accountNumber = '****' + String(info.accountNumber).slice(-4);
    if (info.swiftCode) info.swiftCode = '****';
    return { ...business, payoutInfo: info };
  }
  return business;
};

/**
 * @desc    Create a new business
 * @route   POST /api/businesses
 * @access  Private (business_owner, admin)
 */
const createBusiness = async (req, res) => {
  try {
    const { name, type, description, contact, address, deliverySettings } = req.body;

    // Validation
    if (!name || !type || !contact || !address) {
      return res.status(400).json({ message: 'Please provide all required fields' });
    }

    // Set location from address coordinates if provided
    const location = address?.location?.coordinates
      ? { type: 'Point', coordinates: address.location.coordinates }
      : undefined;

    if (address && address.location) {
      delete address.location;
    }

    // Every business type requires admin document verification before it
    // can start selling - matches the signup UI, which already told every
    // type (bakery, farmer, supermarket included) that verification was
    // required and forced them through the KYC upload step regardless.
    const requiresVerification = true;

    const verificationData = {
      status: 'unverified',
      documents: [],
    };

    const businessStatus = 'inactive';

    const business = await Business.create({
      name,
      type,
      description,
      owner: req.user._id,
      email: contact?.email,
      phone: contact?.phone,
      website: contact?.website,
      address,
      location,
      deliverySettings,
      status: businessStatus,
      verification: verificationData,
    });

    // Upgrade user role if they don't already have business_owner role
    if (!req.user.roles.includes('business_owner')) {
      req.user.roles.push('business_owner');
      req.user.activeRole = 'business_owner';
      await req.user.save();
    }

    res.status(201).json({
      ...business.toObject(),
      requiresVerification,
    });
  } catch (error) {
    res.status(500).json({
      message: process.env.NODE_ENV === 'production' ? 'Internal server error' : error.message,
    });
  }
};

/**
 * @desc    Get all businesses with filters
 * @route   GET /api/businesses
 * @access  Public
 */
const getBusinesses = async (req, res) => {
  try {
    const { type, status, search, lat, lng, radius = 5000 } = req.query;
    const isAdmin = isAdminUser(req.user);
    const page = Math.max(parseInt(req.query.page) || 1, 1);
    const limit = Math.min(Math.max(parseInt(req.query.limit) || 10, 1), 500);
    const skip = (page - 1) * limit;

    const query = {};

    // Filter by type
    // Values from the address bar are matched as exact text ($eq), never as query operators.
    if (type) query.type = { $eq: String(type) };

    // Only admins may see pending/rejected/suspended shops; everyone else gets active ones.
    // Special-case 'all' to disable status filtering.
    if (!isAdmin) {
      query.status = 'active';
    } else if (status && status !== 'all') {
      query.status = { $eq: String(status) };
    } else if (!status) {
      query.status = 'active';
    }

    // Text search
    if (search) {
      query.$text = { $search: String(search) };
    }

    // Geospatial search (nearby businesses). `location` is the 2dsphere-indexed
    // field createBusiness populates; `address.location` is deleted on create.
    // $geoWithin rather than $near: countDocuments() below rejects $near (it used to 500).
    if (lat !== undefined || lng !== undefined) {
      const latNum = parseFloat(lat);
      const lngNum = parseFloat(lng);
      if (
        !Number.isFinite(latNum) ||
        !Number.isFinite(lngNum) ||
        Math.abs(latNum) > 90 ||
        Math.abs(lngNum) > 180
      ) {
        return res.status(400).json({ message: 'Please provide a valid latitude and longitude' });
      }
      const radiusMeters = Math.min(Math.max(parseInt(radius) || 5000, 1), 50000);
      query.location = {
        $geoWithin: { $centerSphere: [[lngNum, latNum], radiusMeters / 6378100] },
      };
    }

    const businesses = await Business.find(query)
      .select(isAdmin ? '' : PUBLIC_BUSINESS_FIELDS)
      .populate('owner', isAdmin ? 'firstName lastName email' : 'firstName lastName')
      .skip(skip)
      .limit(limit)
      .sort({ createdAt: -1 })
      .lean();

    const total = await Business.countDocuments(query);

    res.json({
      businesses: isAdmin ? businesses.map(maskPayoutInfo) : businesses,
      currentPage: page,
      totalPages: Math.ceil(total / limit),
      total,
    });
  } catch (error) {
    res.status(500).json({
      message: process.env.NODE_ENV === 'production' ? 'Internal server error' : error.message,
    });
  }
};

/**
 * @desc    Get business by ID
 * @route   GET /api/businesses/:id
 * @access  Public
 */
const getBusinessById = async (req, res) => {
  try {
    const business = await Business.findById(req.params.id)
      .populate('owner', 'firstName lastName email phone')
      .lean();

    if (!business) {
      return res.status(404).json({ message: 'Business not found' });
    }

    const ownerId = business.owner?._id || business.owner;
    const isOwner = req.user && ownerId && String(ownerId) === String(req.user._id);
    if (isOwner || isAdminUser(req.user)) {
      return res.json(maskPayoutInfo(business));
    }

    // The public only sees active shops, and never payout, KYC or owner contact details
    if (business.status !== 'active') {
      return res.status(404).json({ message: 'Business not found' });
    }
    stripPrivateBusinessFields(business);
    if (business.owner && typeof business.owner === 'object') {
      business.owner = {
        _id: business.owner._id,
        firstName: business.owner.firstName,
        lastName: business.owner.lastName,
      };
    }
    res.json(business);
  } catch (error) {
    res.status(500).json({
      message: process.env.NODE_ENV === 'production' ? 'Internal server error' : error.message,
    });
  }
};

/**
 * @desc    Update business
 * @route   PUT /api/businesses/:id
 * @access  Private (owner or admin)
 */
const updateBusiness = async (req, res) => {
  try {
    const business = await Business.findById(req.params.id);

    if (!business) {
      return res.status(404).json({ message: 'Business not found' });
    }

    // Check ownership
    if (business.owner.toString() !== req.user._id.toString() && !isAdminUser(req.user)) {
      return res.status(403).json({ message: 'Not authorized to update this business' });
    }

    // Payout details decide where the vendor's money goes. Masked values echoed back by
    // the form ("****7890") keep what is stored, and an actual change needs a recently
    // confirmed emailed code (POST /users/verify-sensitive-change-otp) unless an admin makes it.
    let payoutChanged = false;
    let verifiedOwner = null;
    if (req.body.payoutInfo !== undefined) {
      const current = business.payoutInfo?.toObject?.() || {};
      const incoming =
        req.body.payoutInfo && typeof req.body.payoutInfo === 'object' ? req.body.payoutInfo : {};
      const next = { ...current };
      for (const field of PAYOUT_FIELDS) {
        const value = incoming[field];
        if (value === undefined) continue;
        if (typeof value === 'string' && value.startsWith('****')) continue;
        next[field] = value;
      }
      payoutChanged = PAYOUT_FIELDS.some((f) => (next[f] ?? '') !== (current[f] ?? ''));
      if (payoutChanged && !isAdminUser(req.user)) {
        verifiedOwner = await User.findById(req.user._id).select('+sensitiveChangeVerifiedUntil');
        if (!(verifiedOwner?.sensitiveChangeVerifiedUntil > new Date())) {
          return res.status(403).json({
            message: 'Confirm the code we email you before changing payout details.',
            code: 'PAYOUT_CHANGE_NEEDS_CODE',
          });
        }
      }
      req.body.payoutInfo = next;
    }

    // Update fields
    const allowedUpdates = [
      'name',
      'type',
      'description',
      'contact',
      'deliverySettings',
      'payoutInfo',
      'tagline',
      'contactPerson',
      'contactEmail',
      'email',
      'phone',
      'website',
      'businessHours',
      'specialHours',
      'acceptingOrders',
    ];
    if (req.body.acceptingOrders !== undefined && typeof req.body.acceptingOrders !== 'boolean') {
      return res.status(400).json({ message: 'acceptingOrders must be true or false' });
    }
    allowedUpdates.forEach((field) => {
      if (req.body[field] !== undefined) {
        if (field === 'contact') {
          if (!req.body.contact || typeof req.body.contact !== 'object') return;
          if (req.body.contact.email) business.email = req.body.contact.email;
          if (req.body.contact.phone) business.phone = req.body.contact.phone;
          if (req.body.contact.website) business.website = req.body.contact.website;
        } else {
          business[field] = req.body[field];
        }
      }
    });

    for (const field of ['email', 'contactEmail']) {
      const value = req.body[field];
      if (
        value &&
        (typeof value !== 'string' ||
          value.length > 254 ||
          !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(value))
      ) {
        return res.status(400).json({ message: 'Please enter a valid email address' });
      }
    }
    if (req.body.phone && !/^\+?[\d\s-]{7,20}$/.test(req.body.phone)) {
      return res.status(400).json({ message: 'Please enter a valid phone number' });
    }
    if (Array.isArray(req.body.businessHours)) {
      const badDay = req.body.businessHours.find(
        (h) => h && typeof h === 'object' && !h.closed && h.from && h.to && h.from >= h.to
      );
      if (badDay) {
        return res
          .status(400)
          .json({ message: `${badDay.day}: closing time must be after opening` });
      }
    }

    // The address is merged into what is stored (the street text is edited on its own),
    // and the map pin keeps the geo index in step with it.
    if (req.body.address !== undefined) {
      const incoming = req.body.address;
      if (incoming && typeof incoming === 'object' && !Array.isArray(incoming)) {
        const { location, ...rest } = incoming;
        const current =
          business.address && typeof business.address === 'object'
            ? business.address
            : business.address
              ? { text: business.address }
              : {};
        const next = { ...current, ...rest };
        const [lng, lat] = location?.coordinates || [];
        if (
          Number.isFinite(lng) &&
          Number.isFinite(lat) &&
          Math.abs(lat) <= 90 &&
          Math.abs(lng) <= 180 &&
          !(lat === 0 && lng === 0)
        ) {
          next.lat = lat;
          next.lng = lng;
          business.location = { type: 'Point', coordinates: [lng, lat] };
        }
        business.address = next;
        business.markModified('address');
      } else if (incoming) {
        business.address = incoming;
      }
    }

    // Admin-only: allow operational status change (active/suspended)
    if (isAdminUser(req.user) && req.body.status !== undefined) {
      business.status = req.body.status;
    }

    await business.save();

    if (payoutChanged) {
      // One confirmed code, one change
      if (verifiedOwner) {
        verifiedOwner.sensitiveChangeVerifiedUntil = null;
        await verifiedOwner.save();
      }
      notifyPayee(
        { business: business._id },
        {
          title: 'Payout details changed',
          message:
            'The account your ChopNow earnings are paid to was just changed. If this was not you, contact support immediately.',
        }
      );
    }

    if (business.status !== 'active') {
      await Listing.updateMany(
        { business: business._id, status: 'active' },
        { status: 'inactive' }
      );
    }

    res.json(business);
  } catch (error) {
    const friendly = friendlyDbError(error);
    if (friendly) return res.status(friendly.status).json({ message: friendly.message });
    res.status(500).json({
      message: process.env.NODE_ENV === 'production' ? 'Internal server error' : error.message,
    });
  }
};

/**
 * @desc    Delete business
 * @route   DELETE /api/businesses/:id
 * @access  Private (owner or admin)
 */
const deleteBusiness = async (req, res) => {
  try {
    const business = await Business.findById(req.params.id);

    if (!business) {
      return res.status(404).json({ message: 'Business not found' });
    }

    // Check ownership
    if (business.owner.toString() !== req.user._id.toString() && !isAdminUser(req.user)) {
      return res.status(403).json({ message: 'Not authorized to delete this business' });
    }

    // Don't strand paying customers or money owed to the vendor
    const blocker = await findBusinessDeletionBlocker(business);
    if (blocker) {
      return res.status(409).json({ message: blocker });
    }

    // Its listings would otherwise stay buyable in browse, pointing at a shop that no longer exists
    await Listing.updateMany({ business: business._id, status: 'active' }, { status: 'inactive' });
    await business.deleteOne();

    res.json({ message: 'Business deleted successfully' });
  } catch (error) {
    res.status(500).json({
      message: process.env.NODE_ENV === 'production' ? 'Internal server error' : error.message,
    });
  }
};

/**
 * @desc    Upload business logo
 * @route   POST /api/businesses/:id/logo
 * @access  Private (owner or admin)
 */
const uploadLogo = async (req, res) => {
  try {
    if (!req.file) {
      return res.status(400).json({ message: 'Please upload an image' });
    }

    const business = await Business.findById(req.params.id);

    if (!business) {
      return res.status(404).json({ message: 'Business not found' });
    }

    // Check ownership
    if (business.owner.toString() !== req.user._id.toString() && !isAdminUser(req.user)) {
      return res.status(403).json({ message: 'Not authorized' });
    }

    // Upload to Cloudinary
    const result = await uploadToCloudinary(req.file.buffer, 'chopnow/businesses/logos');

    // Initialize media object if not exists
    if (!business.media) business.media = {};
    business.media.logo = result.secure_url;
    await business.save();

    res.json({
      message: 'Logo uploaded successfully',
      logo: result.secure_url,
    });
  } catch (error) {
    res.status(500).json({
      message: process.env.NODE_ENV === 'production' ? 'Internal server error' : error.message,
    });
  }
};

/**
 * @desc    Upload business cover image
 * @route   POST /api/businesses/:id/cover
 * @access  Private (owner or admin)
 */
const uploadCoverImage = async (req, res) => {
  try {
    if (!req.file) {
      return res.status(400).json({ message: 'Please upload an image' });
    }

    const business = await Business.findById(req.params.id);

    if (!business) {
      return res.status(404).json({ message: 'Business not found' });
    }

    // Check ownership
    if (business.owner.toString() !== req.user._id.toString() && !isAdminUser(req.user)) {
      return res.status(403).json({ message: 'Not authorized' });
    }

    // Upload to Cloudinary
    const result = await uploadToCloudinary(req.file.buffer, 'chopnow/businesses/covers');

    // Initialize media object if not exists
    if (!business.media) business.media = {};
    business.media.coverImage = result.secure_url;
    await business.save();

    res.json({
      message: 'Cover image uploaded successfully',
      coverImage: result.secure_url,
    });
  } catch (error) {
    res.status(500).json({
      message: process.env.NODE_ENV === 'production' ? 'Internal server error' : error.message,
    });
  }
};

/**
 * @desc    Upload business photos
 * @route   POST /api/businesses/:id/photos
 * @access  Private (owner or admin)
 */
const uploadPhotos = async (req, res) => {
  try {
    if (!req.files || req.files.length === 0) {
      return res.status(400).json({ message: 'Please upload at least one image' });
    }

    const business = await Business.findById(req.params.id);

    if (!business) {
      return res.status(404).json({ message: 'Business not found' });
    }

    // Check ownership
    if (business.owner.toString() !== req.user._id.toString() && !isAdminUser(req.user)) {
      return res.status(403).json({ message: 'Not authorized' });
    }

    // Upload to Cloudinary
    const photoUrls = await uploadMultipleToCloudinary(req.files, 'chopnow/businesses/photos');

    // Initialize media object if not exists
    if (!business.media) business.media = { photos: [] };
    if (!business.media.photos) business.media.photos = [];
    business.media.photos.push(...photoUrls);
    await business.save();

    res.json({
      message: 'Photos uploaded successfully',
      photos: business.media.photos,
    });
  } catch (error) {
    res.status(500).json({
      message: process.env.NODE_ENV === 'production' ? 'Internal server error' : error.message,
    });
  }
};

/**
 * @desc    Upload business KYC documents
 * @route   POST /api/businesses/:id/kyc
 * @access  Private (owner or admin)
 */
const uploadKYC = async (req, res) => {
  try {
    if (!req.files || req.files.length === 0) {
      return res.status(400).json({ message: 'Please upload a document (Image or PDF)' });
    }

    const business = await Business.findById(req.params.id);

    if (!business) {
      return res.status(404).json({ message: 'Business not found' });
    }

    // Check ownership
    if (business.owner.toString() !== req.user._id.toString() && !isAdminUser(req.user)) {
      return res.status(403).json({ message: 'Not authorized' });
    }

    // What the vendor sent now, or what is already on file. A shop going for review needs a
    // document, its real location and a number to call: checked BEFORE anything is uploaded, so a
    // missing detail never costs a wasted upload.
    let sentLocation;
    if (req.body.location) {
      try {
        const data =
          typeof req.body.location === 'string' ? JSON.parse(req.body.location) : req.body.location;
        const lat = Number(data?.lat);
        const lng = Number(data?.lng);
        if (Number.isFinite(lat) && Number.isFinite(lng)) {
          sentLocation = { type: 'Point', coordinates: [lng, lat] };
        }
      } catch (e) {
        logger.error({ err: e }, 'Error parsing location');
      }
    }
    const alreadyApprovedShop = ['approved', 'verified'].includes(business.verification?.status);
    if (!alreadyApprovedShop) {
      const missing = missingForApproval(
        {
          phone: (typeof req.body.phone === 'string' && req.body.phone) || business.phone,
          location: sentLocation || business.location,
        },
        (business.verification?.documents?.length || 0) + req.files.length
      );
      if (missing.length) {
        return res.status(400).json({ message: missing[0], missing });
      }
    }

    // Upload all files to Cloudinary
    const uploadedDocuments = [];

    for (const file of req.files) {
      // Determine resource type
      const isPDF = file.mimetype === 'application/pdf';
      const resourceType = isPDF ? 'auto' : 'image';

      // Upload to Cloudinary as a private asset: identity documents must not have a public address
      const result = await uploadToCloudinary(file.buffer, KYC_FOLDER, resourceType, {
        privateAsset: true,
      });

      uploadedDocuments.push({
        url: result.secure_url, // not openable by itself; clients get a signed link instead
        publicId: result.public_id,
        resourceType: result.resource_type,
        deliveryType: 'authenticated',
        format: result.format,
        uploadedAt: new Date(),
      });
    }

    // UPDATE BUSINESS DETAILS (Phone, Address, Location)
    const canonicalPhone = normalizeRwandaMobile(req.body.phone);
    if (canonicalPhone) {
      // Customers' order screens read contact.phone; the rest of the app reads phone.
      business.phone = `+${canonicalPhone}`;
      business.contact = {
        ...(business.contact?.toObject?.() || business.contact || {}),
        phone: business.phone,
      };
    }

    if (req.body.address) {
      // If address is just a string, update the text part
      if (typeof business.address === 'object') {
        business.address.text = req.body.address;
      } else {
        business.address = req.body.address;
      }
    }

    if (sentLocation) {
      business.location = sentLocation;
      // Also update address object if it exists
      if (business.address && typeof business.address === 'object') {
        business.address.lat = sentLocation.coordinates[1];
        business.address.lng = sentLocation.coordinates[0];
      }
    }

    // Initialize verification object if it doesn't exist
    if (!business.verification) {
      business.verification = {
        status: 'pending',
        documents: [],
        submittedAt: new Date(),
      };
    }

    // Add new documents to existing documents array
    business.verification.documents.push(...uploadedDocuments);
    // An approved business that adds a document stays approved (it must not lose
    // access to its dashboard); everyone else goes (back) to the review queue.
    const alreadyApproved = ['approved', 'verified'].includes(business.verification.status);
    if (!alreadyApproved) {
      business.verification.status = 'pending';
      business.verification.submittedAt = new Date();
      // A fresh submission answers the previous review
      business.verification.rejectionReason = undefined;
      business.verification.infoRequestMessage = undefined;
    }

    await business.save();

    res.json({
      message: alreadyApproved
        ? 'Document uploaded successfully.'
        : 'KYC documents uploaded successfully. Verification is pending.',
      verification: business.toJSON().verification,
      documentsUploaded: uploadedDocuments.length,
    });
  } catch (error) {
    res.status(500).json({
      message: process.env.NODE_ENV === 'production' ? 'Internal server error' : error.message,
    });
  }
};

/**
 * @desc    Get my businesses
 * @route   GET /api/businesses/my/list
 * @access  Private (business_owner)
 */
const getMyBusinesses = async (req, res) => {
  try {
    const page = Math.max(parseInt(req.query.page) || 1, 1);
    const limit = Math.min(Math.max(parseInt(req.query.limit) || 20, 1), 500);
    const skip = (page - 1) * limit;

    const query = { owner: req.user._id };

    const [businesses, total] = await Promise.all([
      Business.find(query).sort({ createdAt: -1 }).skip(skip).limit(limit).lean(),
      Business.countDocuments(query),
    ]);

    res.json({
      businesses: businesses.map((b) => withPresentedDocuments(b)),
      currentPage: page,
      totalPages: Math.ceil(total / limit),
      total,
    });
  } catch (error) {
    res.status(500).json({
      message: process.env.NODE_ENV === 'production' ? 'Internal server error' : error.message,
    });
  }
};

/**
 * @desc    Get business statistics
 * @route   GET /api/businesses/:id/stats
 * @access  Private (business owner, admin)
 */
const getBusinessStats = async (req, res) => {
  try {
    const business = await Business.findById(req.params.id).lean();
    const Order = require('../models/Order');

    if (!business) {
      return res.status(404).json({ message: 'Business not found' });
    }

    // Check authorization
    if (business.owner.toString() !== req.user._id.toString() && !isAdminUser(req.user)) {
      return res.status(403).json({ message: 'Not authorized' });
    }

    // Get today's date range
    const today = new Date();
    today.setHours(0, 0, 0, 0);
    const tomorrow = new Date(today);
    tomorrow.setDate(tomorrow.getDate() + 1);

    // Run all independent queries in parallel
    const [activeListings, ordersToday, revenueResult, mealsSaved] = await Promise.all([
      // Count active listings
      Listing.countDocuments({
        business: business._id,
        status: 'active',
      }),
      // Count orders today
      Order.countDocuments({
        business: business._id,
        createdAt: { $gte: today, $lt: tomorrow },
      }),
      // Calculate total revenue using aggregation instead of loading all orders
      Order.aggregate([
        { $match: { business: business._id, status: 'completed' } },
        { $group: { _id: null, total: { $sum: '$pricing.subtotal' } } },
      ]),
      // Calculate impact (meals saved)
      Order.countDocuments({
        business: business._id,
        status: 'completed',
      }),
    ]);

    const totalRevenue = revenueResult.length > 0 ? revenueResult[0].total : 0;

    res.json({
      activeListings,
      ordersToday,
      totalRevenue,
      mealsSaved,
      totalOrders: business.stats.totalOrders || 0,
      averageRating: business.stats.averageRating || 0,
    });
  } catch (error) {
    res.status(500).json({
      message: process.env.NODE_ENV === 'production' ? 'Internal server error' : error.message,
    });
  }
};

/**
 * @desc    Get pending businesses (admin approval queue)
 * @route   GET /api/businesses/pending
 * @access  Private (admin)
 */
const getPendingBusinesses = async (req, res) => {
  try {
    const page = Math.max(parseInt(req.query.page) || 1, 1);
    const limit = Math.min(Math.max(parseInt(req.query.limit) || 10, 1), 500);
    const skip = (page - 1) * limit;

    // Query by verification.status - include 'pending' (submitted KYC) and 'unverified' (awaiting KYC)
    const query = { 'verification.status': { $in: ['pending', 'unverified'] } };

    const businesses = await Business.find(query)
      .populate('owner', 'firstName lastName email phone')
      .skip(skip)
      .limit(limit)
      .sort({ createdAt: -1 })
      .lean();

    const total = await Business.countDocuments(query);

    // .lean() skips the model's toJSON, so the document links are signed here
    businesses.forEach((b) => withPresentedDocuments(b));

    res.json({
      businesses,
      currentPage: page,
      totalPages: Math.ceil(total / limit),
      total,
    });
  } catch (error) {
    res.status(500).json({
      message: process.env.NODE_ENV === 'production' ? 'Internal server error' : error.message,
    });
  }
};

/**
 * @desc    Approve business
 * @route   PATCH /api/businesses/:id/approve
 * @access  Private (admin)
 */
// Tell a shop's owner, inside the app (and by push when they allow it), what the review team
// decided. The application screen promises "we will notify you in the app", so every decision
// - approved, not approved, more information needed - leaves a notification as well as an email.
// A failure here must never undo the decision itself.
async function notifyShopOwner(business, { title, message, link }) {
  const ownerId = business.owner?._id || business.owner;
  if (!ownerId) return;
  try {
    await Notification.createNotification({
      user: ownerId,
      title,
      message,
      type: 'system',
      relatedBusiness: business._id,
      link,
    });
  } catch (err) {
    logger.error({ err, businessId: business._id }, 'Failed to notify shop owner of review result');
  }
}

const approveBusiness = async (req, res) => {
  try {
    const { message } = req.body;

    const business = await Business.findById(req.params.id).populate(
      'owner',
      'firstName lastName email'
    );

    if (!business) {
      return res.status(404).json({ message: 'Business not found' });
    }

    // No shop goes live without a document, a real location and a phone number to call - the
    // signup screens ask for all three, and this keeps an approval click from skipping them.
    const alreadyLive =
      business.status === 'active' &&
      ['approved', 'verified'].includes(business.verification?.status);
    if (!alreadyLive) {
      const missing = missingForApproval(business, business.verification?.documents?.length || 0);
      if (missing.length) {
        return res
          .status(400)
          .json({ message: `Cannot approve yet. ${missing.join(' ')}`, missing });
      }
    }

    business.status = 'active';
    if (!business.verification) {
      business.verification = {};
    }
    business.verification.status = 'approved';
    business.verification.rejectionReason = undefined;
    business.verification.infoRequestMessage = undefined;
    business.verification.reviewedAt = new Date();
    business.verification.reviewedBy = req.user._id;
    if (message) {
      business.verification.approvalMessage = message;
    }

    await business.save();

    await notifyShopOwner(business, {
      title: 'You are approved!',
      message: `${business.name} is now live on ChopNow. You can list surplus food.`,
      link: '/business/dashboard',
    });

    // Send approval email to business owner
    if (business.owner && business.owner.email) {
      const ownerName =
        `${business.owner.firstName || ''} ${business.owner.lastName || ''}`.trim() ||
        'Business Owner';
      try {
        await sendBusinessApprovedEmail(
          business.owner.email,
          business.name,
          ownerName,
          message || ''
        );
        logger.info(
          { businessId: business._id, ownerId: business.owner._id },
          'Business approval email sent'
        );
      } catch (emailError) {
        logger.error(
          { err: emailError, businessId: business._id },
          'Failed to send business approval email'
        );
        // Don't fail the approval if email fails
      }
    }

    res.json({ message: 'Business approved successfully', business });
  } catch (error) {
    logger.error({ err: error }, 'Error approving business');
    res.status(500).json({
      message: process.env.NODE_ENV === 'production' ? 'Internal server error' : error.message,
    });
  }
};

/**
 * @desc    Reject business
 * @route   PATCH /api/businesses/:id/reject
 * @access  Private (admin)
 */
const rejectBusiness = async (req, res) => {
  try {
    const { reason } = req.body;

    const business = await Business.findById(req.params.id).populate(
      'owner',
      'firstName lastName email'
    );

    if (!business) {
      return res.status(404).json({ message: 'Business not found' });
    }

    // Set main status to inactive (rejected is not a valid status in the schema)
    business.status = 'inactive';
    if (!business.verification) {
      business.verification = {};
    }
    business.verification.status = 'rejected';
    business.verification.rejectionReason = reason || 'Application rejected';
    business.verification.reviewedAt = new Date();
    business.verification.reviewedBy = req.user._id;

    await business.save();
    await notifyShopOwner(business, {
      title: 'Application not approved',
      message: `We could not approve ${business.name} yet. Open the app to see why and update your details.`,
      link: '/business/pending-review',
    });
    // An inactive shop's listings must not stay up for sale in public browse
    await Listing.updateMany({ business: business._id, status: 'active' }, { status: 'inactive' });

    // Send rejection email to business owner
    if (business.owner && business.owner.email) {
      const ownerName =
        `${business.owner.firstName || ''} ${business.owner.lastName || ''}`.trim() ||
        'Business Owner';
      try {
        await sendBusinessRejectedEmail(
          business.owner.email,
          business.name,
          ownerName,
          reason || ''
        );
        logger.info(
          { businessId: business._id, ownerId: business.owner._id },
          'Business rejection email sent'
        );
      } catch (emailError) {
        logger.error(
          { err: emailError, businessId: business._id },
          'Failed to send business rejection email'
        );
        // Don't fail the rejection if email fails
      }
    }

    res.json({ message: 'Business rejected', business });
  } catch (error) {
    logger.error({ err: error }, 'Error rejecting business');
    res.status(500).json({
      message: process.env.NODE_ENV === 'production' ? 'Internal server error' : error.message,
    });
  }
};

/**
 * @desc    Request more info from business
 * @route   PATCH /api/businesses/:id/request-info
 * @access  Private (admin)
 */
const requestMoreInfo = async (req, res) => {
  try {
    const { message } = req.body;

    const business = await Business.findById(req.params.id).populate(
      'owner',
      'firstName lastName email'
    );

    if (!business) {
      return res.status(404).json({ message: 'Business not found' });
    }

    if (!business.verification) {
      business.verification = {};
    }
    business.verification.status = 'info_requested';
    business.verification.infoRequestMessage = message || 'Please provide additional information';
    business.verification.reviewedAt = new Date();
    business.verification.reviewedBy = req.user._id;

    await business.save();

    await notifyShopOwner(business, {
      title: 'We need a little more information',
      message: `Open the app to see what we need to finish reviewing ${business.name}.`,
      link: '/business/pending-review',
    });

    // Send info request email to business owner
    if (business.owner && business.owner.email) {
      const ownerName =
        `${business.owner.firstName || ''} ${business.owner.lastName || ''}`.trim() ||
        'Business Owner';
      try {
        await sendBusinessInfoRequestedEmail(
          business.owner.email,
          business.name,
          ownerName,
          message || ''
        );
        logger.info(
          { businessId: business._id, ownerId: business.owner._id },
          'Business info request email sent'
        );
      } catch (emailError) {
        logger.error(
          { err: emailError, businessId: business._id },
          'Failed to send business info request email'
        );
        // Don't fail the request if email fails
      }
    }

    res.json({ message: 'Information requested', business });
  } catch (error) {
    logger.error({ err: error }, 'Error requesting info from business');
    res.status(500).json({
      message: process.env.NODE_ENV === 'production' ? 'Internal server error' : error.message,
    });
  }
};

/**
 * @desc    Rescind business approval (revoke approved status)
 * @route   PATCH /api/businesses/:id/rescind
 * @access  Private (admin)
 */
const rescindBusiness = async (req, res) => {
  try {
    const { reason } = req.body;

    const business = await Business.findById(req.params.id).populate(
      'owner',
      'firstName lastName email'
    );

    if (!business) {
      return res.status(404).json({ message: 'Business not found' });
    }

    // Can only rescind if currently approved/active
    if (business.verification?.status !== 'approved' && business.status !== 'active') {
      return res.status(400).json({ message: 'Can only rescind approved businesses' });
    }

    // Move back to pending status for re-review
    business.status = 'inactive';
    if (!business.verification) {
      business.verification = {};
    }
    business.verification.status = 'pending';
    business.verification.rescindReason = reason || 'Approval rescinded for review';
    business.verification.rescindedAt = new Date();
    business.verification.rescindedBy = req.user._id;

    await business.save();
    // An inactive shop's listings must not stay up for sale in public browse
    await Listing.updateMany({ business: business._id, status: 'active' }, { status: 'inactive' });

    await notifyShopOwner(business, {
      title: 'Your approval is on hold',
      message: `${business.name} is back in review for now, so it is not visible to customers. Open the app to see why.`,
      link: '/business/pending-review',
    });

    // Send rescind email to business owner
    if (business.owner && business.owner.email) {
      const ownerName =
        `${business.owner.firstName || ''} ${business.owner.lastName || ''}`.trim() ||
        'Business Owner';
      try {
        await sendBusinessRescindedEmail(
          business.owner.email,
          business.name,
          ownerName,
          reason || ''
        );
        logger.info(
          { businessId: business._id, ownerId: business.owner._id },
          'Business rescind email sent'
        );
      } catch (emailError) {
        logger.error(
          { err: emailError, businessId: business._id },
          'Failed to send business rescind email'
        );
        // Don't fail the rescind if email fails
      }
    }

    res.json({ message: 'Business approval rescinded', business });
  } catch (error) {
    logger.error({ err: error }, 'Error rescinding business');
    res.status(500).json({
      message: process.env.NODE_ENV === 'production' ? 'Internal server error' : error.message,
    });
  }
};

module.exports = {
  notifyShopOwner,
  createBusiness,
  getBusinesses,
  getBusinessById,
  updateBusiness,
  deleteBusiness,
  uploadLogo,
  uploadCoverImage,
  uploadPhotos,
  uploadKYC,
  getMyBusinesses,
  getBusinessStats,
  getPendingBusinesses,
  approveBusiness,
  rejectBusiness,
  requestMoreInfo,
  rescindBusiness,
};
