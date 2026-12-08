const mongoose = require('mongoose');
const Listing = require('../models/Listing');
const Business = require('../models/Business');
const { uploadMultipleToCloudinary } = require('../utils/cloudinaryUpload');
const logger = require('../utils/logger');
const { isAdminUser } = require('../utils/roles');
const { friendlyDbError } = require('../utils/dbErrors');
const { DIETARY_TAGS, FULFILLMENT_VALUES } = require('../config/listingOptions');
const { recordSearch, trendingTerms } = require('../services/searchTermService');
const { notifyBackInStock } = require('../services/stockAlertService');
const { canSeeUnpublished, publicStatusFilter } = require('../utils/listingVisibility');

/**
 * Adds the optional ?dietary= (all listed tags must match) and ?fulfillment= filters
 * to a listings query. Returns an error message for a value we do not know, else null.
 * `fulfillment=pickup` keeps everything: every listing can be collected.
 */
const applyExtraFilters = (query, { dietary, fulfillment }) => {
  if (dietary) {
    const tags = String(dietary)
      .split(',')
      .map((t) => t.trim())
      .filter(Boolean);
    const unknown = tags.find((t) => !DIETARY_TAGS.includes(t));
    if (unknown) return `Unknown dietary tag: ${unknown}`;
    if (tags.length) query.dietary = { $all: tags };
  }
  if (fulfillment) {
    if (!FULFILLMENT_VALUES.includes(fulfillment)) return `Unknown fulfillment: ${fulfillment}`;
    if (fulfillment === 'delivery') query.fulfillment = 'delivery';
  }
  return null;
};

/**
 * @desc    Create a new listing
 * @route   POST /api/listings
 * @access  Private (business_owner, admin)
 */
const createListing = async (req, res) => {
  try {
    const {
      title,
      description,
      business,
      category,
      pricing,
      inventory,
      timeWindow,
      fulfillment,
      nutritionalInfo, // Added
      images, // Added
      dietary,
      ingredients,
      limitPerCustomer,
      status,
    } = req.body;

    // Validation
    if (!title || !description || !business || !category || !pricing || !inventory || !timeWindow) {
      return res.status(400).json({ message: 'Please provide all required fields' });
    }

    // Verify business exists and user owns it
    const businessDoc = await Business.findById(business);
    if (!businessDoc) {
      return res.status(404).json({ message: 'Business not found' });
    }

    if (businessDoc.owner.toString() !== req.user._id.toString() && !isAdminUser(req.user)) {
      return res
        .status(403)
        .json({ message: 'Not authorized to create listing for this business' });
    }

    // businessDoc.status is the same active/inactive/suspended gate
    // approveBusiness/rejectBusiness/admin-suspend already set - a business
    // pending KYC review (inactive) or suspended must not be able to start
    // selling just by calling this endpoint directly, regardless of what
    // the signup UI implies. Types exempt from verification (bakery, farmer,
    // supermarket - see createBusiness) are created 'active' immediately, so
    // this doesn't block them.
    if (businessDoc.status !== 'active' && !isAdminUser(req.user)) {
      return res.status(403).json({
        message:
          'This business is not yet approved to sell. Please wait for verification to complete.',
      });
    }

    const listing = await Listing.create({
      title,
      description,
      business,
      category,
      pricing,
      inventory,
      timeWindow,
      fulfillment,
      nutritionalInfo,
      images,
      dietary,
      ingredients,
      limitPerCustomer,
      // A shop may save a listing as a draft; anything else starts live.
      ...(status === 'draft' ? { status: 'draft' } : {}),
    });

    // Update business stats
    businessDoc.stats.totalListings += 1;
    await businessDoc.save();

    res.status(201).json(listing);
  } catch (error) {
    const friendly = friendlyDbError(error);
    if (friendly) return res.status(friendly.status).json({ message: friendly.message });
    logger.error({ err: error }, 'Listing error');
    res.status(500).json({
      message: process.env.NODE_ENV === 'production' ? 'Internal server error' : error.message,
    });
  }
};

