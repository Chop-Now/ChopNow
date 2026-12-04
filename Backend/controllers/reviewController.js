const Review = require('../models/Review');
const Order = require('../models/Order');
const Business = require('../models/Business');
const logger = require('../utils/logger');
const Notification = require('../models/Notification');
const _User = require('../models/User');
const AuditLog = require('../models/AuditLog');
const { REVIEW_TAGS } = require('../config/reviewTags');
const {
  buildAdminReviewQuery,
  MODERATION_STATUSES,
  parsePaging,
  publicCustomer,
} = require('../utils/reviewAdmin');

const isAdmin = (user) => Array.isArray(user?.roles) && user.roles.includes('admin');

const serverError = (res, error) => {
  logger.error({ err: error }, 'Review error');
  if (error?.name === 'ValidationError') {
    const first = Object.values(error.errors || {})[0];
    return res.status(400).json({ message: first?.message || 'Invalid review' });
  }
  return res.status(500).json({
    message: process.env.NODE_ENV === 'production' ? 'Internal server error' : error.message,
  });
};

/**
 * @desc    Create a review
 * @route   POST /api/reviews
 * @access  Private (consumer)
 */
const createReview = async (req, res) => {
  try {
    const { order, rating, comment, tags } = req.body;

    // Validation
    if (!order || !rating) {
      return res.status(400).json({ message: 'Please provide order and rating' });
    }

    // Verify order exists and belongs to user
    const orderDoc = await Order.findById(order);
    if (!orderDoc) {
      return res.status(404).json({ message: 'Order not found' });
    }

    if (orderDoc.customer.toString() !== req.user._id.toString()) {
      return res.status(403).json({ message: 'Not authorized to review this order' });
    }

    // Check if order is completed
    if (orderDoc.status !== 'completed') {
      return res.status(400).json({ message: 'Order must be completed before reviewing' });
    }

    // Check if review already exists
    const existingReview = await Review.findOne({ order });
    if (existingReview) {
      return res.status(400).json({ message: 'Review already exists for this order' });
    }

    // The reviewed business always comes from the order itself - a client-
    // supplied `business` was previously trusted, letting a buyer attach a
    // review to any business, not the one they actually bought from.
    const business = orderDoc.business;

    const review = await Review.create({
      order,
      customer: req.user._id,
      business,
      rating,
      comment,
      // Each highlight once (the validator has already checked they are known)
      ...(Array.isArray(tags) && tags.length ? { tags: [...new Set(tags)] } : {}),
    });

    // Notify business owner of new review with rich metadata
    const businessDoc = await Business.findById(business).populate('owner');
    if (businessDoc && businessDoc.owner) {
      const customerName =
        `${req.user.firstName || ''} ${req.user.lastName || ''}`.trim() || 'A customer';
      await Notification.createNotification({
        user: businessDoc.owner._id,
        title: 'New Review Received',
        message: `${customerName} left a ${rating}-star review`,
        type: 'new_review',
        relatedBusiness: business,
        relatedOrder: order,
        link: '/dashboard',
        metadata: {
          orderNumber: orderDoc.orderNumber,
          customerName,
          reviewRating: rating,
          reviewText: comment,
          businessName: businessDoc.name,
          actionLabel: 'View & Respond',
          actionUrl: '/dashboard',
        },
      });
    }

    res.status(201).json(review);
  } catch (error) {
    // Two taps at once: the unique index on `order` stops the second review.
    if (error?.code === 11000) {
      return res.status(400).json({ message: 'Review already exists for this order' });
    }
    serverError(res, error);
  }
};

/**
 * @desc    Get reviews for a business
 * @route   GET /api/reviews/business/:businessId
 * @access  Public
 */
