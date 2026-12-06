/**
 * Which listings a caller may see.
 *
 * Customers (and anyone not signed in) only ever see live deals: "active" ones, and "sold_out"
 * ones so a shop page can still show what just ran out. A shop's drafts, paused ("inactive"),
 * expired and deleted listings are for that shop's owner and for admins - they were never
 * published to the public, and used to be readable by passing ?status=all.
 */
const mongoose = require('mongoose');
const Business = require('../models/Business');
const { isAdminUser } = require('./roles');

const PUBLIC_STATUSES = ['active', 'sold_out'];

/** True for an admin, or for the signed-in owner of `businessId`. */
async function canSeeUnpublished(req, businessId) {
  if (!req.user) return false;
  if (isAdminUser(req.user)) return true;
  const id =
    businessId && typeof businessId === 'object' ? businessId._id || businessId : businessId;
  if (!id || !mongoose.isValidObjectId(id)) return false;
  return Boolean(await Business.exists({ _id: id, owner: req.user._id }));
}

/**
 * The status filter a public caller gets for what they asked for: the status itself when it is
 * a public one, nothing at all when it is not, and every public status when they named none
 * (or asked for "all").
 */
function publicStatusFilter(requested) {
  const wanted =
    typeof requested === 'string' && requested && requested !== 'all' ? requested : null;
  if (!wanted) return { $in: PUBLIC_STATUSES };
  return PUBLIC_STATUSES.includes(wanted) ? wanted : { $in: [] };
}

module.exports = { PUBLIC_STATUSES, canSeeUnpublished, publicStatusFilter };
