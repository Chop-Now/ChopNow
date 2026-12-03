const Listing = require('../models/Listing');
const logger = require('../utils/logger');
const { subscribe, unsubscribe, isSubscribed } = require('../services/stockAlertService');

const fail = (res, error) => {
  logger.error({ err: error }, 'Stock alert error');
  res.status(500).json({
    message: process.env.NODE_ENV === 'production' ? 'Internal server error' : error.message,
  });
};

/**
 * @desc    Is the signed-in person waiting for this listing to come back?
 * @route   GET /api/listings/:id/notify-me
 * @access  Private
 */
const getNotifyMe = async (req, res) => {
  try {
    res.json({ subscribed: await isSubscribed(req.user._id, req.params.id) });
  } catch (error) {
    fail(res, error);
  }
};

/**
 * @desc    Tell me when this listing is available again
 * @route   POST /api/listings/:id/notify-me
 * @access  Private
 */
const addNotifyMe = async (req, res) => {
  try {
    const listing = await Listing.findById(req.params.id).select('status inventory timeWindow');
    if (!listing || listing.status === 'deleted') {
      return res.status(404).json({ message: 'Listing not found' });
    }
    // A deal whose pickup window has ended is not coming back.
    if (listing.timeWindow?.availableUntil && listing.timeWindow.availableUntil <= new Date()) {
      return res.status(409).json({ message: 'This deal has ended.' });
    }
    // Nothing to wait for if it can be bought right now.
    if (listing.isAvailable()) {
      return res
        .status(409)
        .json({ message: 'This deal is available now, so there is nothing to wait for.' });
    }
    await subscribe(req.user._id, listing._id);
    res.status(201).json({ subscribed: true });
  } catch (error) {
    fail(res, error);
  }
};

/**
 * @desc    Stop waiting for this listing
 * @route   DELETE /api/listings/:id/notify-me
 * @access  Private
 */
const removeNotifyMe = async (req, res) => {
  try {
    await unsubscribe(req.user._id, req.params.id);
    res.json({ subscribed: false });
  } catch (error) {
    fail(res, error);
  }
};

module.exports = { getNotifyMe, addNotifyMe, removeNotifyMe };