const getBusinessReviews = async (req, res) => {
  try {
    const { page, limit, skip } = parsePaging(req.query, { defaultLimit: 10, maxLimit: 200 });

    // Public: only reviews an admin has not hidden, and never a client-chosen status.
    const query = { business: req.params.businessId, status: 'active' };

    const reviews = await Review.find(query)
      .populate('customer', 'firstName lastName avatar')
      .populate('order', 'orderNumber')
      .skip(skip)
      .limit(limit)
      .sort({ createdAt: -1 })
      .lean();

    // The shop and its customers see a first name and a last initial, not a full name.
    for (const r of reviews) r.customer = publicCustomer(r.customer);

    const total = await Review.countDocuments(query);

    res.json({
      reviews,
      currentPage: page,
      totalPages: Math.ceil(total / limit),
      total,
    });
  } catch (error) {
    serverError(res, error);
  }
};

/**
 * @desc    Get review by ID
 * @route   GET /api/reviews/:id
 * @access  Public
 */
const getReviewById = async (req, res) => {
  try {
    const review = await Review.findById(req.params.id)
      .populate('customer', 'firstName lastName avatar')
      .populate('business', 'name type')
      .populate('order', 'orderNumber')
      .lean();

    if (!review || review.status === 'hidden') {
      return res.status(404).json({ message: 'Review not found' });
    }

    review.customer = publicCustomer(review.customer);
    res.json(review);
  } catch (error) {
    serverError(res, error);
  }
};

/**
 * @desc    Update review
 * @route   PUT /api/reviews/:id
 * @access  Private (review author)
 */
const updateReview = async (req, res) => {
  try {
    const review = await Review.findById(req.params.id);

    if (!review) {
      return res.status(404).json({ message: 'Review not found' });
    }

    // Check authorization
    if (review.customer.toString() !== req.user._id.toString()) {
      return res.status(403).json({ message: 'Not authorized to update this review' });
    }

    if (req.body.rating) review.rating = req.body.rating;
    if (req.body.comment !== undefined) review.comment = req.body.comment;

    await review.save();

    res.json(review);
  } catch (error) {
    serverError(res, error);
  }
};

/**
 * @desc    Delete review
 * @route   DELETE /api/reviews/:id
 * @access  Private (review author or admin)
 */
const deleteReview = async (req, res) => {
  try {
    const review = await Review.findById(req.params.id);

    if (!review) {
      return res.status(404).json({ message: 'Review not found' });
    }

    const byAdmin = isAdmin(req.user);
    if (review.customer.toString() !== req.user._id.toString() && !byAdmin) {
      return res.status(403).json({ message: 'Not authorized to delete this review' });
    }

    await review.deleteOne();

    if (byAdmin && review.customer.toString() !== req.user._id.toString()) {
      await AuditLog.create({
        action: 'delete_review',
        actor: req.user._id,
        targetUser: review.customer,
        targetReview: review._id,
        note: String(req.body?.reason || '').slice(0, 300) || undefined,
      }).catch((e) => logger.error({ err: e }, 'Audit log failed'));
    }

    res.json({ message: 'Review deleted successfully' });
  } catch (error) {
    serverError(res, error);
  }
};

/**
 * @desc    Add business response to review
 * @route   POST /api/reviews/:id/response
 * @access  Private (business owner)
 */
const addBusinessResponse = async (req, res) => {
  try {
    // Accept either 'comment' or 'response' field for backward compatibility
    const raw = req.body.comment || req.body.response;
    const comment = typeof raw === 'string' ? raw.trim() : '';

    if (!comment) {
      return res.status(400).json({ message: 'Please provide a response comment' });
    }
    if (comment.length > 500) {
      return res.status(400).json({ message: 'Response cannot exceed 500 characters' });
    }

    const review = await Review.findById(req.params.id);

    if (!review) {
      return res.status(404).json({ message: 'Review not found' });
    }

    // Check authorization - must be the owner of the reviewed business
    const businessDoc = await Business.findById(review.business);
    if (!businessDoc) {
      return res.status(404).json({ message: 'Business not found' });
    }
    if (businessDoc.owner.toString() !== req.user._id.toString() && !isAdmin(req.user)) {
      return res.status(403).json({ message: 'Not authorized to respond to this review' });
    }

    await review.addBusinessResponse(comment);

    // Notify the customer that business responded to their review
    await Notification.createNotification({
      user: review.customer,
      title: 'Business Responded to Your Review',
      message: `${businessDoc.name} responded to your review`,
      type: 'review_response',
      relatedBusiness: review.business,
      relatedOrder: review.order,
      link: '/my-orders',
      metadata: {
        businessName: businessDoc.name,
        businessLogo: businessDoc.media?.logo,
        reviewRating: review.rating,
        reviewText: comment,
        actionLabel: 'View Response',
        actionUrl: '/my-orders',
      },
    });

    res.json(review);
  } catch (error) {
    serverError(res, error);
  }
};

