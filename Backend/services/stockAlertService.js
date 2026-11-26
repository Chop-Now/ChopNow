/**
 * "Notify me when available".
 *
 * subscribe / unsubscribe / isSubscribed are what the person does. notifyBackInStock
 * is called wherever a listing can come back (a shop restocks it, an order is
 * cancelled and its items go back on the shelf): if the listing is really on
 * offer again, everyone waiting for it is told once and their alerts are removed.
 */
const Listing = require('../models/Listing');
const StockAlert = require('../models/StockAlert');
const Notification = require('../models/Notification');
const logger = require('../utils/logger');

const isOnOffer = (listing, now = new Date()) =>
  !!listing &&
  listing.status === 'active' &&
  (listing.inventory?.quantity || 0) > 0 &&
  (!listing.timeWindow?.availableUntil || listing.timeWindow.availableUntil > now);

async function subscribe(userId, listingId) {
  await StockAlert.updateOne(
    { user: userId, listing: listingId },
    { $setOnInsert: { user: userId, listing: listingId } },
    { upsert: true }
  );
}

async function unsubscribe(userId, listingId) {
  await StockAlert.deleteOne({ user: userId, listing: listingId });
}

async function isSubscribed(userId, listingId) {
  return !!(await StockAlert.exists({ user: userId, listing: listingId }));
}

/**
 * Tells everyone waiting for [listingId] that it is available again.
 * Never throws: a failed alert must not break the stock change that caused it.
 * @returns {Promise<number>} how many people were told
 */
async function notifyBackInStock(listingId, now = new Date()) {
  try {
    const listing = await Listing.findById(listingId).populate('business', 'name').lean();
    if (!isOnOffer(listing, now)) return 0;

    const alerts = await StockAlert.find({ listing: listing._id }).lean();
    let told = 0;
    for (const alert of alerts) {
      // Remove first: if two stock changes race, a person is still told only once.
      const removed = await StockAlert.findOneAndDelete({ _id: alert._id });
      if (!removed) continue;
      await Notification.createNotification({
        user: alert.user,
        title: 'Back on offer',
        message: `${listing.title}${listing.business?.name ? ` from ${listing.business.name}` : ''} is available again.`,
        type: 'listing_back_in_stock',
        relatedListing: listing._id,
        relatedBusiness: listing.business?._id,
        link: `/listings/${listing._id}`,
        metadata: {
          listingTitle: listing.title,
          businessName: listing.business?.name,
          actionLabel: 'View deal',
        },
      });
      told += 1;
    }
    return told;
  } catch (err) {
    logger.warn({ err, listingId: String(listingId) }, 'Back-in-stock alerts failed');
    return 0;
  }
}

module.exports = { subscribe, unsubscribe, isSubscribed, notifyBackInStock, isOnOffer };
