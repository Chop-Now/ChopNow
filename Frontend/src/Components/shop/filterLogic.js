/**
 * Shop filters: the chip row (ShopFilters.jsx) edits one `filters` object and
 * Products.jsx applies it with applyShopFilters. Everything here filters on
 * data the listings feed really has (price, rating, accepting orders, the
 * pickup window).
 */

export const SORT_OPTIONS = [
  'Distance (Nearest First)',
  'Price: Low to High',
  'Price: High to Low',
  'Date Posted',
  'A to Z',
  'Vendor Rating',
];

export const DEFAULT_FILTERS = {
  sortBy: SORT_OPTIONS[0],
  price: null, // [min, max] in RWF, or null for no price filter
  openNow: false,
  minRating: 0,
  endingSoon: false,
};

// "Ending soon": the pickup window closes within this long.
export const ENDING_SOON_MS = 2 * 60 * 60 * 1000;

const time = (v) => (v ? new Date(v).getTime() : NaN);

/** True when the shop takes orders and the listing's pickup window is open now. */
export const isOpenNow = (p, now = Date.now()) => {
  if (p?.acceptingOrders === false) return false;
  const from = time(p?.pickupFrom);
  const to = time(p?.pickupTo);
  if (!Number.isNaN(from) && now < from) return false;
  if (!Number.isNaN(to) && now > to) return false;
  return true;
};

export const isEndingSoon = (p, now = Date.now()) => {
  const to = time(p?.pickupTo);
  return !Number.isNaN(to) && to > now && to - now <= ENDING_SOON_MS;
};

export const applyShopFilters = (list, f, now = Date.now()) => {
  let out = list;
  if (f.price) {
    const [min, max] = f.price;
    out = out.filter((p) => (p?.offerPrice || 0) >= min && (p?.offerPrice || 0) <= max);
  }
  if (f.openNow) out = out.filter((p) => isOpenNow(p, now));
  if (f.minRating > 0) out = out.filter((p) => (p?.rating || 0) >= f.minRating);
  if (f.endingSoon) out = out.filter((p) => isEndingSoon(p, now));
  return out;
};

/**
 * Price slider bounds: RWF 0 up to the dearest loaded listing, rounded up to
 * the next 1,000 and never below 5,000, so the slider always has room to move
 * (with one listing, min and max would otherwise be the same price).
 */
export const priceBounds = (products) => {
  const top = Math.max(0, ...(products || []).map((p) => p?.offerPrice || 0));
  return { min: 0, max: Math.max(Math.ceil(top / 1000) * 1000, 5000) };
};

export const activeFilterCount = (f) =>
  (f.price ? 1 : 0) + (f.openNow ? 1 : 0) + (f.minRating > 0 ? 1 : 0) + (f.endingSoon ? 1 : 0);
