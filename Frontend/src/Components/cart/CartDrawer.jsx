import React, { useEffect, useMemo, useState } from 'react';
import { Link, useNavigate } from 'react-router-dom';
import { ArrowUp, Heart, Minus, Plus, X } from 'lucide-react';
import { useAppContext } from '../../context/AppContext';
import { favoriteService } from '../../services';
import { optimizedImage } from '../../utils/imageUrl';
import { Bag } from '../brand/Illustrations';
import toast from 'react-hot-toast';

const rwf = (n) => `RWF ${Math.round(n || 0).toLocaleString()}`;

/**
 * Cart drawer: slides in from the right over a dimmed page. Lists what is in
 * the cart (quantity, save for later, remove) and hands off to /checkout,
 * where delivery, payment and the server-priced total are chosen. The total
 * here is the items only, from the listed prices.
 */
const CartDrawer = ({ open, onClose }) => {
  const navigate = useNavigate();
  const {
    products,
    cartItems,
    addToCart,
    removeFromCart,
    removeAllFromCart,
    getTotalCartItems,
    getCartAmount,
    isAuthenticated,
  } = useAppContext();
  const [infoOpen, setInfoOpen] = useState(false);
  const [saved, setSaved] = useState({}); // listing id -> saved?

  const lines = useMemo(
    () =>
      Object.entries(cartItems || {})
        .filter(([, qty]) => qty > 0)
        .map(([id, qty]) => ({ product: products.find((p) => p._id === id), qty }))
        .filter((l) => l.product),
    [cartItems, products]
  );
  const count = getTotalCartItems();

  // Close on Escape; keep the page behind from scrolling while open.
  useEffect(() => {
    if (!open) return undefined;
    const onKey = (e) => e.key === 'Escape' && onClose();
    window.addEventListener('keydown', onKey);
    const { overflow } = document.body.style;
    document.body.style.overflow = 'hidden';
    return () => {
      window.removeEventListener('keydown', onKey);
      document.body.style.overflow = overflow;
    };
  }, [open, onClose]);

  // Which cart items are already saved (signed-in only).
  const ids = lines.map((l) => l.product._id).join(',');
  useEffect(() => {
    if (!open || !isAuthenticated || !ids) return undefined;
    let alive = true;
    Promise.all(
      ids.split(',').map((id) =>
        favoriteService
          .checkFavorite('listing', id)
          .then((d) => [id, !!d?.isFavorite])
          .catch(() => [id, false])
      )
    ).then((pairs) => alive && setSaved(Object.fromEntries(pairs)));
    return () => {
      alive = false;
    };
  }, [open, isAuthenticated, ids]);

  const toggleSaved = async (id) => {
    if (!isAuthenticated) {
      onClose();
      navigate('/login');
      return;
    }
    try {
      const r = await favoriteService.toggleFavorite('listing', id);
      setSaved((s) => ({ ...s, [id]: r.isFavorite }));
      toast.success(r.isFavorite ? 'Saved to your deals' : 'Removed from saved deals');
    } catch (err) {
      toast.error(err?.message || 'Could not update saved deals');
    }
  };

  const go = (to) => {
    onClose();
    navigate(to);
  };

  return (
    <div
      className={`fixed inset-0 z-[60] transition-[visibility] duration-300 ${open ? 'visible' : 'pointer-events-none invisible'}`}
      aria-hidden={!open}
    >
      {/* Dimmed page */}
      <div
        onClick={onClose}
        className={`absolute inset-0 bg-char/50 transition-opacity duration-300 ${open ? 'opacity-100' : 'opacity-0'}`}
      />

      <aside
        role="dialog"
        aria-modal="true"
        aria-label="Cart"
        className={`absolute inset-y-0 right-0 flex w-full max-w-md flex-col bg-surface shadow-2xl transition-transform duration-300 ease-out ${
          open ? 'translate-x-0' : 'translate-x-full'
        }`}
      >
        <header className="flex items-start justify-between px-6 pb-4 pt-6">
          <h2 className="text-xl font-bold tracking-tight text-char">
            Cart<sup className="ml-0.5 text-xs font-medium">{count}</sup>
          </h2>
          <button
            type="button"
            onClick={onClose}
            aria-label="Close cart"
            className="cursor-pointer p-1 text-char hover:text-moringa"
          >
            <X size={22} strokeWidth={1.5} />
          </button>
        </header>

        {lines.length === 0 ? (
          <div className="flex flex-1 flex-col items-center justify-center px-8 pb-20 text-center">
            <Bag className="w-40" />
            <p className="display mt-8 text-3xl text-moringa">Your cart is empty</p>
            <p className="mt-3 max-w-xs text-sm text-moringa-muted">
              Good food is waiting at shops near you, at a fraction of the price.
            </p>
            <div className="mt-6 flex flex-wrap justify-center gap-3">
              <button
                type="button"
                onClick={() => go('/shop')}
                className="h-11 cursor-pointer rounded-full border border-char px-5 text-sm font-medium text-char hover:bg-char hover:text-fufu"
              >
                Browse deals
              </button>
              <button
                type="button"
                onClick={() => go('/shop/bakery')}
                className="h-11 cursor-pointer rounded-full border border-char px-5 text-sm font-medium text-char hover:bg-char hover:text-fufu"
              >
                Bakery &amp; Breads
              </button>
            </div>
          </div>
        ) : (
          <>
            <ul className="flex-1 space-y-6 overflow-y-auto px-6 pb-6">
              {lines.map(({ product: p, qty }) => (
                <li key={p._id} className="flex gap-4">
                  <Link
                    to={`/shop/${(p.category || 'all').toLowerCase()}/${p._id}`}
                    onClick={onClose}
                    className="h-28 w-20 shrink-0 overflow-hidden bg-moringa/5"
                  >
                    <img
                      src={optimizedImage(p.image?.[0], 240) || '/placeholder-food.svg'}
                      alt={p.name}
                      className="h-full w-full object-cover"
                    />
                  </Link>
                  <div className="flex min-w-0 flex-1 flex-col">
                    <p className="truncate text-sm font-semibold text-char">{p.name}</p>
                    <p className="text-[13px] text-char">{rwf(p.offerPrice * qty)}</p>
                    <p className="mt-1 truncate text-xs text-moringa-muted">{p.vendor}</p>
                    <div className="mt-auto flex items-center justify-between">
                      <div className="flex items-center gap-3 text-[13px] text-char">
                        <button
                          type="button"
                          onClick={() => removeFromCart(p._id)}
                          aria-label={`One less ${p.name}`}
                          className="cursor-pointer p-1 hover:text-moringa"
                        >
                          <Minus size={14} />
                        </button>
                        <span aria-live="polite">{qty}</span>
                        <button
                          type="button"
                          onClick={() => addToCart(p._id)}
                          disabled={p.quantity > 0 && qty >= p.quantity}
                          aria-label={`One more ${p.name}`}
                          className="cursor-pointer p-1 hover:text-moringa disabled:cursor-not-allowed disabled:opacity-40"
                        >
                          <Plus size={14} />
                        </button>
                      </div>
                      <div className="flex items-center gap-3 text-char">
                        <button
                          type="button"
                          onClick={() => toggleSaved(p._id)}
                          aria-label={saved[p._id] ? 'Remove from saved deals' : 'Save for later'}
                          aria-pressed={!!saved[p._id]}
                          className="cursor-pointer p-1 hover:text-moringa"
                        >
                          <Heart
                            size={18}
                            strokeWidth={1.5}
                            className={saved[p._id] ? 'fill-pepper-dark text-pepper-dark' : ''}
                          />
                        </button>
                        <button
                          type="button"
                          onClick={() => removeAllFromCart(p._id)}
                          aria-label={`Remove ${p.name}`}
                          className="cursor-pointer p-1 hover:text-pepper-dark"
                        >
                          <X size={18} strokeWidth={1.5} />
                        </button>
                      </div>
                    </div>
                  </div>
                </li>
              ))}
            </ul>

            <div className="border-t border-moringa/15">
              <button
                type="button"
                onClick={() => setInfoOpen((v) => !v)}
                aria-expanded={infoOpen}
                className="flex w-full cursor-pointer items-center justify-between px-6 py-4 text-[13px] text-char"
              >
                Pickup and refund information
                <ArrowUp
                  size={18}
                  className={`transition-transform ${infoOpen ? 'rotate-180' : ''}`}
                />
              </button>
              {infoOpen && (
                <div className="space-y-2 px-6 pb-4 text-xs leading-relaxed text-moringa-muted">
                  <p>
                    After you pay, each order gets a pickup code and QR code in My Orders. Show it
                    at the shop during the pickup window, or choose delivery at checkout where a
                    shop offers it.
                  </p>
                  <p>
                    You can cancel from My Orders until the shop starts preparing your food, and you
                    are refunded to the mobile money number you paid with.
                  </p>
                </div>
              )}
            </div>

            <div className="border-t border-moringa/15 p-6">
              <button
                type="button"
                onClick={() => go('/checkout')}
                className="flex h-12 w-full cursor-pointer items-center justify-between bg-moringa px-6 text-sm font-semibold text-fufu transition hover:bg-moringa-dark"
              >
                <span>Check out</span>
                <span>{rwf(getCartAmount())}</span>
              </button>
              <p className="mt-2 text-center text-xs text-moringa-muted">
                Delivery and fees are added at checkout.
              </p>
            </div>
          </>
        )}
      </aside>
    </div>
  );
};

export default CartDrawer;
