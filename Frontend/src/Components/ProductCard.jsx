import { Clock, Flame, Heart, MapPin, Minus, Plus, Store, TicketPercent } from 'lucide-react';
import React, { memo } from 'react';
import { useAppContext } from '../context/AppContext';
import { Link, useNavigate } from 'react-router-dom';
import toast from 'react-hot-toast';
import ExpiryCountdown from './ui/ExpiryCountdown';
import { optimizedImage, optimizedSrcSet } from '../utils/imageUrl';
import useSavedDeals from '../utils/useSavedDeals';

const PLACEHOLDER_IMAGE = '/placeholder-food.svg';
const rwf = (n) => `RWF ${Math.round(n || 0).toLocaleString()}`;
// "07:49 PM - 09:30 PM" -> "07:49–09:30 PM" (one AM/PM when both ends share it)
const compactWindow = (w) => {
  const [a, b] = String(w).split(' - ');
  if (!b) return w;
  const [ta, pa] = a.split(' ');
  const [tb, pb] = b.split(' ');
  return pa && pa === pb ? `${ta}–${tb} ${pb}` : `${a}–${b}`;
};

/**
 * A deal in the shop grid: a wide rounded photo (save heart, urgency badge,
 * Add pill, and a discount strip under it), then the name and one line of
 * facts: price, shop, pickup window, distance.
 */
