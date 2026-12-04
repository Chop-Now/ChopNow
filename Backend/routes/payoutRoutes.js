const express = require('express');
const { guardIdParams } = require('../middleware/validateParams');

const router = guardIdParams(express.Router());
const {
  requestPayout,
  getMyPayouts,
  getLedger,
  getAdminPayouts,
  updatePayoutStatus,
} = require('../controllers/payoutController');
const { protect, authorize } = require('../middleware/auth');
const { requireVerifiedEmail } = require('../middleware/requireVerifiedEmail');
const { singleFlight } = require('../middleware/singleFlight');
const { validatePayoutRequest, validatePayoutStatus } = require('../middleware/validation');

router.post(
  '/request',
  protect,
  authorize('business_owner', 'rider'),
  requireVerifiedEmail,
  singleFlight('request-payout'),
  validatePayoutRequest,
  requestPayout
);
router.get('/me', protect, authorize('business_owner', 'rider'), getMyPayouts);
// Balance history: payees see their own; admins pass ?business= or ?user=.
router.get('/ledger', protect, authorize('business_owner', 'rider', 'admin'), getLedger);
router.get('/admin', protect, authorize('admin'), getAdminPayouts);
router.patch('/:id/status', protect, authorize('admin'), validatePayoutStatus, updatePayoutStatus);

module.exports = router;
