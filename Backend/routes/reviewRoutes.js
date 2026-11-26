const express = require('express');
const { guardIdParams } = require('../middleware/validateParams');

const router = guardIdParams(express.Router());
const {
  getReviewTags,
  createReview,
  getBusinessReviews,
  getReviewById,
  updateReview,
  deleteReview,
  addBusinessResponse,
  getMyReviews,
} = require('../controllers/reviewController');
const { protect, authorize } = require('../middleware/auth');
const { requireVerifiedEmail } = require('../middleware/requireVerifiedEmail');
const { validateCreateReview } = require('../middleware/validation');
const { checkReviewsEnabled } = require('../middleware/platformSettings');

// Protected routes (specific routes first)
router.get('/my/list', protect, getMyReviews);
router.post(
  '/',
  protect,
  authorize('consumer'),
  requireVerifiedEmail,
  checkReviewsEnabled,
  validateCreateReview,
  createReview
);

// Public routes
router.get('/tags', getReviewTags);
router.get('/business/:businessId', getBusinessReviews);
router.get('/:id', getReviewById);
router.put('/:id', protect, updateReview);
router.delete('/:id', protect, deleteReview);

// Business owner routes
router.post('/:id/response', protect, authorize('business_owner', 'admin'), addBusinessResponse);

module.exports = router;
