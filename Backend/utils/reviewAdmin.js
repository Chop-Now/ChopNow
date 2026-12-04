/**
 * Pure helpers for reviews (no database): the admin list filter, paging, and
 * the public-safe customer name. Kept apart from the controller so they can be
 * unit tested without MongoDB.
 */
const mongoose = require('mongoose');

const MODERATION_STATUSES = ['active', 'hidden'];

const escapeRegex = (s) => String(s).replace(/[.*+?^${}()|[\]\\]/g, '\\$&');

/**
 * The Mongo filter for the admin review list.
 *  - status: 'active' | 'hidden' | 'all' (default 'all')
 *  - rating: 1-5, or 'low' for 1-2 stars (the ones worth a look)
 *  - business: a business id
 *  - q: text found in the review or the shop's reply
 *  - replied: 'yes' | 'no'
 * Anything unrecognised is ignored rather than trusted.
 */
function buildAdminReviewQuery({ status, rating, business, q, replied } = {}) {
  const filter = {};
  if (MODERATION_STATUSES.includes(status)) filter.status = status;

  if (rating === 'low') {
    filter.rating = { $lte: 2 };
  } else {
    const n = Number(rating);
    if (Number.isInteger(n) && n >= 1 && n <= 5) filter.rating = n;
  }

  if (business && mongoose.Types.ObjectId.isValid(String(business))) {
    filter.business = String(business);
  }

  const and = [];

  const text = typeof q === 'string' ? q.trim().slice(0, 100) : '';
  if (text) {
    const re = new RegExp(escapeRegex(text), 'i');
    and.push({ $or: [{ comment: re }, { 'businessResponse.comment': re }] });
  }

  if (replied === 'yes') {
    and.push({ 'businessResponse.comment': { $exists: true, $ne: '' } });
  }
  if (replied === 'no') {
    and.push({
      $or: [{ 'businessResponse.comment': { $exists: false } }, { 'businessResponse.comment': '' }],
    });
  }

  if (and.length) filter.$and = and;
  return filter;
}

/** page/limit from a query string, with sane bounds. */
function parsePaging(query = {}, { defaultLimit = 20, maxLimit = 100 } = {}) {
  const page = Math.max(parseInt(query.page, 10) || 1, 1);
  const limit = Math.min(Math.max(parseInt(query.limit, 10) || defaultLimit, 1), maxLimit);
  return { page, limit, skip: (page - 1) * limit };
}

/**
 * "Jean K." - what the public sees. A first name and the initial of the last
 * one is enough for a review; the full surname is not public information.
 */
function publicCustomer(customer) {
  if (!customer) return { firstName: 'A customer', lastName: '' };
  const first = String(customer.firstName || '').trim();
  const last = String(customer.lastName || '').trim();
  return {
    _id: customer._id,
    avatar: customer.avatar,
    firstName: first || 'A customer',
    lastName: last ? `${last[0].toUpperCase()}.` : '',
  };
}

module.exports = {
  MODERATION_STATUSES,
  escapeRegex,
  buildAdminReviewQuery,
  parsePaging,
  publicCustomer,
};
