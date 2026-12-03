const mongoose = require('mongoose');
const Schema = mongoose.Schema;

/**
 * How often a search term was used on a day, for "trending searches".
 *
 * Privacy: only the (cleaned) words are kept, with a count. Never who searched,
 * where from, or when within the day. Rows expire after 30 days.
 */
const searchTermSchema = new Schema({
  term: { type: String, required: true, maxlength: 40 },
  // Midnight UTC of the day.
  day: { type: Date, required: true },
  count: { type: Number, default: 0 },
});

searchTermSchema.index({ term: 1, day: 1 }, { unique: true });
searchTermSchema.index({ day: 1 }, { expireAfterSeconds: 60 * 60 * 24 * 30 });

module.exports = mongoose.model('SearchTerm', searchTermSchema);
