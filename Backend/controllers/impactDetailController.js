const logger = require('../utils/logger');
const { badgesFor } = require('../services/impactBadgeService');
const { impactSeries } = require('../services/impactSeriesService');

const RANGES = ['week', 'month', 'year'];

const fail = (res, error, label) => {
  logger.error({ err: error }, label);
  res.status(500).json({
    message: process.env.NODE_ENV === 'production' ? 'Internal server error' : error.message,
  });
};

/**
 * @desc    The person's impact over time: the last 7 days, 12 months, or every year
 * @route   GET /api/analytics/impact/series?range=week|month|year
 * @access  Private
 */
const getImpactSeries = async (req, res) => {
  try {
    const range = req.query.range || 'month';
    if (!RANGES.includes(range)) {
      return res.status(400).json({ message: 'range must be week, month or year' });
    }
    res.json({ ...(await impactSeries(req.user._id, range)), estimated: true });
  } catch (error) {
    fail(res, error, 'Impact series error');
  }
};

/**
 * @desc    The person's impact badges, with progress and the day each was earned
 * @route   GET /api/analytics/impact/badges
 * @access  Private
 */
const getMyBadges = async (req, res) => {
  try {
    res.json({ badges: await badgesFor(req.user._id) });
  } catch (error) {
    fail(res, error, 'Impact badges error');
  }
};

module.exports = { getImpactSeries, getMyBadges };
