import PageNavbar from '../Components/PageNavbar';
import SEO from '../Components/SEO';
import React, { useEffect, useMemo, useState } from 'react';
import { useAppContext } from '../context/AppContext';
import { Link, useParams, useNavigate } from 'react-router-dom';
import {
  Check,
  ChevronRight,
  Clock,
  Flame,
  Heart,
  Leaf,
  MapPin,
  Minus,
  Plus,
  Share2,
  ShieldCheck,
  Star,
  Store,
} from 'lucide-react';
import { reviewService } from '../services';
import toast from 'react-hot-toast';
import ExpiryCountdown from '../Components/ui/ExpiryCountdown';
import SegmentedToggle from '../Components/ui/SegmentedToggle';
import Avatar from '../Components/ui/Avatar';
import { BrandLoader } from '../Components/brand/Kit';
import { getCategoryDisplay } from '../utils/transforms';
import { optimizedImage } from '../utils/imageUrl';
import useSavedDeals from '../utils/useSavedDeals';

const PLACEHOLDER_IMAGE = '/placeholder-food.svg';
const rwf = (n) => `RWF ${Math.round(n || 0).toLocaleString()}`;

/** "3 days ago" style, for review dates. */
const ago = (d) => {
  const days = Math.floor((Date.now() - new Date(d).getTime()) / 86400000);
  if (days < 1) return 'Today';
  if (days === 1) return 'Yesterday';
  if (days < 7) return `${days} days ago`;
  if (days < 30) return `${Math.floor(days / 7)} week${days < 14 ? '' : 's'} ago`;
  return new Date(d).toLocaleDateString('en-GB', {
    day: 'numeric',
    month: 'short',
    year: 'numeric',
  });
};

const Stars = ({ value, size = 'h-4 w-4' }) => (
  <span className="flex gap-0.5" aria-label={`${value} out of 5 stars`}>
    {[1, 2, 3, 4, 5].map((n) => (
      <Star
        key={n}
        className={`${size} ${value >= n - 0.25 ? 'fill-yellow text-yellow' : 'text-moringa/20'}`}
        aria-hidden="true"
      />
    ))}
  </span>
);

const Chip = ({ children }) => (
  <li className="flex items-center gap-1.5 rounded-full border border-moringa/15 bg-surface px-3 py-1.5 text-[13px] text-char">
    <Check className="h-3.5 w-3.5 text-pepper-dark" aria-hidden="true" />
    {children}
  </li>
);

/**
 * One deal: photos, the facts and Add to cart, then "You might also like"
 * (same shop first, then same category) and the shop's customer reviews.
 */
