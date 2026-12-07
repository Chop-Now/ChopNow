import React, { useEffect, useState } from 'react';
import { Link, useNavigate } from 'react-router-dom';
import { Clock, Heart, ShoppingCart } from 'lucide-react';
import toast from 'react-hot-toast';
import PageNavbar from '../Components/PageNavbar';
import SEO from '../Components/SEO';
import { PageHero, BrandLoader } from '../Components/brand/Kit';
import { Bag } from '../Components/brand/Illustrations';
import { favoriteService } from '../services';
import { useAppContext } from '../context/AppContext';
import { getCategoryDisplay } from '../utils/transforms';
import { optimizedImage } from '../utils/imageUrl';

const rwf = (n) => `RWF ${Math.round(n || 0).toLocaleString()}`;
const time = (d) => new Date(d).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' });

/** Deals the buyer has saved with the heart (product page or cart drawer). */
const Favorites = () => {
  const navigate = useNavigate();
  const { addToCart, products, cartItems } = useAppContext();
  const [items, setItems] = useState(null);
  const [error, setError] = useState(false);
  const [busyId, setBusyId] = useState(null);

  useEffect(() => {
    let mounted = true;
    favoriteService
      .getFavorites('listing')
      .then((data) => {
        if (!mounted) return;
        // A listing can be deleted after it was saved; skip those.
        setItems((data.favorites || []).filter((f) => f.listing));
      })
      .catch(() => mounted && setError(true));
    return () => {
      mounted = false;
    };
  }, []);

  const remove = async (listingId) => {
    setBusyId(listingId);
    try {
      await favoriteService.toggleFavorite('listing', listingId);
      setItems((prev) => prev.filter((f) => f.listing._id !== listingId));
      toast.success('Removed from saved deals');
    } catch {
      toast.error('Could not remove it. Please try again.');
    } finally {
      setBusyId(null);
    }
  };

  const unavailable = (listing) =>
    listing.status !== 'active' || (listing.inventory?.quantity ?? 0) <= 0;
  // The cart works from the shop's loaded listings; only offer "Add" for those.
  const inShop = (id) => products.some((p) => p._id === id);
  const dealLink = (l) => `/shop/${(l.category || 'all').toLowerCase()}/${l._id}`;

  const count = items?.length ?? 0;

  return (
    <div className="min-h-screen bg-fufu pt-16 md:pt-[72px]">
      <SEO title="Saved deals" description="Deals you have saved on ChopNow." />
      <PageNavbar />

      <PageHero
        eyebrow={`Your account / ${count} saved`}
        title="Saved deals"
        art="spoon"
        intro="Deals you tapped the heart on. Surplus sells fast, so grab them while they last."
      />

      <div className="mx-auto max-w-[1440px] px-4 pb-20 pt-8 sm:px-8 lg:px-12">
        {error ? (
          <div role="alert" className="border border-char/10 bg-peach px-6 py-10 text-clay">
            <p className="eyebrow">Something went wrong</p>
            <p className="mt-2 font-medium">
              We could not load your saved deals. Please try again in a moment.
            </p>
          </div>
        ) : items === null ? (
          <div className="flex justify-center py-24">
            <BrandLoader className="w-10 text-moringa" label="Loading saved deals" />
          </div>
        ) : items.length === 0 ? (
          <div className="grid overflow-hidden border border-char/10 md:grid-cols-[1fr_360px]">
            <div className="flex flex-col items-start justify-center bg-yellow px-6 py-12 text-moringa md:p-12">
              <p className="eyebrow">Nothing saved yet</p>
              <h2 className="display mt-3 text-[36px] md:text-[52px]">No saved deals</h2>
              <p className="mt-3 max-w-md font-medium">
                Tap the heart on a deal to keep it here, then come back before it is gone.
              </p>
              <button
                type="button"
                onClick={() => navigate('/shop')}
                className="mt-6 h-12 cursor-pointer bg-moringa px-6 font-semibold text-fufu transition-colors hover:bg-moringa-dark"
              >
                Browse deals
              </button>
            </div>
            <div className="relative hidden min-h-[280px] bg-moringa md:block">
              <Bag
                fill="var(--color-moringa-2)"
                className="absolute -bottom-12 -right-10 w-[240px]"
                rotate={-12}
              />
            </div>
          </div>
        ) : (
          <ul className="grid gap-5 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4">
            {items.map(({ _id, listing }) => {
              const gone = unavailable(listing);
              const price = listing.pricing?.price;
              const was = listing.pricing?.originalPrice;
              const off = was > price ? Math.round(((was - price) / was) * 100) : 0;
              const from = listing.timeWindow?.availableFrom;
              const to = listing.timeWindow?.availableUntil;
              const inCart = (cartItems?.[listing._id] || 0) > 0;
              return (
                <li
                  key={_id}
                  className={`group flex flex-col overflow-hidden border border-char/10 bg-white ${gone ? 'opacity-70' : ''}`}
                >
                  <div className="relative aspect-[4/3] overflow-hidden bg-mint">
                    <Link to={dealLink(listing)} aria-label={listing.title} tabIndex={-1}>
                      <img
                        src={optimizedImage(listing.images?.[0], 480) || '/placeholder-food.svg'}
                        alt=""
                        loading="lazy"
                        className="h-full w-full object-cover transition-transform duration-500 group-hover:scale-105"
                      />
                    </Link>
                    {off > 0 && !gone && (
                      <span className="eyebrow absolute left-3 top-3 bg-pepper-dark px-2 py-1 text-[10px] text-white">
                        -{off}%
                      </span>
                    )}
                    {gone && (
                      <span className="eyebrow absolute left-3 top-3 bg-char px-2 py-1 text-[10px] text-fufu">
                        No longer available
                      </span>
                    )}
                    <button
                      type="button"
                      onClick={() => remove(listing._id)}
                      disabled={busyId === listing._id}
                      aria-label={`Remove ${listing.title} from saved deals`}
                      className="absolute right-3 top-3 flex h-10 w-10 cursor-pointer items-center justify-center rounded-full bg-white shadow-md transition hover:scale-105 disabled:opacity-50"
                    >
                      <Heart className="h-5 w-5 fill-pepper-dark text-pepper-dark" />
                    </button>
                  </div>

                  <div className="flex flex-1 flex-col p-4">
                    <p className="eyebrow truncate text-[10px] text-moringa-muted">
                      {listing.business?.name || 'Local shop'} ·{' '}
                      {getCategoryDisplay(listing.category)}
                    </p>
                    <Link
                      to={dealLink(listing)}
                      className="mt-1.5 line-clamp-2 font-semibold text-char hover:text-moringa"
                    >
                      {listing.title}
                    </Link>
                    <p className="mt-2 flex items-baseline gap-2">
                      <span className="text-base font-bold text-moringa">{rwf(price)}</span>
                      {was > price && (
                        <span className="text-xs text-moringa-muted line-through">{rwf(was)}</span>
                      )}
                    </p>
                    {from && to && !gone && (
                      <p className="mt-1 flex items-center gap-1.5 text-xs text-moringa-muted">
                        <Clock className="h-3.5 w-3.5" aria-hidden="true" />
                        Pickup {time(from)} - {time(to)}
                      </p>
                    )}

                    <div className="mt-auto flex gap-2 pt-4">
                      <Link
                        to={dealLink(listing)}
                        className="flex h-10 flex-1 items-center justify-center border-2 border-moringa text-[13px] font-semibold text-moringa transition-colors hover:bg-mint"
                      >
                        View deal
                      </Link>
                      {!gone && inShop(listing._id) && (
                        <button
                          type="button"
                          onClick={() => addToCart(listing._id)}
                          disabled={inCart}
                          className="flex h-10 flex-1 cursor-pointer items-center justify-center gap-1.5 bg-moringa text-[13px] font-semibold text-fufu transition-colors hover:bg-moringa-dark disabled:cursor-default disabled:bg-lime disabled:text-moringa"
                        >
                          <ShoppingCart className="h-4 w-4" aria-hidden="true" />
                          {inCart ? 'In cart' : 'Add to cart'}
                        </button>
                      )}
                    </div>
                  </div>
                </li>
              );
            })}
          </ul>
        )}
      </div>
    </div>
  );
};

export default Favorites;