/**
 * @desc    Get all listings with filters
 * @route   GET /api/listings
 * @access  Public
 */
const getListings = async (req, res) => {
  try {
    // Each filter is a single value: a repeated key (?status=a&status=b) arrives as an array.
    const one = (v) => (typeof v === 'string' && v ? v : undefined);
    const [category, status, business, search] = [
      req.query.category,
      req.query.status,
      req.query.business,
      req.query.search,
    ].map(one);
    const page = Math.max(parseInt(req.query.page) || 1, 1);
    const limit = Math.min(parseInt(req.query.limit) || 20, 500);
    const skip = (page - 1) * limit;

    const query = {};

    // Filter by category
    if (category) query.category = { $eq: String(category) }; // exact text, never an operator

    // Filter by status (default to active only). Only an admin, or the owner of the shop being
    // asked about, may see listings that are not live (drafts, paused, expired, 'all').
    const wantsUnpublished = Boolean(status) && status !== 'active';
    const seeUnpublished = wantsUnpublished && (await canSeeUnpublished(req, business));
    if (wantsUnpublished && !seeUnpublished) {
      query.status = publicStatusFilter(status);
    } else if (status && status !== 'all') {
      query.status = { $eq: status };
    } else if (!status) {
      query.status = 'active';
    }

    // Filter by business
    if (business) {
      if (!mongoose.isValidObjectId(business)) {
        return res.status(400).json({ message: 'Invalid business id' });
      }
      query.business = { $eq: business };
    }

    // Text search
    if (search) {
      query.$text = { $search: String(search) };
      recordSearch(search); // for "trending searches"; never blocks or breaks the search
    }

    const filterError = applyExtraFilters(query, req.query);
    if (filterError) return res.status(400).json({ message: filterError });

    // Only apply the time window filter for the default/public "active now" view.
    // If a caller explicitly requests a status (e.g. inactive/expired/all), don't filter by time window
    // so admin/business dashboards can view historical/expired listings.
    if (!status) {
      const now = new Date();
      query['timeWindow.availableFrom'] = { $lte: now };
      query['timeWindow.availableUntil'] = { $gt: now };
    }

    // The page and the total are independent: ask for both at once (one round trip).
    const [listings, total] = await Promise.all([
      Listing.find(query)
        .populate('business', 'name type address media location rating acceptingOrders')
        .skip(skip)
        .limit(limit)
        .sort({ createdAt: -1 })
        .lean(),
      Listing.countDocuments(query),
    ]);

    res.json({
      listings,
      currentPage: page,
      totalPages: Math.ceil(total / limit),
      total,
    });
  } catch (error) {
    const friendly = friendlyDbError(error);
    if (friendly) return res.status(friendly.status).json({ message: friendly.message });
    logger.error({ err: error }, 'Listing error');
    res.status(500).json({
      message: process.env.NODE_ENV === 'production' ? 'Internal server error' : error.message,
    });
  }
};

/**
 * @desc    Get listings near a location
 * @route   GET /api/listings/nearby
 * @access  Public
 */
