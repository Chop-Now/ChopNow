const express = require('express');
const { guardIdParams } = require('../middleware/validateParams');

const router = guardIdParams(express.Router());
const {
  getPlatformOverview,
  getBusinessOverview,
  getBusinessSalesSeries,
  getImpactLeaderboard,
  getMyImpact,
  getRecentActivity,
  getImpactMethodology,
  getUserActivity,
  getAdminStats,
  getAdminDeliveries,
  exportAdminDeliveries,
  getTestDataAudit,
  previewTestDataPurge,
  runTestDataPurge,
} = require('../controllers/analyticsController');
const { getImpactSeries, getMyBadges } = require('../controllers/impactDetailController');
const { getSiteStats, getLiveVisitors, getVisits } = require('../controllers/visitController');
const { protect, authorize } = require('../middleware/auth');
const { adminReadLimiter } = require('../middleware/routeLimits');

router.get('/platform/overview', protect, authorize('admin'), getPlatformOverview);
router.get('/platform/activity', protect, authorize('admin'), getRecentActivity);
router.get('/user-activity', protect, authorize('admin'), getUserActivity);
router.get('/admin/stats', protect, authorize('admin'), getAdminStats);
// Website traffic (website admin only): day-by-day stats, who is on the site now, visit history.
router.get('/admin/site-stats', adminReadLimiter, protect, authorize('admin'), getSiteStats);
router.get('/admin/live', adminReadLimiter, protect, authorize('admin'), getLiveVisitors);
router.get('/admin/visits', adminReadLimiter, protect, authorize('admin'), getVisits);
router.get('/admin/data-audit', protect, authorize('admin'), getTestDataAudit);
router.get('/admin/deliveries', protect, authorize('admin'), getAdminDeliveries);
router.get('/admin/deliveries.csv', protect, authorize('admin'), exportAdminDeliveries);
router.get('/admin/data-purge', protect, authorize('admin'), previewTestDataPurge);
router.post('/admin/data-purge', protect, authorize('admin'), runTestDataPurge);
router.get(
  '/business/overview',
  protect,
  authorize('admin', 'business_owner', 'manager'),
  getBusinessOverview
);
router.get(
  '/business/series',
  protect,
  authorize('admin', 'business_owner', 'manager'),
  getBusinessSalesSeries
);
router.get('/impact/my', protect, getMyImpact);
router.get('/impact/series', protect, getImpactSeries);
router.get('/impact/badges', protect, getMyBadges);
router.get('/impact/leaderboard', getImpactLeaderboard);
router.get('/impact/methodology', getImpactMethodology);

module.exports = router;