const ProductDetails = () => {
  const { products, addToCart, updateCartItem, cartItems, isAuthenticated, user } = useAppContext();
  const navigate = useNavigate();
  const { id } = useParams();
  const [photo, setPhoto] = useState(0);
  const [qty, setQty] = useState(1);
  const [tab, setTab] = useState('about');
  const [reviews, setReviews] = useState([]);
  const [reviewsLoading, setReviewsLoading] = useState(true);
  const { isSaved, toggle } = useSavedDeals(isAuthenticated ? user?._id : null);

  const product = products.find((item) => item._id === id);

  useEffect(() => {
    setPhoto(0);
    setQty(1);
    setTab('about');
  }, [id]);

  // Same shop first, then the same category; live deals only, never this one.
  const related = useMemo(() => {
    if (!product) return [];
    const live = products.filter(
      (p) => p._id !== product._id && p.inStock && p.status === 'active'
    );
    const sameShop = live.filter((p) => p.vendorId && p.vendorId === product.vendorId);
    const sameCategory = live.filter(
      (p) => p.category === product.category && !sameShop.includes(p)
    );
    return [...sameShop, ...sameCategory].slice(0, 4);
  }, [products, product]);

  // Reviews are of the shop (customers review an order, i.e. the shop)
  useEffect(() => {
    let alive = true;
    if (!product?.vendorId) return undefined;
    setReviewsLoading(true);
    reviewService
      .getBusinessReviews(product.vendorId)
      .then((data) => alive && setReviews(data.reviews || data || []))
      .catch(() => alive && setReviews([]))
      .finally(() => alive && setReviewsLoading(false));
    return () => {
      alive = false;
    };
  }, [product?.vendorId]);

  const ratingStats = useMemo(() => {
    const n = reviews.length;
    const avg = n ? reviews.reduce((s, r) => s + (r.rating || 0), 0) / n : 0;
    const dist = [5, 4, 3, 2, 1].map((star) => {
      const c = reviews.filter((r) => Math.round(r.rating) === star).length;
      return { star, pct: n ? Math.round((c / n) * 100) : 0 };
    });
    return { n, avg, dist };
  }, [reviews]);

  if (!product) {
    return (
      <div className="min-h-screen bg-fufu pt-16 md:pt-[72px]">
        <PageNavbar />
        <div className="mx-auto max-w-xl px-6 py-24 text-center">
          {products.length === 0 ? (
            <BrandLoader className="mx-auto w-10 text-moringa" label="Loading deal" />
          ) : (
            <>
              <p className="text-lg font-semibold text-char">This deal is no longer available.</p>
              <Link to="/shop" className="mt-4 inline-block font-semibold text-moringa underline">
                Browse other deals
              </Link>
            </>
          )}
        </div>
      </div>
    );
  }

  const images = product.image?.length ? product.image : [PLACEHOLDER_IMAGE];
  const price = product.price || 0;
  const offerPrice = product.offerPrice || price;
  const discountPercent = price > 0 ? Math.round(((price - offerPrice) / price) * 100) : 0;
  const stock = product.quantity || 0;
  const inCart = cartItems[product._id] || 0;
  const room = Math.max(stock - inCart, 0); // how many more can go in the cart
  const canBuy = stock > 0 && product.acceptingOrders !== false && product.status === 'active';
  const saved = isSaved(product._id);

  const totalQty = product.totalQuantity || stock;
  const sellingFast = totalQty > 0 && (product.soldCount || 0) / totalQty >= 0.5 && stock > 0;
  const lowStock = stock > 0 && stock <= 3;
  const badge =
    discountPercent > 0 ? `-${discountPercent}% today` : sellingFast ? 'Selling fast' : null;
  const pickup =
    product.pickupTime && product.pickupTime !== 'Flexible' ? product.pickupTime : null;

  const description = Array.isArray(product.description)
    ? product.description.join(' ')
    : product.description;

  const addQty = () => {
    if (!canBuy) return;
    if (room <= 0) {
      toast.error(`Only ${stock} available, all in your cart`);
      return;
    }
    updateCartItem(product._id, inCart + Math.min(qty, room));
    setQty(1);
  };

  const buyNow = () => {
    if (!canBuy) return;
    if (inCart === 0) updateCartItem(product._id, Math.min(qty, stock));
    navigate('/checkout');
  };

  const share = () => {
    navigator.clipboard
      .writeText(window.location.href)
      .then(() => toast.success('Link copied'))
      .catch(() => toast.error('Could not copy the link'));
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

  const categoryLabel = product.category ? getCategoryDisplay(product.category) : 'Deal';

  return (
    <div className="min-h-screen bg-fufu pt-16 md:pt-[72px]">
      <SEO
        title={product.name || 'Deal'}
        description={(description || 'A discounted surplus food deal on ChopNow.').slice(0, 160)}
        image={/^https:/.test(images[0]) ? images[0] : undefined}
        type="product"
      />
      <PageNavbar hideTabBar />

      {/* ── The deal ── */}
      <div className="mx-auto max-w-6xl px-4 pb-32 pt-6 sm:px-6 md:pb-14">
        <nav
          aria-label="Breadcrumb"
          className="mb-5 flex flex-wrap items-center gap-1.5 text-xs text-moringa-muted"
        >
          <Link to="/shop" className="hover:text-char">
            Home
          </Link>
          <ChevronRight className="h-3.5 w-3.5" aria-hidden="true" />
          <Link
            to={`/shop/${(product.category || 'all').toLowerCase()}`}
            className="hover:text-char"
          >
            {categoryLabel}
          </Link>
          <ChevronRight className="h-3.5 w-3.5" aria-hidden="true" />
          <span className="font-semibold text-char">{product.name}</span>
        </nav>

        <div className="grid gap-8 lg:grid-cols-[1fr_1fr] lg:gap-12">
          {/* Photos */}
          <div>
            <div className="relative aspect-[4/3] overflow-hidden rounded-3xl bg-moringa/5">
              <img
                src={optimizedImage(images[photo], 1000) || images[photo]}
                alt={product.name}
                className="h-full w-full object-cover"
                onError={(e) => {
                  if (!e.currentTarget.src.endsWith(PLACEHOLDER_IMAGE)) {
                    e.currentTarget.src = PLACEHOLDER_IMAGE;
                  }
                }}
              />
              {badge && (
                <span className="absolute left-4 top-4 flex items-center gap-1.5 rounded-full bg-moringa px-3.5 py-1.5 text-xs font-semibold text-fufu">
                  {sellingFast && !discountPercent && (
                    <Flame className="h-3.5 w-3.5" aria-hidden="true" />
                  )}
                  {badge}
                </span>
              )}
              <div className="absolute right-4 top-4 flex gap-2">
                <button
                  type="button"
                  onClick={share}
                  aria-label="Copy link to this deal"
                  className="flex h-10 w-10 cursor-pointer items-center justify-center rounded-full bg-white shadow transition hover:scale-105"
                >
                  <Share2 className="h-4 w-4 text-char" />
                </button>
                <button
                  type="button"
                  onClick={onHeart}
                  aria-pressed={saved}
                  aria-label={saved ? 'Remove from saved deals' : 'Save this deal'}
                  className="flex h-10 w-10 cursor-pointer items-center justify-center rounded-full bg-white shadow transition hover:scale-105"
                >
                  <Heart
                    className={`h-5 w-5 ${saved ? 'fill-pepper-dark text-pepper-dark' : 'text-char'}`}
                  />
                </button>
              </div>
              {product.status !== 'active' && (
                <div className="absolute inset-0 flex items-center justify-center bg-char/50">
                  <span className="rounded-full bg-char/80 px-4 py-1.5 font-semibold text-fufu">
                    {product.status === 'expired' ? 'Expired' : 'Sold out'}
                  </span>
                </div>
              )}
            </div>
            {images.length > 1 && (
              <ul className="mt-4 grid grid-cols-4 gap-3">
                {images.slice(0, 4).map((img, i) => (
                  <li key={img}>
                    <button
                      type="button"
                      onClick={() => setPhoto(i)}
                      aria-label={`Show photo ${i + 1}`}
                      aria-pressed={photo === i}
                      className={`block aspect-square w-full cursor-pointer overflow-hidden rounded-2xl border-2 bg-surface ${photo === i ? 'border-pepper-dark' : 'border-transparent hover:border-moringa/20'}`}
                    >
                      <img
                        src={optimizedImage(img, 240)}
                        alt=""
                        className="h-full w-full object-cover"
                      />
                    </button>
                  </li>
                ))}
              </ul>
            )}
          </div>

          {/* Facts and buying */}
          <div>
            <p className="font-mono text-[11px] font-semibold uppercase tracking-[0.15em] text-pepper-text">
              <span className="mb-1 block h-0.5 w-6 bg-pepper-text" aria-hidden="true" />
              {categoryLabel}
              {sellingFast ? ' · Selling fast' : lowStock ? ` · Only ${stock} left` : ''}
            </p>
            <div className="mt-2 flex items-start justify-between gap-4">
              <h1 className="text-3xl font-bold leading-tight text-char">{product.name}</h1>
              <div className="shrink-0 text-right">
                <p className="text-2xl font-bold text-pepper-text">{rwf(offerPrice)}</p>
                {price > offerPrice && (
                  <p className="text-sm text-moringa-muted line-through">{rwf(price)}</p>
                )}
              </div>
            </div>

            <ul className="mt-3 flex flex-wrap items-center gap-x-5 gap-y-2 text-[13px] text-moringa-muted">
              <li className="flex items-center gap-1.5">
                <Star className="h-4 w-4 fill-yellow text-yellow" aria-hidden="true" />
                {ratingStats.n > 0 ? (
                  <span>
                    <span className="font-semibold text-char">{ratingStats.avg.toFixed(1)}</span> (
                    {ratingStats.n} {ratingStats.n === 1 ? 'review' : 'reviews'})
                  </span>
                ) : (
                  <span>No reviews yet</span>
                )}
              </li>
              {pickup && (
                <li className="flex items-center gap-1.5">
                  <Clock className="h-4 w-4" aria-hidden="true" />
                  Pickup {pickup}
                </li>
              )}
              <li className="flex items-center gap-1.5">
                <Store className="h-4 w-4" aria-hidden="true" />
                {product.vendorId ? (
                  <Link
                    to={`/store/${product.vendorId}`}
                    className="hover:text-char hover:underline"
                  >
                    {product.vendor}
                  </Link>
                ) : (
                  product.vendor
                )}
              </li>
              {product.distance != null && (
                <li className="flex items-center gap-1.5">
                  <MapPin className="h-4 w-4" aria-hidden="true" />
                  {product.distance} km away
                </li>
              )}
            </ul>

            {description && <p className="mt-4 text-sm leading-relaxed text-char">{description}</p>}

            {product.availableUntil && (
              <div className="mt-4">
                <ExpiryCountdown until={product.availableUntil} variant="banner" />
              </div>
            )}

            <div className="mt-6">
              <SegmentedToggle
                size="sm"
                options={[
                  { key: 'about', label: 'About this deal' },
                  { key: 'pickup', label: 'Pickup' },
                ]}
                value={tab}
                onChange={setTab}
                layoutId="dealTabPill"
                label="Deal details"
              />
            </div>
            <ul className="mt-4 flex flex-wrap gap-2">
              {tab === 'about' ? (
                <>
                  <Chip>{categoryLabel}</Chip>
                  {stock > 0 && <Chip>{stock} left today</Chip>}
                  {discountPercent > 0 && <Chip>Save {rwf(price - offerPrice)}</Chip>}
                  {(product.dietary || []).map((d) => (
                    <Chip key={d}>{d}</Chip>
                  ))}
                  <Chip>Pay with MTN MoMo or Airtel Money</Chip>
                </>
              ) : (
                <>
                  <Chip>{pickup ? `Collect ${pickup}` : 'Flexible pickup time'}</Chip>
                  <Chip>From {product.vendor}</Chip>
                  <Chip>Show your pickup code at the shop</Chip>
                  <Chip>Delivery at checkout where the shop offers it</Chip>
                </>
              )}
            </ul>

            {product.acceptingOrders === false && (
              <p
                role="status"
                className="mt-5 rounded-2xl border border-pepper-dark/40 bg-surface px-4 py-3 text-sm text-char"
              >
                {product.vendor} is not taking new orders right now. Please check back later.
              </p>
            )}

            {/* Quantity + Add to cart (fixed bar on phones) */}
            <div className="fixed inset-x-0 bottom-0 z-30 flex gap-3 border-t border-moringa/10 bg-surface px-4 pb-[calc(0.75rem+env(safe-area-inset-bottom))] pt-3 md:static md:mt-7 md:border-0 md:bg-transparent md:p-0">
              <div
                role="group"
                aria-label="Quantity"
                className="flex h-14 shrink-0 items-center gap-3 rounded-full bg-moringa/5 px-3 sm:gap-4 sm:px-4"
              >
                <button
                  type="button"
                  onClick={() => setQty((q) => Math.max(1, q - 1))}
                  disabled={qty <= 1}
                  aria-label="One less"
                  className="cursor-pointer text-char disabled:opacity-30"
                >
                  <Minus className="h-5 w-5" />
                </button>
                <span className="w-5 text-center font-semibold text-char" aria-live="polite">
                  {qty}
                </span>
                <button
                  type="button"
                  onClick={() => setQty((q) => Math.min(Math.max(room, 1), q + 1))}
                  disabled={qty >= room}
                  aria-label="One more"
                  className="cursor-pointer text-char disabled:opacity-30"
                >
                  <Plus className="h-5 w-5" />
                </button>
              </div>
              <button
                type="button"
                onClick={addQty}
                disabled={!canBuy || room <= 0}
                className="flex h-14 min-w-0 flex-1 cursor-pointer items-center justify-between gap-3 whitespace-nowrap rounded-full bg-moringa px-5 text-sm font-semibold text-fufu sm:px-6 transition hover:bg-moringa-dark disabled:cursor-not-allowed disabled:opacity-50"
              >
                <span>{room <= 0 && stock > 0 ? 'All in your cart' : 'Add to cart'}</span>
                <span>{rwf(offerPrice * qty)}</span>
              </button>
              {/* Phones: this page hides the tab bar, so checkout lives here */}
              {inCart > 0 && (
                <button
                  type="button"
                  onClick={buyNow}
                  className="h-14 shrink-0 cursor-pointer rounded-full border-2 border-moringa px-4 text-sm font-semibold text-moringa md:hidden"
                >
                  Checkout
                </button>
              )}
            </div>
            {inCart > 0 && (
              <p className="mt-3 hidden text-sm text-moringa-muted md:block">
                {inCart} in your cart.{' '}
                <button
                  type="button"
                  onClick={buyNow}
                  className="cursor-pointer font-semibold text-moringa underline"
                >
                  Go to checkout
                </button>
              </p>
            )}

            <ul className="mt-5 flex flex-wrap gap-x-6 gap-y-2 text-xs text-moringa-muted">
              <li className="flex items-center gap-1.5">
                <ShieldCheck className="h-4 w-4" aria-hidden="true" /> Verified shops
              </li>
              <li className="flex items-center gap-1.5">
                <Clock className="h-4 w-4" aria-hidden="true" /> Ready at pickup
              </li>
              <li className="flex items-center gap-1.5">
                <Leaf className="h-4 w-4" aria-hidden="true" /> Rescued from waste
              </li>
            </ul>
          </div>
        </div>
      </div>

      {/* ── You might also like ── */}
      {related.length > 0 && (
        <section className="bg-fufu-dim/60 px-4 py-12 sm:px-6" aria-labelledby="also-like">
          <div className="mx-auto max-w-6xl">
            <div className="flex items-end justify-between gap-4">
              <div>
                <p className="font-mono text-[11px] font-semibold uppercase tracking-[0.15em] text-pepper-text">
                  You might also like
                </p>
                <h2 id="also-like" className="mt-1 text-2xl font-bold text-char">
                  {related.some((p) => p.vendorId === product.vendorId)
                    ? `More from ${product.vendor}`
                    : `More ${categoryLabel.toLowerCase()}`}
                </h2>
              </div>
              <Link
                to={product.vendorId ? `/store/${product.vendorId}` : '/shop'}
                className="shrink-0 text-sm font-semibold text-char hover:underline"
              >
                {product.vendorId ? 'Visit shop' : 'Browse deals'}
              </Link>
            </div>
            <ul className="mt-6 grid grid-cols-2 gap-4 lg:grid-cols-4">
              {related.map((p) => {
                const href = `/shop/${(p.category || 'all').toLowerCase()}/${p._id}`;
                const n = cartItems[p._id] || 0;
                return (
                  <li
                    key={p._id}
                    className="isolate relative flex flex-col overflow-hidden rounded-3xl bg-surface shadow-sm transition hover:shadow-md"
                  >
                    <img
                      src={optimizedImage(p.image?.[0], 480) || PLACEHOLDER_IMAGE}
                      alt=""
                      loading="lazy"
                      className="aspect-[4/3] w-full object-cover"
                    />
                    <div className="flex flex-1 flex-col p-4">
                      <div className="flex items-start justify-between gap-2">
                        <Link
                          to={href}
                          className="line-clamp-2 text-sm font-semibold text-char after:absolute after:inset-0 after:content-['']"
                        >
                          {p.name}
                        </Link>
                        <span className="shrink-0 text-sm font-semibold text-pepper-text">
                          {rwf(p.offerPrice)}
                        </span>
                      </div>
                      <div className="mt-auto flex items-center justify-between pt-4">
                        <span className="flex items-center gap-1 text-xs text-moringa-muted">
                          <Store className="h-3.5 w-3.5" aria-hidden="true" />
                          <span className="max-w-[8rem] truncate">{p.vendor}</span>
                        </span>
                        <button
                          type="button"
                          onClick={() => addToCart(p._id)}
                          disabled={n >= (p.quantity || 0)}
                          aria-label={`Add ${p.name} to cart`}
                          className="relative z-10 flex h-8 cursor-pointer items-center gap-1 rounded-full bg-moringa px-3 text-xs font-semibold text-fufu hover:bg-moringa-dark disabled:opacity-40"
                        >
                          <Plus className="h-3.5 w-3.5" aria-hidden="true" />
                          {n > 0 ? n : 'Add'}
                        </button>
                      </div>
                    </div>
                  </li>
                );
              })}
            </ul>
          </div>
        </section>
      )}

      {/* ── Customer reviews ── */}
      <section className="px-4 py-12 sm:px-6" aria-labelledby="reviews-title">
        <div className="mx-auto max-w-6xl">
          <p className="font-mono text-[11px] font-semibold uppercase tracking-[0.15em] text-pepper-text">
            Customer notes
          </p>
          <h2 id="reviews-title" className="mt-1 text-2xl font-bold text-char">
            Reviews of {product.vendor}
          </h2>

          {reviewsLoading ? (
            <div className="flex justify-center py-10">
              <BrandLoader className="w-8 text-moringa" label="Loading reviews" />
            </div>
          ) : (
            <>
              <div className="mt-6 grid items-center gap-8 rounded-3xl bg-surface p-6 md:grid-cols-[220px_1fr] md:p-8">
                <div className="text-center">
                  <p className="text-5xl font-bold text-char">
                    {ratingStats.n ? ratingStats.avg.toFixed(1) : '–'}
                  </p>
                  <div className="mt-2 flex justify-center">
                    <Stars value={ratingStats.avg} />
                  </div>
                  <p className="mt-2 text-xs text-moringa-muted">
                    {ratingStats.n
                      ? `Based on ${ratingStats.n} ${ratingStats.n === 1 ? 'review' : 'reviews'}`
                      : 'No reviews yet'}
                  </p>
                </div>
                <ul className="space-y-2">
                  {ratingStats.dist.map(({ star, pct }) => (
                    <li key={star} className="flex items-center gap-3 text-xs text-moringa-muted">
                      <span className="w-10 shrink-0">{star} star</span>
                      <span className="h-1.5 flex-1 overflow-hidden rounded-full bg-moringa/10">
                        <span
                          className="block h-full rounded-full bg-yellow"
                          style={{ width: `${pct}%` }}
                        />
                      </span>
                      <span className="w-9 shrink-0 text-right">{pct}%</span>
                    </li>
                  ))}
                </ul>
              </div>

              <p className="mt-5 text-sm text-moringa-muted">
                Ordered from {product.vendor}?{' '}
                <Link to="/my-orders" className="font-semibold text-moringa underline">
                  Review your order from My Orders
                </Link>{' '}
                once it is completed.
              </p>

              {reviews.length > 0 && (
                <ul className="mt-4 divide-y divide-moringa/10">
                  {reviews.map((r) => (
                    <li key={r._id} className="flex gap-4 py-5">
                      <Avatar
                        src={r.customer?.avatar}
                        name={r.customer?.firstName}
                        className="h-11 w-11 rounded-full"
                        textClassName="text-sm"
                      />
                      <div className="min-w-0 flex-1">
                        <div className="flex items-start justify-between gap-3">
                          <div>
                            <p className="text-sm font-semibold text-char">
                              {r.customer?.firstName || 'A customer'}
                              {r.customer?.lastName ? ` ${r.customer.lastName.charAt(0)}.` : ''}
                            </p>
                            <div className="mt-1">
                              <Stars value={r.rating} size="h-3.5 w-3.5" />
                            </div>
                          </div>
                          <p className="shrink-0 text-xs text-moringa-muted">{ago(r.createdAt)}</p>
                        </div>
                        {r.comment && <p className="mt-2 text-sm text-char">{r.comment}</p>}
                        {r.businessResponse?.comment && (
                          <div className="mt-3 rounded-2xl bg-surface p-3">
                            <p className="text-xs font-semibold text-moringa">
                              Reply from the shop
                            </p>
                            <p className="mt-1 text-sm text-char">{r.businessResponse.comment}</p>
                          </div>
                        )}
                      </div>
                    </li>
                  ))}
                </ul>
              )}
            </>
          )}
        </div>
      </section>
    </div>
  );
};

export default ProductDetails;