const getNearbyListings = async (req, res) => {
  try {
    const { category } = req.query;
    const lat = parseFloat(req.query.lat);
    const lng = parseFloat(req.query.lng);
    // Radius in meters, capped so one request can't scan the whole country.
    const radius = Math.min(parseInt(req.query.radius) || 5000, 50000);
    const page = Math.max(parseInt(req.query.page) || 1, 1);
    const limit = Math.min(parseInt(req.query.limit) || 20, 100);
    const skip = (page - 1) * limit;

    if (
      !Number.isFinite(lat) ||
      !Number.isFinite(lng) ||
      Math.abs(lat) > 90 ||
      Math.abs(lng) > 180
    ) {
      return res.status(400).json({ message: 'Please provide a valid latitude and longitude' });
    }

    // Businesses store coordinates in the top-level `location` field, which is
    // the one with the 2dsphere index (createBusiness moves them there and
    // deletes address.location). $geoNear also gives each business its
    // distance, which clients need to filter/sort by - this endpoint used to
    // query the unindexed `address.location` path (which MongoDB rejects) and
    // never returned a distance at all.
    const nearbyBusinesses = await Business.aggregate([
      {
        $geoNear: {
          near: { type: 'Point', coordinates: [lng, lat] },
          // Name the index field: older deployments also left a 2dsphere index on
          // address.location, and with two of them $geoNear refuses to pick one.
          key: 'location',
          distanceField: 'distanceMeters',
          maxDistance: radius,
          spherical: true,
          query: { status: 'active' },
        },
      },
      { $project: { _id: 1, distanceMeters: 1 } },
    ]);

    const businessIds = nearbyBusinesses.map((b) => b._id);
    const distanceKmByBusiness = new Map(
      nearbyBusinesses.map((b) => [String(b._id), Math.round(b.distanceMeters / 100) / 10])
    );

    // Then find active listings from those businesses
    const query = {
      business: { $in: businessIds },
      status: 'active',
    };

    if (category) query.category = { $eq: String(category) }; // exact text, never an operator

    const filterError = applyExtraFilters(query, req.query);
    if (filterError) return res.status(400).json({ message: filterError });

    // Only show listings within time window
    const now = new Date();
    query['timeWindow.availableFrom'] = { $lte: now };
    query['timeWindow.availableUntil'] = { $gt: now };

    // The page and the total are independent: ask for both at once (one round trip).
    const [listings, total] = await Promise.all([
      Listing.find(query)
        .populate('business', 'name type address media location rating acceptingOrders')
        .skip(skip)
        .limit(limit)
        .sort({ createdAt: -1 })
        .lean(),
      Listing.countDocuments(query),
    ]);

    res.json({
      // Distance in km (one decimal), from the listing's business.
      listings: listings.map((l) => ({
        ...l,
        distance: distanceKmByBusiness.get(String(l.business?._id || l.business)),
      })),
      currentPage: page,
      totalPages: Math.ceil(total / limit),
      total,
    });
  } catch (error) {
    const friendly = friendlyDbError(error);
    if (friendly) return res.status(friendly.status).json({ message: friendly.message });
    logger.error({ err: error }, 'Listing error');
    res.status(500).json({
      message: process.env.NODE_ENV === 'production' ? 'Internal server error' : error.message,
    });
  }
};

/**
 * @desc    The most searched words lately (a word needs at least 3 searches to appear)
 * @route   GET /api/listings/trending
 * @access  Public
 */
const getTrendingSearches = async (req, res) => {
  try {
    const limit = parseInt(req.query.limit) || 8;
    res.json({ terms: await trendingTerms({ limit }) });
  } catch (error) {
    logger.error({ err: error }, 'Trending searches error');
    res.status(500).json({
      message: process.env.NODE_ENV === 'production' ? 'Internal server error' : error.message,
    });
  }
};

/**
 * @desc    Get listing by ID
 * @route   GET /api/listings/:id
 * @access  Public
 */
const getListingById = async (req, res) => {
  try {
    const listing = await Listing.findById(req.params.id).populate(
      'business',
      'name type address contact media deliverySettings location'
    );

    if (!listing) {
      return res.status(404).json({ message: 'Listing not found' });
    }

    // A draft was never published: only its shop (or an admin) can open it.
    if (listing.status === 'draft' && !(await canSeeUnpublished(req, listing.business))) {
      return res.status(404).json({ message: 'Listing not found' });
    }

    // Increment view count atomically without calling save() (which runs full schema validation and can fail on read-only requests)
    await Listing.findByIdAndUpdate(req.params.id, {
      $inc: { 'stats.views': 1 },
    });
    if (!listing.stats) listing.stats = { views: 0, orders: 0 };
    listing.stats.views = (listing.stats.views || 0) + 1;

    res.json(listing);
  } catch (error) {
    const friendly = friendlyDbError(error);
    if (friendly) return res.status(friendly.status).json({ message: friendly.message });
    logger.error({ err: error }, 'Listing error');
    res.status(500).json({
      message: process.env.NODE_ENV === 'production' ? 'Internal server error' : error.message,
    });
  }
};

