/**
 * Trending searches: which words people have searched for lately.
 *
 * A term is only shown once at least MIN_COUNT searches used it, so a single
 * unusual (or personal) search is never put in front of everyone.
 */
const SearchTerm = require('../models/SearchTerm');
const logger = require('../utils/logger');

const MIN_COUNT = 3;
const DAY_MS = 24 * 60 * 60 * 1000;

/** Lower-case, single spaces, 2-40 letters/numbers/spaces/&'- ; null if not worth keeping. */
function cleanTerm(raw) {
  if (typeof raw !== 'string') return null;
  const term = raw.normalize('NFKC').toLowerCase().replace(/\s+/g, ' ').trim();
  if (term.length < 2 || term.length > 40) return null;
  if (!/^[\p{L}\p{N} &'-]+$/u.test(term)) return null;
  // Looks like an email, phone number or similar: never keep it.
  if (/\d{6,}/.test(term.replace(/[ -]/g, ''))) return null;
  return term;
}

const startOfDay = (d) => new Date(Math.floor(d.getTime() / DAY_MS) * DAY_MS);

/** Counts one search. Never throws: logging a search must not break searching. */
async function recordSearch(raw, now = new Date()) {
  try {
    const term = cleanTerm(raw);
    if (!term) return;
    await SearchTerm.updateOne(
      { term, day: startOfDay(now) },
      { $inc: { count: 1 } },
      { upsert: true }
    );
  } catch (err) {
    logger.warn({ err }, 'Could not record a search term');
  }
}

/** The most-searched terms over the last [days] days, most popular first. */
async function trendingTerms({ limit = 8, days = 7, now = new Date() } = {}) {
  const since = new Date(startOfDay(now).getTime() - (days - 1) * DAY_MS);
  const rows = await SearchTerm.aggregate([
    { $match: { day: { $gte: since } } },
    { $group: { _id: '$term', count: { $sum: '$count' } } },
    { $match: { count: { $gte: MIN_COUNT } } },
    { $sort: { count: -1, _id: 1 } },
    { $limit: Math.min(Math.max(limit, 1), 20) },
  ]);
  return rows.map((r) => ({ term: r._id, count: r.count }));
}

module.exports = { cleanTerm, recordSearch, trendingTerms, MIN_COUNT };