const ProductCard = memo(({ product, priority = false }) => {
  const { addToCart, removeFromCart, cartItems, setSearchQuery, isAuthenticated, user } =
    useAppContext();
  const navigate = useNavigate();
  const { isSaved, toggle } = useSavedDeals(isAuthenticated ? user?._id : null);

  if (!product) return null;

  const price = product.price || 0;
  const offerPrice = product.offerPrice || price;
  const discountPercent = price > 0 ? Math.round(((price - offerPrice) / price) * 100) : 0;
  const inCart = cartItems[product._id] || 0;
  const live = product.status === 'active';
  const saved = isSaved(product._id);

  // Urgency signals: one badge, the most pressing first
  const qty = product.quantity || 0;
  const totalQty = product.totalQuantity || qty;
  const soldPercent = totalQty > 0 ? (product.soldCount || 0) / totalQty : 0;
  const endsSoon =
    product.availableUntil && new Date(product.availableUntil) - Date.now() < 12 * 60 * 60 * 1000;
  const urgency = !live
    ? null
    : endsSoon
      ? 'expiry'
      : qty > 0 && qty <= 3
        ? 'low'
        : soldPercent >= 0.5 && qty > 0
          ? 'fast'
          : null;

  const hasWindow = product.pickupTime && product.pickupTime !== 'Flexible';
  // Pickup window and distance, with a leading dot when they follow other facts.
  const whenWhere = (leadingDot) => (
    <>
      {hasWindow && (
        <>
          {leadingDot && <span aria-hidden="true">·</span>}
          <Clock className="h-3 w-3 shrink-0" aria-hidden="true" />
          <span className="shrink-0" aria-label={`Pickup ${product.pickupTime}`}>
            {compactWindow(product.pickupTime)}
          </span>
        </>
      )}
      {product.distance != null && (
        <>
          {(leadingDot || hasWindow) && <span aria-hidden="true">·</span>}
          <MapPin className="h-3 w-3 shrink-0" aria-hidden="true" />
          <span className="shrink-0">{product.distance} km</span>
        </>
      )}
    </>
  );

  const href = `/shop/${product.category?.toLowerCase() || 'all'}/${product._id}`;
  const open = () => {
    setSearchQuery('');
    navigate(href);
    window.scrollTo(0, 0);
  };

  const onHeart = async () => {
    if (!isAuthenticated) {
      navigate('/login');
      return;
    }
    try {
      const now = await toggle(product._id);
      toast.success(now ? 'Saved to your deals' : 'Removed from saved deals');
    } catch {
      toast.error('Could not update saved deals');
    }
  };

  return (
    <article
      aria-label={`${product.name || 'Product'}, ${rwf(offerPrice)}${discountPercent > 0 ? `, ${discountPercent}% off` : ''}`}
      // isolate: the heart / Add layers stay inside the card, under sticky bars
      className="group relative isolate w-full"
    >
      {/* ── Photo ── */}
      <div className="relative overflow-hidden rounded-2xl border border-moringa/10 bg-moringa/5">
        <div className="relative aspect-[4/3] overflow-hidden sm:aspect-[2/1]">
          <img
            className="h-full w-full object-cover transition-transform duration-300 group-hover:scale-105"
            src={optimizedImage(product.image?.[0], 640) || PLACEHOLDER_IMAGE}
            srcSet={optimizedSrcSet(product.image?.[0])}
            sizes="(min-width: 1280px) 25vw, (min-width: 640px) 50vw, 100vw"
            alt=""
            width="640"
            height="320"
            loading={priority ? 'eager' : 'lazy'}
            fetchPriority={priority ? 'high' : undefined}
            decoding="async"
            onError={(e) => {
              if (!e.currentTarget.src.endsWith(PLACEHOLDER_IMAGE)) {
                e.currentTarget.src = PLACEHOLDER_IMAGE;
              }
            }}
          />

          {!live && (
            <div className="absolute inset-0 z-10 flex items-center justify-center bg-char/50">
              <span className="rounded-full bg-char/70 px-3 py-1 text-sm font-semibold text-fufu">
                {product.status === 'expired' ? 'Expired' : 'Sold out'}
              </span>
            </div>
          )}

          {urgency && (
            <div className="absolute left-2 right-12 top-2 z-10 flex sm:left-3 sm:right-auto sm:top-3">
              {urgency === 'expiry' ? (
                <ExpiryCountdown
                  until={product.availableUntil}
                  variant="pill"
                  className="max-w-full"
                />
              ) : (
                <span className="flex min-w-0 items-center gap-1 whitespace-nowrap rounded-full bg-pepper-dark px-2 py-0.5 text-xs font-semibold text-white sm:px-2.5 sm:py-1">
                  {urgency === 'fast' && <Flame className="h-3 w-3" aria-hidden="true" />}
                  {urgency === 'low' ? `Only ${qty} left` : 'Selling fast'}
                </span>
              )}
            </div>
          )}

          <button
            type="button"
            onClick={onHeart}
            aria-pressed={saved}
            aria-label={saved ? `Remove ${product.name} from saved deals` : `Save ${product.name}`}
            className="absolute right-1.5 top-1.5 z-20 flex h-9 w-9 cursor-pointer items-center justify-center rounded-full bg-white shadow-md transition hover:scale-105 sm:right-3 sm:top-3 sm:h-11 sm:w-11"
          >
            <Heart
              className={`h-4 w-4 sm:h-5 sm:w-5 ${saved ? 'fill-pepper-dark text-pepper-dark' : 'text-moringa'}`}
            />
          </button>

          {live && (
            <div className="absolute bottom-2 right-2 z-20 sm:bottom-3 sm:right-3">
              {inCart === 0 ? (
                <button
                  type="button"
                  onClick={() => addToCart(product._id)}
                  aria-label={`Add ${product.name || 'product'} to cart`}
                  className="flex h-8 cursor-pointer items-center gap-1 rounded-full bg-white px-3 text-xs font-semibold text-char shadow-md hover:bg-fufu sm:h-9 sm:gap-1.5 sm:px-3.5 sm:text-sm"
                >
                  Add <Plus className="h-4 w-4" aria-hidden="true" />
                </button>
              ) : (
                <div className="flex h-8 items-center gap-2.5 rounded-full bg-white px-2.5 text-xs font-semibold text-char shadow-md sm:h-9 sm:gap-3 sm:px-3 sm:text-sm">
                  <button
                    type="button"
                    onClick={() => removeFromCart(product._id)}
                    aria-label={`Remove one ${product.name || 'item'} from cart`}
                    className="cursor-pointer"
                  >
                    <Minus className="h-4 w-4" />
                  </button>
                  <span aria-live="polite">{inCart}</span>
                  <button
                    type="button"
                    onClick={() => addToCart(product._id)}
                    disabled={qty > 0 && inCart >= qty}
                    aria-label={`Add another ${product.name || 'item'} to cart`}
                    className="cursor-pointer disabled:opacity-40"
                  >
                    <Plus className="h-4 w-4" />
                  </button>
                </div>
              )}
            </div>
          )}
        </div>

        {discountPercent > 0 && (
          <p className="flex items-center justify-center gap-1.5 truncate bg-yellow/30 px-2 py-1.5 text-xs font-medium text-char sm:gap-2 sm:px-3 sm:py-2.5 sm:text-sm">
            <TicketPercent
              className="h-4 w-4 shrink-0 text-moringa sm:h-5 sm:w-5"
              aria-hidden="true"
            />
            {discountPercent}% off
            <span className="hidden sm:inline"> · save {rwf(price - offerPrice)}</span>
          </p>
        )}
      </div>

      {/* ── Name and facts ── */}
      <div className="pt-2 sm:pt-3">
        {/* The name is the card's link; its ::after stretches over the whole card
            so the card is one big tap target while the buttons stay separate. */}
        <a
          href={href}
          onClick={(e) => {
            if (e.metaKey || e.ctrlKey || e.shiftKey || e.button === 1) return;
            e.preventDefault();
            open();
          }}
          className="block truncate text-sm font-semibold text-char after:absolute after:inset-0 after:content-[''] focus-visible:outline-none sm:text-base md:text-lg"
        >
          {product.name || 'Product'}
        </a>

        {/* One line: price · shop · pickup window · distance. The old price is in
            the discount strip above. The shop name gives way (truncates) if the
            line is still too long; the rest never wraps. */}
        <p className="mt-1 flex min-w-0 items-center gap-1 whitespace-nowrap text-xs text-moringa-muted">
          <span className="shrink-0 font-semibold text-char">{rwf(offerPrice)}</span>
          <span aria-hidden="true">·</span>
          <Store className="h-3 w-3 shrink-0" aria-hidden="true" />
          {product.vendorId ? (
            <Link
              to={`/store/${product.vendorId}`}
              // Above the card's stretched deal link (its ::after covers the card).
              className="relative z-10 min-w-0 truncate hover:text-moringa hover:underline"
            >
              {product.vendor || 'Local shop'}
            </Link>
          ) : (
            <span className="min-w-0 truncate">{product.vendor || 'Local shop'}</span>
          )}
          {/* Wider screens: the pickup window and distance stay on this one line. */}
          <span className="hidden min-w-0 items-center gap-1 sm:flex">{whenWhere(true)}</span>
        </p>
        {/* Phones (two cards a row): they get their own line. */}
        {(hasWindow || product.distance != null) && (
          <p className="mt-0.5 flex min-w-0 items-center gap-1 whitespace-nowrap text-xs text-moringa-muted sm:hidden">
            {whenWhere(false)}
          </p>
        )}
      </div>
    </article>
  );
});

ProductCard.displayName = 'ProductCard';
export default ProductCard;
