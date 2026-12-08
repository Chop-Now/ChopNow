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
// Every route here is rate limited on the route itself (on top of the API-wide limit).
const { adminReadLimiter, analyticsLimiter } = require('../middleware/routeLimits');

router.get(
  '/platform/overview',
  adminReadLimiter,
  protect,
  authorize('admin'),
  getPlatformOverview
);
router.get('/platform/activity', adminReadLimiter, protect, authorize('admin'), getRecentActivity);
router.get('/user-activity', adminReadLimiter, protect, authorize('admin'), getUserActivity);
router.get('/admin/stats', adminReadLimiter, protect, authorize('admin'), getAdminStats);
// Website traffic (website admin only): day-by-day stats, who is on the site now, visit history.
router.get('/admin/site-stats', adminReadLimiter, protect, authorize('admin'), getSiteStats);
router.get('/admin/live', adminReadLimiter, protect, authorize('admin'), getLiveVisitors);
router.get('/admin/visits', adminReadLimiter, protect, authorize('admin'), getVisits);
router.get('/admin/data-audit', adminReadLimiter, protect, authorize('admin'), getTestDataAudit);
router.get('/admin/deliveries', adminReadLimiter, protect, authorize('admin'), getAdminDeliveries);
router.get(
  '/admin/deliveries.csv',
  adminReadLimiter,
  protect,
  authorize('admin'),
  exportAdminDeliveries
);
router.get(
  '/admin/data-purge',
  adminReadLimiter,
  protect,
  authorize('admin'),
  previewTestDataPurge
);
router.post('/admin/data-purge', adminReadLimiter, protect, authorize('admin'), runTestDataPurge);
router.get(
  '/business/overview',
  analyticsLimiter,
  protect,
  authorize('admin', 'business_owner', 'manager'),
  getBusinessOverview
);
router.get(
  '/business/series',
  analyticsLimiter,
  protect,
  authorize('admin', 'business_owner', 'manager'),
  getBusinessSalesSeries
);
router.get('/impact/my', analyticsLimiter, protect, getMyImpact);
router.get('/impact/series', analyticsLimiter, protect, getImpactSeries);
router.get('/impact/badges', analyticsLimiter, protect, getMyBadges);
router.get('/impact/leaderboard', analyticsLimiter, getImpactLeaderboard);
router.get('/impact/methodology', analyticsLimiter, getImpactMethodology);

module.exports = router;