/**
 * @desc    Update listing
 * @route   PUT /api/listings/:id
 * @access  Private (business owner or admin)
 */
const updateListing = async (req, res) => {
  try {
    const listing = await Listing.findById(req.params.id).populate('business');

    if (!listing) {
      return res.status(404).json({ message: 'Listing not found' });
    }

    // Check ownership
    if (listing.business?.owner?.toString() !== req.user._id.toString() && !isAdminUser(req.user)) {
      return res.status(403).json({ message: 'Not authorized to update this listing' });
    }

    // A shop that is suspended or still awaiting approval cannot put anything on sale
    // (createListing already refuses it; an edit must not be a way round that).
    if (
      listing.business?.status !== 'active' &&
      !isAdminUser(req.user) &&
      (req.body.status === 'active' ||
        (listing.status === 'sold_out' && req.body.inventory?.quantity !== undefined))
    ) {
      return res.status(403).json({
        message: 'This business is not approved to sell right now, so listings cannot go live.',
      });
    }

    // Remember whether it could be bought before this edit, to tell people waiting for it.
    const wasOnOffer = listing.isAvailable();

    // Update fields
    const allowedUpdates = [
      'title',
      'description',
      'category',
      'pricing',
      'inventory',
      'timeWindow',
      'fulfillment',
      'status',
      'nutritionalInfo',
      'images',
      'dietary',
      'ingredients',
      'limitPerCustomer',
    ];

    // Sub-objects are merged, not replaced: the edit form sends e.g. { pricing: { price } }
    // or { inventory: { quantity, unit } }, and replacing the whole object used to drop
    // originalPrice/currency and the stock held for unpaid checkouts (inventory.reserved).
    const mergedObjects = ['pricing', 'inventory', 'timeWindow', 'fulfillment', 'nutritionalInfo'];
    allowedUpdates.forEach((field) => {
      const value = req.body[field];
      if (value === undefined) return;
      if (
        mergedObjects.includes(field) &&
        value &&
        typeof value === 'object' &&
        !Array.isArray(value)
      ) {
        for (const [key, subValue] of Object.entries(value)) {
          if (field === 'inventory' && key === 'reserved') continue; // server-managed
          listing.set(`${field}.${key}`, subValue);
        }
      } else {
        listing[field] = value;
      }
    });

    // Restocking a sold-out listing puts it back on sale (unless the vendor set a status)
    if (
      listing.status === 'sold_out' &&
      req.body.status === undefined &&
      req.body.inventory?.quantity !== undefined &&
      listing.inventory.quantity > 0
    ) {
      listing.status = 'active';
    }

    await listing.save();

    // Back on offer after being out: tell everyone who asked to be notified (never blocks the edit).
    if (!wasOnOffer && listing.isAvailable()) notifyBackInStock(listing._id);

    res.json(listing);
  } catch (error) {
    const friendly = friendlyDbError(error);
    if (friendly) return res.status(friendly.status).json({ message: friendly.message });
    logger.error({ err: error }, 'Listing error');
    res.status(500).json({
      message: process.env.NODE_ENV === 'production' ? 'Internal server error' : error.message,
    });
  }
};

/**
 * @desc    Delete listing
 * @route   DELETE /api/listings/:id
 * @access  Private (business owner or admin)
 */
