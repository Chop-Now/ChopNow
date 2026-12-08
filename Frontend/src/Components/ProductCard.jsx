import { ShoppingCart, Flame, Users, MapPin } from 'lucide-react';
import React, { useCallback, memo } from 'react';
import { useAppContext } from '../context/AppContext';
import { useNavigate } from 'react-router-dom';
import ExpiryCountdown from './ui/ExpiryCountdown';
import { optimizedImage, optimizedSrcSet } from '../utils/imageUrl';

const PLACEHOLDER_IMAGE = '/placeholder-food.svg';

const ProductCard = memo(({ product, priority = false }) => {
  const { addToCart, removeFromCart, cartItems, setSearchQuery } = useAppContext();
  const navigate = useNavigate();

  if (!product) return null;

  const price = product.price || 0;
  const offerPrice = product.offerPrice || price;
  const discountPercent = price > 0 ? Math.round(((price - offerPrice) / price) * 100) : 0;

  // Urgency signals
  const qty = product.quantity || 0;
  const isLowStock = qty > 0 && qty <= 3;
  const totalQty = product.totalQuantity || qty;
  const soldPercent = totalQty > 0 ? (product.soldCount || 0) / totalQty : 0;
  const isSellingFast = soldPercent >= 0.5 && qty > 0;
  const cartCount = product.cartCount || 0;

  // Show expiry if within 12 hours
  const showExpiry = product.availableUntil
    ? new Date(product.availableUntil) - Date.now() < 12 * 60 * 60 * 1000
    : false;

  const handleProductClick = () => {
    setSearchQuery('');
    const category = product.category?.toLowerCase() || 'all';
    navigate(`/shop/${category}/${product._id}`);
    window.scrollTo(0, 0);
  };

  return (
    <article
      aria-label={`${product.name || 'Product'}, RWF ${(offerPrice || 0).toLocaleString()}${discountPercent > 0 ? `, ${discountPercent}% off` : ''}`}
      className="group relative w-full overflow-hidden rounded-2xl border border-surface-border bg-white shadow-[0_2px_12px_rgba(15,61,46,0.07)] transition-shadow duration-300 hover:shadow-[0_8px_26px_rgba(15,61,46,0.14)] focus-within:ring-2 focus-within:ring-moringa"
    >
      {/* ── Image ── */}
      <div className="relative h-32 overflow-hidden bg-fufu-dim md:h-40">
        <img
          className="w-full h-full object-cover group-hover:scale-105 transition-transform duration-300"
          src={optimizedImage(product.image?.[0], 480) || PLACEHOLDER_IMAGE}
          srcSet={optimizedSrcSet(product.image?.[0])}
          sizes="(min-width: 768px) 25vw, 50vw"
          alt=""
          width="400"
          height="300"
          loading={priority ? 'eager' : 'lazy'}
          fetchPriority={priority ? 'high' : undefined}
          decoding="async"
          onError={(e) => {
            if (!e.currentTarget.src.endsWith(PLACEHOLDER_IMAGE)) {
              e.currentTarget.src = PLACEHOLDER_IMAGE;
            }
          }}
        />

        {/* Discount badge – top right */}
        {discountPercent > 0 && (
          <div className="absolute right-2 top-2 z-10 rounded-full bg-pepper px-2.5 py-1 font-mono text-xs font-bold leading-none text-char">
            -{discountPercent}%
          </div>
        )}

        {/* Selling fast badge – top left */}
        {isSellingFast && (
          <div className="absolute left-2 top-2 z-10 flex items-center gap-1 rounded-full bg-yellow px-2.5 py-1 text-xs font-semibold leading-none text-moringa">
            <Flame className="w-3 h-3" />
            Selling fast
          </div>
        )}

        {/* Expired / out of stock overlay */}
        {product.status !== 'active' && (
          <div className="absolute inset-0 bg-black/50 flex items-center justify-center z-10">
            <span className="text-white font-semibold text-sm bg-black/60 px-3 py-1 rounded-full">
              {product.status === 'expired' ? 'Expired' : 'Sold Out'}
            </span>
          </div>
        )}
      </div>

      {/* ── Body ── */}
      <div className="px-3 md:px-4 pb-3 pt-2">
        {/* The title is the card's link; its ::after stretches over the whole card
            so the card is one big tap target while the cart buttons stay separate. */}
        <a
          href={`/shop/${product.category?.toLowerCase() || 'all'}/${product._id}`}
          onClick={(e) => {
            if (e.metaKey || e.ctrlKey || e.shiftKey || e.button === 1) return;
            e.preventDefault();
            handleProductClick();
          }}
          className="mb-0.5 block truncate text-sm font-semibold text-char after:absolute after:inset-0 after:content-[''] focus-visible:outline-none md:text-base"
        >
          {product.name || 'Product'}
        </a>

        <div
          className="flex items-center gap-1 text-xs mb-0.5"
          style={{ color: 'var(--color-moringa-muted)' }}
        >
          <span className="truncate">{product.vendor || 'Unknown Vendor'}</span>
          {product.distance != null && (
            <span className="flex items-center gap-0.5 shrink-0 whitespace-nowrap">
              <span aria-hidden="true">·</span>
              <MapPin className="w-3 h-3" aria-hidden="true" />
              {product.distance} km
            </span>
          )}
        </div>

        {/* Pickup time row */}
        <p className="text-xs mb-1.5" style={{ color: 'var(--color-moringa-muted)' }}>
          Pickup at {product.pickupTime || 'Flexible'}
        </p>

        {/* Urgency row: expiry countdown OR low-stock OR cart-count */}
        {showExpiry ? (
          <div className="mb-2">
            <ExpiryCountdown until={product.availableUntil} variant="pill" />
          </div>
        ) : isLowStock ? (
          <p className="mb-2 text-xs font-semibold text-pepper-deep">Only {qty} left</p>
        ) : cartCount >= 3 ? (
          <div className="mb-2 flex items-center gap-1 text-xs font-medium text-pepper-deep">
            <Users className="w-3 h-3" />
            <span>{cartCount} people eyeing this</span>
          </div>
        ) : null}

        {/* Price + cart control */}
        <div className="mt-1 flex flex-col gap-2.5">
          <div>
            <p className="whitespace-nowrap font-display text-xl leading-none tracking-wide text-moringa md:text-2xl">
              RWF {(offerPrice || 0).toLocaleString()}
            </p>
            {price > offerPrice && (
              <p
                className="text-xs line-through whitespace-nowrap"
                style={{ color: 'var(--color-moringa-muted)' }}
              >
                RWF {price.toLocaleString()}
              </p>
            )}
          </div>

          <div className="relative z-10 w-full">
            {!cartItems[product._id] || cartItems[product._id] === 0 ? (
              <button
                className="flex h-11 w-full cursor-pointer items-center justify-center gap-1.5 rounded-xl bg-moringa text-sm font-semibold text-fufu transition-colors hover:bg-moringa-dark active:translate-y-px disabled:cursor-not-allowed disabled:opacity-50 md:h-10"
                onClick={() => addToCart(product._id)}
                disabled={product.status !== 'active'}
                aria-label={`Add ${product.name || 'product'} to cart`}
              >
                <ShoppingCart className="h-4 w-4" aria-hidden="true" />
                Add
              </button>
            ) : (
              <div className="flex h-11 w-full select-none items-center justify-between rounded-xl bg-fufu md:h-10">
                <button
                  onClick={() => removeFromCart(product._id)}
                  className="h-full flex-1 cursor-pointer text-lg font-bold text-moringa transition hover:opacity-70"
                  aria-label={`Remove one ${product.name || 'item'} from cart`}
                >
                  -
                </button>
                <span
                  className="w-8 text-center text-sm font-semibold text-char"
                  aria-live="polite"
                >
                  {cartItems[product._id]}
                </span>
                <button
                  onClick={() => addToCart(product._id)}
                  className="h-full flex-1 cursor-pointer text-lg font-bold text-moringa transition hover:opacity-70"
                  aria-label={`Add another ${product.name || 'item'} to cart`}
                >
                  +
                </button>
              </div>
            )}
          </div>
        </div>
      </div>
    </article>
  );
});

ProductCard.displayName = 'ProductCard';
export default ProductCard;
