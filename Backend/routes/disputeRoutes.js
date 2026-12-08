const express = require('express');
const { guardIdParams } = require('../middleware/validateParams');

const router = guardIdParams(express.Router());
const {
  uploadEvidence,
  createDispute,
  getMyDisputes,
  getBusinessDisputes,
  getAdminDisputes,
  getDisputeById,
  resendShopEmail,
  resolveDispute,
  getDisputeStats,
  getRefundRequests,
  updateRefundRequest,
} = require('../controllers/disputeController');
const { protect, authorize } = require('../middleware/auth');
const { requireVerifiedEmail } = require('../middleware/requireVerifiedEmail');
const { validateCreateDispute } = require('../middleware/validation');
const upload = require('../middleware/upload');

// Up to 3 photos, 5 MB each; a problem with the files is the customer's to fix, so it is a 400.
const evidencePhotos = (req, res, next) =>
  upload.array('photos', 3)(req, res, (err) => {
    if (!err) return next();
    const message =
      err.code === 'LIMIT_UNEXPECTED_FILE'
        ? 'You can add up to 3 photos'
        : err.code === 'LIMIT_FILE_SIZE'
          ? 'Each photo must be under 5 MB'
          : err.message;
    res.status(err.statusCode || 400).json({ message });
  });

router.post('/', protect, requireVerifiedEmail, validateCreateDispute, createDispute);
router.post('/evidence', protect, requireVerifiedEmail, evidencePhotos, uploadEvidence);
router.get('/me', protect, getMyDisputes);
router.get('/stats', protect, authorize('admin'), getDisputeStats);
router.get('/business', protect, authorize('admin', 'business_owner'), getBusinessDisputes);
router.get('/admin', protect, authorize('admin'), getAdminDisputes);
// Must come before /:id, or 'refund-requests' would be parsed as a dispute id.
router.get('/refund-requests', protect, authorize('admin'), getRefundRequests);
router.patch('/refund-requests/:id', protect, authorize('admin'), updateRefundRequest);
router.post(
  '/:id/resend-shop-email',
  protect,
  authorize('admin', 'business_owner'),
  resendShopEmail
);
router.get('/:id', protect, getDisputeById);
router.patch('/:id/resolve', protect, authorize('admin'), resolveDispute);

module.exports = router;