const deleteListing = async (req, res) => {
  try {
    const listing = await Listing.findById(req.params.id).populate('business');

    if (!listing) {
      return res.status(404).json({ message: 'Listing not found' });
    }

    // Check ownership
    if (listing.business?.owner?.toString() !== req.user._id.toString() && !isAdminUser(req.user)) {
      return res.status(403).json({ message: 'Not authorized to delete this listing' });
    }

    await listing.deleteOne();

    // Update business stats
    const business = listing.business ? await Business.findById(listing.business._id) : null;
    if (business && business.stats.totalListings > 0) {
      business.stats.totalListings -= 1;
      await business.save();
    }

    res.json({ message: 'Listing deleted successfully' });
  } catch (error) {
    const friendly = friendlyDbError(error);
    if (friendly) return res.status(friendly.status).json({ message: friendly.message });
    logger.error({ err: error }, 'Listing error');
    res.status(500).json({
      message: process.env.NODE_ENV === 'production' ? 'Internal server error' : error.message,
    });
  }
};

/**
 * @desc    Upload listing photos
 * @route   POST /api/listings/:id/photos
 * @access  Private (business owner or admin)
 */
const uploadPhotos = async (req, res) => {
  try {
    if (!req.files || req.files.length === 0) {
      return res.status(400).json({ message: 'Please upload at least one image' });
    }

    const listing = await Listing.findById(req.params.id).populate('business');

    if (!listing) {
      return res.status(404).json({ message: 'Listing not found' });
    }

    // Check ownership
    if (listing.business.owner.toString() !== req.user._id.toString() && !isAdminUser(req.user)) {
      return res.status(403).json({ message: 'Not authorized' });
    }

    // Upload to Cloudinary
    const photoUrls = await uploadMultipleToCloudinary(req.files, 'chopnow/listings');

    listing.images.push(...photoUrls);
    await listing.save();

    res.json({
      message: 'Photos uploaded successfully',
      images: listing.images,
    });
  } catch (error) {
    const friendly = friendlyDbError(error);
    if (friendly) return res.status(friendly.status).json({ message: friendly.message });
    logger.error({ err: error }, 'Listing error');
    res.status(500).json({
      message: process.env.NODE_ENV === 'production' ? 'Internal server error' : error.message,
    });
  }
};

/**
 * @desc    Get listings by business
 * @route   GET /api/listings/business/:businessId
 * @access  Public
 */
const getListingsByBusiness = async (req, res) => {
  try {
    const status = typeof req.query.status === 'string' ? req.query.status : undefined;
    const page = Math.max(parseInt(req.query.page) || 1, 1);
    const limit = Math.min(parseInt(req.query.limit) || 20, 500);
    const skip = (page - 1) * limit;

    const query = { business: { $eq: String(req.params.businessId) } };

    // The shop's owner (and an admin) see every listing; everyone else only live ones.
    if (await canSeeUnpublished(req, req.params.businessId)) {
      if (status && status !== 'all') query.status = { $eq: String(status) };
    } else {
      query.status = publicStatusFilter(status);
    }

    const [listings, total] = await Promise.all([
      Listing.find(query).sort({ createdAt: -1 }).skip(skip).limit(limit).lean(),
      Listing.countDocuments(query),
    ]);

    res.json({
      listings,
      currentPage: page,
      totalPages: Math.ceil(total / limit),
      total,
    });
  } catch (error) {
    const friendly = friendlyDbError(error);
    if (friendly) return res.status(friendly.status).json({ message: friendly.message });
    logger.error({ err: error }, 'Listing error');
    res.status(500).json({
      message: process.env.NODE_ENV === 'production' ? 'Internal server error' : error.message,
    });
  }
};

module.exports = {
  createListing,
  getListings,
  getNearbyListings,
  getListingById,
  updateListing,
  deleteListing,
  uploadPhotos,
  getListingsByBusiness,
  getTrendingSearches,
};
