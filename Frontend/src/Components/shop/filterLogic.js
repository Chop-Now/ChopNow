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

/**
 * The deals the shop shows: in stock, in the category (if any), matching the search
 * (deal or shop name) and the filters. Shared by the grid (Products.jsx) and the
 * phone filter panel's "Show N deals" button, so the two always agree.
 */
export const visibleDeals = (products, { category, searchQuery, filters }, getCategoryBackend) => {
  if (!Array.isArray(products)) return [];
  let out = products.filter((p) => p?.inStock);
  if (category && category.toLowerCase() !== 'all') {
    const wanted = getCategoryBackend(category);
    out = out.filter((p) => getCategoryBackend(p?.category) === wanted);
  }
  if (searchQuery) {
    const q = searchQuery.toLowerCase();
    out = out.filter(
      (p) => p?.name?.toLowerCase()?.includes(q) || p?.vendor?.toLowerCase()?.includes(q)
    );
  }
  return applyShopFilters(out, filters);
};

/** A sorted copy of [list] for one of SORT_OPTIONS. */
export const sortDeals = (list, sortBy) => {
  const out = [...list];
  if (sortBy === 'Distance (Nearest First)') {
    // Deals without a known distance (no location permission, or no shop location) go last.
    return out.sort((a, b) => {
      if (a?.distance == null && b?.distance == null) return 0;
      if (a?.distance == null) return 1;
      if (b?.distance == null) return -1;
      return a.distance - b.distance;
    });
  }
  if (sortBy === 'Price: Low to High')
    return out.sort((a, b) => (a?.offerPrice || 0) - (b?.offerPrice || 0));
  if (sortBy === 'Price: High to Low')
    return out.sort((a, b) => (b?.offerPrice || 0) - (a?.offerPrice || 0));
  if (sortBy === 'Date Posted')
    return out.sort((a, b) => new Date(b?.createdAt || 0) - new Date(a?.createdAt || 0));
  if (sortBy === 'A to Z') return out.sort((a, b) => (a?.name || '').localeCompare(b?.name || ''));
  if (sortBy === 'Vendor Rating') return out.sort((a, b) => (b?.rating || 0) - (a?.rating || 0));
  return out;
};
