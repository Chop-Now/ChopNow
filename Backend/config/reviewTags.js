/**
 * What a customer can highlight when they review an order, besides the stars and
 * the comment. Kept as ids (stored on the review) with the words the apps show.
 */
const REVIEW_TAGS = [
  { id: 'fresh_delicious', label: 'Fresh & Delicious' },
  { id: 'fast_delivery', label: 'Fast Delivery' },
  { id: 'great_packaging', label: 'Great Packaging' },
  { id: 'great_value', label: 'Great Value' },
];

const MAX_REVIEW_TAGS = 4;
const REVIEW_TAG_IDS = REVIEW_TAGS.map((t) => t.id);

module.exports = { REVIEW_TAGS, REVIEW_TAG_IDS, MAX_REVIEW_TAGS };