/**
 * @desc    Get my reviews
 * @route   GET /api/reviews/my/list
 * @access  Private
 */
const getMyReviews = async (req, res) => {
  try {
    const reviews = await Review.find({ customer: req.user._id })
      .populate('business', 'name type media')
      .populate('order', 'orderNumber')
      .sort({ createdAt: -1 })
      .lean();

    res.json(reviews);
  } catch (error) {
    serverError(res, error);
  }
};

/**
 * @desc    Every review on the platform, for moderation
 * @route   GET /api/reviews/admin/list
 * @access  Private (admin)
 * Query: status=active|hidden, rating=1-5|low, business, q, replied=yes|no, page, limit
 */
const getAdminReviews = async (req, res) => {
  try {
    const { page, limit, skip } = parsePaging(req.query, { defaultLimit: 20, maxLimit: 100 });
    const filter = buildAdminReviewQuery(req.query);

    const [reviews, total, hidden, lowRated, unanswered] = await Promise.all([
      Review.find(filter)
        .populate('customer', 'firstName lastName email avatar')
        .populate('business', 'name type')
        .populate('order', 'orderNumber')
        .sort({ createdAt: -1 })
        .skip(skip)
        .limit(limit)
        .lean(),
      Review.countDocuments(filter),
      Review.countDocuments({ status: 'hidden' }),
      Review.countDocuments({ status: 'active', rating: { $lte: 2 } }),
      Review.countDocuments(buildAdminReviewQuery({ status: 'active', replied: 'no' })),
    ]);

    res.json({
      reviews,
      currentPage: page,
      totalPages: Math.ceil(total / limit),
      total,
      counts: { hidden, lowRated, unanswered },
    });
  } catch (error) {
    serverError(res, error);
  }
};

/**
 * @desc    Hide a review from the public (and from the shop's rating), or restore it
 * @route   PATCH /api/reviews/:id/moderate
 * @access  Private (admin)
 * Body: { status: 'hidden' | 'active', reason? }
 */
const moderateReview = async (req, res) => {
  try {
    const { status, reason } = req.body || {};
    if (!MODERATION_STATUSES.includes(status)) {
      return res.status(400).json({ message: "status must be 'hidden' or 'active'" });
    }

    const review = await Review.findById(req.params.id);
    if (!review) {
      return res.status(404).json({ message: 'Review not found' });
    }

    if (review.status !== status) {
      review.status = status;
      // save() (not an update query) so the shop's average and count are recalculated
      await review.save();

      await AuditLog.create({
        action: status === 'hidden' ? 'hide_review' : 'unhide_review',
        actor: req.user._id,
        targetUser: review.customer,
        targetReview: review._id,
        note: typeof reason === 'string' ? reason.trim().slice(0, 300) || undefined : undefined,
      }).catch((e) => logger.error({ err: e }, 'Audit log failed'));
    }

    res.json({ _id: review._id, status: review.status });
  } catch (error) {
    serverError(res, error);
  }
};

/**
 * @desc    The highlights a customer can pick when reviewing an order
 * @route   GET /api/reviews/tags
 * @access  Public
 */
const getReviewTags = (req, res) => {
  res.json({ tags: REVIEW_TAGS });
};

module.exports = {
  getReviewTags,
  createReview,
  getBusinessReviews,
  getReviewById,
  updateReview,
  deleteReview,
  addBusinessResponse,
  getMyReviews,
  getAdminReviews,
  moderateReview,
};
