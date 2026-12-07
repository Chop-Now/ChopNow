import { useAppContext } from '../context/AppContext';
import PageNavbar from '../Components/PageNavbar';
import LocationPicker from '../Components/maps/LocationPicker';
import { useGeolocation } from '../Components/maps/useGeolocation';
import MobileMoneyPaymentModal from '../Components/payments/MobileMoneyPaymentModal';
import SegmentedToggle from '../Components/ui/SegmentedToggle';
import {
  AlertTriangle,
  ChevronDown,
  ExternalLink,
  Leaf,
  LocateFixed,
  MapPin,
  Minus,
  PencilLine,
  Plus,
  Store,
  Trash2,
} from 'lucide-react';
import React, { useEffect, useState, useMemo } from 'react';
import { Link, useNavigate } from 'react-router-dom';
import ExpiryCountdown from '../Components/ui/ExpiryCountdown';
import api from '../services/api';
import { reverseGeocode } from '../services/geocoding';
import { toast } from 'react-hot-toast';
import { formatImpactKg } from '../utils/impact';
import { formatAddress } from '../utils/address';
import { optimizedImage } from '../utils/imageUrl';
import { assets } from '../assets/assets';
import PhoneField from '../Components/ui/PhoneField';

const formatRwf = (amount) => `RWF ${Math.round(amount || 0).toLocaleString()}`;

const card = 'rounded-3xl border border-moringa/10 bg-surface p-6 md:p-8';
const cardTitle = 'text-xl font-bold text-char md:text-2xl';

/** A small map tile: a pin on a tinted square (no tiles loaded). */
const MapTile = () => (
  <span className="relative flex h-20 w-20 shrink-0 items-center justify-center overflow-hidden rounded-2xl bg-mint">
    <span aria-hidden="true" className="absolute inset-x-0 top-1/2 h-2 -rotate-12 bg-white/80" />
    <span aria-hidden="true" className="absolute inset-y-0 left-1/2 w-2 rotate-12 bg-white/80" />
    <span className="relative flex h-9 w-9 items-center justify-center rounded-full bg-lime">
      <MapPin className="h-5 w-5 text-moringa" aria-hidden="true" />
    </span>
  </span>
);

/**
 * Checkout: how to get the food (pickup or delivery, with the address, map
 * and the rider's phone), the items grouped by shop, and the order summary
 * with payment method, server-priced totals and Confirm order.
 *
 * The ordering logic is the old /cart page's, unchanged: the cart is priced by
 * POST /api/orders/quote (again whenever it, the method or the delivery spot
 * changes), and Confirm order posts /api/orders/checkout, then either opens
 * the Mobile Money payment or, for cash, goes to My Orders.
 */
const Checkout = () => {
  const navigate = useNavigate();
  const {
    products,
    cartItems,
    removeFromCart,
    removeAllFromCart,
    addToCart,
    getTotalCartItems,
    clearCart,
    user,
  } = useAppContext();

  const [cartArray, setCartArray] = useState([]);
  const [fulfillmentMethod, setFulfillmentMethod] = useState('Pickup'); // 'Pickup' or 'Delivery'
  const [deliveryLocation, setDeliveryLocation] = useState(null);
  const [deliveryAddress, setDeliveryAddress] = useState('');
  const [lookingUpAddress, setLookingUpAddress] = useState(false);
  const [showMapEdit, setShowMapEdit] = useState(false);
  // The number the rider calls when they arrive. Starts as the profile number, so most people
  // never have to type it.
  const [recipientPhone, setRecipientPhone] = useState('');
  const RWANDAN_MOBILE = /^(250)?7[2389]\d{7}$/;
  const phoneOk = RWANDAN_MOBILE.test(String(recipientPhone).replace(/\D/g, ''));
  useEffect(() => {
    const profile = String(user?.phone || '').replace(/\D/g, '');
    if (profile) setRecipientPhone((current) => current || profile);
  }, [user?.phone]);
  const [paymentMethod, setPaymentMethod] = useState('momo'); // 'momo', 'airtel', 'cash'

  // Server-computed prices for the whole cart, grouped per vendor.
  const [quote, setQuote] = useState(null);
  const [quoteError, setQuoteError] = useState('');
  const [quoteLoading, setQuoteLoading] = useState(false);
  // Bumped by "Try again" to price the cart once more (the courier's price can time out).
  const [quoteRetry, setQuoteRetry] = useState(0);

  const [placing, setPlacing] = useState(false);
  // What the payment modal is paying for: one checkout (all vendors) at once.
  const [paymentTarget, setPaymentTarget] = useState(null);
  // Shops whose item list is folded away (all open by default).
  const [folded, setFolded] = useState({});

  useEffect(() => {
    if (products.length > 0 && cartItems) {
      let tempArray = [];
      for (const key in cartItems) {
        const product = products.find((item) => item._id === key);
        if (product && cartItems[key] > 0) {
          tempArray.push({ ...product, cartQuantity: cartItems[key] });
        }
      }
      setCartArray(tempArray);
    }
  }, [products, cartItems]);

  const fulfillmentType = fulfillmentMethod.toLowerCase();
  const cartLines = useMemo(
    () => cartArray.map((item) => ({ listing: item._id, quantity: item.cartQuantity })),
    [cartArray]
  );
  const cartKey = JSON.stringify(cartLines);

  // Re-price the cart on the server whenever it or the fulfillment changes.
  useEffect(() => {
    if (cartLines.length === 0) {
      setQuote(null);
      setQuoteError('');
      return undefined;
    }
    let cancelled = false;
    setQuoteLoading(true);
    const timer = setTimeout(async () => {
      try {
        // A delivery is priced by the courier for this exact spot, so the chosen location goes
        // along. The courier can take up to ~10 s per shop to answer, hence the longer timeout.
        const { data } = await api.post(
          '/api/orders/quote',
          {
            items: cartLines,
            fulfillmentType,
            deliveryDetails:
              fulfillmentType === 'delivery' && deliveryLocation
                ? { address: deliveryAddress, location: deliveryLocation }
                : undefined,
          },
          { silent: true, timeout: 90000 }
        );
        if (cancelled) return;
        setQuote(data);
        setQuoteError('');
      } catch (err) {
        if (cancelled) return;
        setQuote(null);
        setQuoteError(err.response?.data?.message || 'Could not price your cart. Please retry.');
      } finally {
        if (!cancelled) setQuoteLoading(false);
      }
    }, 250);
    return () => {
      cancelled = true;
      clearTimeout(timer);
    };
    // cartKey captures cartLines' contents. The address label (reverse-geocoded text) can change
    // without the spot changing, so only the coordinates re-price a delivery.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [cartKey, fulfillmentType, deliveryLocation?.lat, deliveryLocation?.lng, quoteRetry]);

  const cashEnabled = !!quote?.options?.cashPaymentsEnabled;

  useEffect(() => {
    if (!cashEnabled && paymentMethod === 'cash') setPaymentMethod('momo');
  }, [cashEnabled, paymentMethod]);

  // Items expiring within 1 hour
  const urgentItems = useMemo(
    () =>
      cartArray.filter(
        (p) => p.availableUntil && new Date(p.availableUntil) - Date.now() < 60 * 60 * 1000
      ),
    [cartArray]
  );

  // Cart items grouped by shop, for "Review items by store".
  const stores = useMemo(() => {
    const map = new Map();
    for (const item of cartArray) {
      const key = item.vendorId || item.vendor;
      if (!map.has(key)) map.set(key, { key, name: item.vendor, items: [] });
      map.get(key).items.push(item);
    }
    return [...map.values()];
  }, [cartArray]);

  const vendors = quote?.vendors || [];
  const totals = quote?.totals;
  const taxLabel = quote?.options?.taxLabel || 'Tax';

  // One tap: use where the phone is. If it cannot tell (permission refused, no signal), open
  // the map so the customer can still choose the spot by hand.
  const { getCurrentLocation } = useGeolocation();
  const [locating, setLocating] = useState(false);
  const locateMe = () => {
    setLocating(true);
    getCurrentLocation(
      (coords) => {
        setLocating(false);
        handleLocationSelect(coords);
      },
      () => {
        setLocating(false);
        setShowMapEdit(true);
        toast.error("We couldn't find you. Allow location access, or pick your spot on the map.");
      }
    );
  };

  const handleLocationSelect = async (location) => {
    setDeliveryLocation(location);
    setShowMapEdit(false);
    setLookingUpAddress(true);
    setDeliveryAddress('Looking up address…');
    try {
      const result = await reverseGeocode(location.lat, location.lng);
      setDeliveryAddress(
        result.display_name || `${location.lat.toFixed(4)}, ${location.lng.toFixed(4)}`
      );
    } catch {
      // Coordinates still travel with the order; this is only the readable label.
      setDeliveryAddress(`${location.lat.toFixed(4)}, ${location.lng.toFixed(4)}`);
    } finally {
      setLookingUpAddress(false);
    }
  };

  const mapsLink = (vendor) => {
    const [lng, lat] = vendor.business?.location?.coordinates || [];
    const query =
      Number.isFinite(lat) && Number.isFinite(lng)
        ? `${lat},${lng}`
        : encodeURIComponent(formatAddress(vendor.business?.address));
    return `https://www.google.com/maps?q=${query}`;
  };

  const handleCheckout = async () => {
    if (placing || getTotalCartItems() === 0) return;
    if (quoteError || !quote) {
      toast.error(quoteError || 'Please wait while we price your cart');
      return;
    }
    if (fulfillmentMethod === 'Delivery') {
      if (!deliveryLocation) {
        toast.error('Please set your delivery location on the map');
        return;
      }
      if (lookingUpAddress) {
        toast.error('Still looking up your address - one moment');
        return;
      }
      if (!phoneOk) {
        toast.error('Please enter a Rwandan mobile number the rider can call');
        return;
      }
    }

    setPlacing(true);
    try {
      const { data } = await api.post(
        '/api/orders/checkout',
        {
          items: cartLines,
          fulfillmentType,
          deliveryDetails:
            fulfillmentMethod === 'Delivery'
              ? {
                  address: deliveryAddress,
                  location: deliveryLocation,
                  recipientPhone: `+${String(recipientPhone).replace(/\D/g, '')}`,
                }
              : undefined,
          payment: { paymentMethod: paymentMethod === 'cash' ? 'cash' : 'mobile_money' },
        },
        { silent: true }
      );
      clearCart();

      if (paymentMethod === 'cash') {
        toast.success(
          data.orders.length > 1
            ? `${data.orders.length} orders placed - one per vendor`
            : 'Order placed successfully!'
        );
        navigate('/my-orders');
        return;
      }
      toast.success('Order placed - complete your payment');
      setPaymentTarget({
        checkoutId: data.checkoutId,
        orderIds: data.orders.map((o) => o._id),
        total: data.totals.total,
      });
    } catch (err) {
      toast.error(err.response?.data?.message || 'Failed to place order');
    } finally {
      setPlacing(false);
    }
  };

  const checkoutDisabled = placing || quoteLoading || !!quoteError || !quote;

  const paymentOptions = [
    { key: 'momo', title: 'MTN Mobile Money', logo: assets.momo },
    { key: 'airtel', title: 'Airtel Money', logo: assets.airtel_money },
    ...(cashEnabled
      ? [
          {
            key: 'cash',
            title: fulfillmentMethod === 'Delivery' ? 'Cash on delivery' : 'Cash on pickup',
          },
        ]
      : []),
  ];

  const confirmLabel = placing
    ? 'Placing your order…'
    : vendors.length > 1
      ? `Confirm ${vendors.length} orders`
      : 'Confirm order';

  return (
    <div className="min-h-screen bg-moringa/5 pt-16 md:pt-[72px]">
      <PageNavbar />
      <div className="mx-auto max-w-6xl px-4 pb-40 pt-8 md:px-6 md:pb-16">
        <h1 className="display mb-6 text-4xl text-moringa md:text-5xl">Checkout</h1>

        {getTotalCartItems() === 0 ? (
          <div className={`${card} text-center`}>
            <p className="text-lg font-semibold text-char">Your cart is empty</p>
            <p className="mt-1 text-sm text-moringa-muted">Add some deals, then come back here.</p>
            <Link
              to="/shop"
              className="mt-5 inline-flex h-12 items-center rounded-full bg-moringa px-7 text-sm font-semibold text-fufu hover:bg-moringa-dark"
            >
              Browse deals
            </Link>
          </div>
        ) : (
          <div className="grid grid-cols-1 items-start gap-6 lg:grid-cols-[1.45fr_1fr]">
            {/* ── Left: getting it, and the items ── */}
            <div className="min-w-0 space-y-6">
              {urgentItems.length > 0 && (
                <div className="flex items-start gap-3 rounded-2xl border border-yellow bg-yellow/15 p-4">
                  <AlertTriangle className="mt-0.5 h-5 w-5 shrink-0 text-moringa" />
                  <div>
                    <p className="text-sm font-semibold text-char">
                      {urgentItems.length === 1
                        ? `"${urgentItems[0].name}" is ending soon`
                        : `${urgentItems.length} items in your cart are ending soon`}
                    </p>
                    <p className="mt-0.5 text-xs text-moringa-muted">
                      Complete your order before these deals are gone.
                    </p>
                  </div>
                </div>
              )}

              <section className={card} aria-labelledby="getting-it">
                <div className="flex flex-wrap items-center justify-between gap-4">
                  <h2 id="getting-it" className={cardTitle}>
                    {fulfillmentMethod === 'Delivery'
                      ? 'Delivery information'
                      : 'Pickup information'}
                  </h2>
                  <SegmentedToggle
                    size="sm"
                    options={[
                      { key: 'Pickup', label: 'Pickup' },
                      { key: 'Delivery', label: 'Delivery' },
                    ]}
                    value={fulfillmentMethod}
                    onChange={setFulfillmentMethod}
                    layoutId="fulfillmentPill"
                    label="How do you want it"
                  />
                </div>
                <hr className="my-5 border-moringa/10" />

                {fulfillmentMethod === 'Delivery' ? (
                  <>
                    <div className="flex items-start gap-4">
                      <MapTile />
                      <div className="min-w-0 flex-1">
                        <div className="flex items-start justify-between gap-3">
                          <p className="text-base font-semibold text-char">Delivery to</p>
                          <button
                            type="button"
                            onClick={() => setShowMapEdit(!showMapEdit)}
                            className="flex shrink-0 cursor-pointer items-center gap-1.5 text-sm font-semibold text-pepper-dark hover:underline"
                          >
                            <PencilLine className="h-4 w-4" aria-hidden="true" />
                            {showMapEdit ? 'Close map' : deliveryLocation ? 'Edit' : 'Set on map'}
                          </button>
                        </div>
                        <p className="mt-1 text-sm leading-relaxed text-moringa-muted">
                          {deliveryAddress || 'No delivery address set yet.'}
                        </p>
                        <button
                          type="button"
                          onClick={locateMe}
                          disabled={locating || lookingUpAddress}
                          className="mt-3 inline-flex h-10 cursor-pointer items-center gap-2 rounded-full border border-moringa px-4 text-sm font-medium text-moringa transition hover:bg-moringa/5 disabled:opacity-60"
                        >
                          <LocateFixed className="h-4 w-4" />
                          {locating ? 'Finding you…' : 'Use my current location'}
                        </button>
                      </div>
                    </div>
                    {showMapEdit && (
                      <div className="mt-5 overflow-hidden rounded-2xl">
                        <LocationPicker
                          selectedLocation={deliveryLocation}
                          onLocationSelect={handleLocationSelect}
                        />
                      </div>
                    )}
                    <div className="mt-5">
                      <label
                        className="mb-1.5 block text-sm font-medium text-char"
                        htmlFor="rider-phone"
                      >
                        Phone the rider can call
                        {!phoneOk && recipientPhone.length > 3 && (
                          <span className="font-normal text-red-700">
                            {' '}
                            - enter a Rwandan mobile
                          </span>
                        )}
                      </label>
                      <PhoneField
                        country="rw"
                        value={recipientPhone}
                        onChange={setRecipientPhone}
                        inputProps={{ id: 'rider-phone', name: 'rider-phone' }}
                        containerClass="w-full"
                        inputClass={`!w-full !h-11 !rounded-xl !text-sm !bg-transparent ${!phoneOk && recipientPhone.length > 3 ? '!border-red-700' : '!border-moringa/20'}`}
                        buttonClass="!rounded-l-xl !bg-transparent !h-11"
                      />
                    </div>
                    {vendors.length > 1 && (
                      <p className="mt-3 text-xs text-moringa-muted">
                        Each shop delivers separately, so there is one delivery fee per shop.
                      </p>
                    )}
                  </>
                ) : vendors.length === 0 ? (
                  <p className="text-sm text-moringa-muted">
                    {quoteLoading ? 'Loading pickup details…' : 'Pickup details unavailable'}
                  </p>
                ) : (
                  <ul className="space-y-5">
                    {vendors.map((vendor) => (
                      <li key={vendor.business._id} className="flex items-start gap-4">
                        <MapTile />
                        <div className="min-w-0 flex-1">
                          <p className="text-base font-semibold text-char">
                            Pick up from {vendor.business.name}
                          </p>
                          <p className="mt-1 text-sm text-moringa-muted">
                            {formatAddress(vendor.business.address)}
                          </p>
                          <a
                            href={mapsLink(vendor)}
                            target="_blank"
                            rel="noopener noreferrer"
                            className="mt-2 inline-flex items-center gap-1.5 text-sm font-semibold text-moringa hover:underline"
                          >
                            <ExternalLink className="h-4 w-4" />
                            Open in Google Maps
                          </a>
                        </div>
                      </li>
                    ))}
                  </ul>
                )}
              </section>

              <section className={card} aria-labelledby="review-items">
                <h2 id="review-items" className={cardTitle}>
                  Review items by store
                </h2>
                <hr className="my-5 border-moringa/10" />
                <div className="space-y-6">
                  {stores.map((store) => {
                    const isFolded = !!folded[store.key];
                    return (
                      <div key={store.key}>
                        <button
                          type="button"
                          onClick={() => setFolded((f) => ({ ...f, [store.key]: !isFolded }))}
                          aria-expanded={!isFolded}
                          className="flex w-full cursor-pointer items-center gap-4 text-left"
                        >
                          <span className="flex h-12 w-12 shrink-0 items-center justify-center rounded-full bg-moringa text-lg font-bold text-yellow">
                            {(store.name || '?').trim()[0]?.toUpperCase()}
                          </span>
                          <span className="min-w-0 flex-1">
                            <span className="block truncate text-base font-semibold text-char">
                              {store.name}
                            </span>
                            <span className="block text-sm text-moringa-muted">
                              {store.items.length} {store.items.length === 1 ? 'item' : 'items'}
                              {store.items[0]?.pickupTime &&
                                store.items[0].pickupTime !== 'Flexible' &&
                                ` · pickup ${store.items[0].pickupTime}`}
                            </span>
                          </span>
                          <ChevronDown
                            className={`h-5 w-5 shrink-0 text-moringa-muted transition-transform ${isFolded ? '' : 'rotate-180'}`}
                            aria-hidden="true"
                          />
                        </button>

                        {!isFolded && (
                          <ul className="mt-4 space-y-3">
                            {store.items.map((p) => (
                              <li
                                key={p._id}
                                className="flex flex-wrap items-center gap-4 rounded-2xl bg-moringa/5 p-4"
                              >
                                <Link
                                  to={`/shop/${(p.category || 'all').toLowerCase()}/${p._id}`}
                                  className="h-20 w-20 shrink-0 overflow-hidden rounded-xl bg-surface"
                                >
                                  <img
                                    loading="lazy"
                                    src={
                                      optimizedImage(p.image?.[0], 200) || '/placeholder-food.svg'
                                    }
                                    alt={p.name}
                                    className="h-full w-full object-cover"
                                  />
                                </Link>
                                <div className="min-w-0 flex-1">
                                  <p className="truncate font-semibold text-char">{p.name}</p>
                                  <p className="mt-1 text-lg font-bold text-char">
                                    {formatRwf(p.offerPrice * p.cartQuantity)}
                                  </p>
                                  {p.availableUntil && (
                                    <div className="mt-1">
                                      <ExpiryCountdown until={p.availableUntil} variant="inline" />
                                    </div>
                                  )}
                                </div>
                                <div className="flex w-full shrink-0 items-center justify-between gap-4 sm:w-auto sm:justify-end">
                                  <div className="flex items-center gap-3">
                                    <button
                                      type="button"
                                      onClick={() => removeFromCart(p._id)}
                                      aria-label={`One less ${p.name}`}
                                      className="flex h-9 w-9 cursor-pointer items-center justify-center rounded-full border-2 border-moringa text-moringa hover:bg-moringa/10"
                                    >
                                      <Minus className="h-4 w-4" />
                                    </button>
                                    <span className="w-5 text-center text-lg font-semibold text-char">
                                      {p.cartQuantity}
                                    </span>
                                    <button
                                      type="button"
                                      onClick={() => addToCart(p._id)}
                                      disabled={p.cartQuantity >= p.quantity}
                                      aria-label={`One more ${p.name}`}
                                      className="flex h-9 w-9 cursor-pointer items-center justify-center rounded-full border-2 border-moringa text-moringa hover:bg-moringa/10 disabled:cursor-not-allowed disabled:opacity-40"
                                    >
                                      <Plus className="h-4 w-4" />
                                    </button>
                                  </div>
                                  <button
                                    type="button"
                                    onClick={() => removeAllFromCart(p._id)}
                                    aria-label={`Remove ${p.name}`}
                                    className="cursor-pointer p-1 text-moringa-muted hover:text-pepper-dark"
                                  >
                                    <Trash2 className="h-5 w-5" />
                                  </button>
                                </div>
                              </li>
                            ))}
                          </ul>
                        )}
                      </div>
                    );
                  })}
                </div>
              </section>
            </div>

            {/* ── Right: order summary ── */}
            <div className="min-w-0 space-y-6 lg:sticky lg:top-24">
              <section className={card} aria-labelledby="order-summary">
                <h2 id="order-summary" className={cardTitle}>
                  Order summary
                </h2>
                <hr className="my-5 border-moringa/10" />

                <fieldset>
                  <legend className="sr-only">Payment method</legend>
                  <div className="space-y-4">
                    {paymentOptions.map((option) => {
                      const on = paymentMethod === option.key;
                      return (
                        <label
                          key={option.key}
                          className="flex cursor-pointer items-center gap-3 text-base"
                        >
                          <input
                            type="radio"
                            name="payment_method"
                            checked={on}
                            onChange={() => setPaymentMethod(option.key)}
                            className="sr-only"
                          />
                          <span
                            aria-hidden="true"
                            className={`flex h-5 w-5 shrink-0 items-center justify-center rounded-full border-2 ${on ? 'border-moringa' : 'border-moringa/30'}`}
                          >
                            {on && <span className="h-2.5 w-2.5 rounded-full bg-moringa" />}
                          </span>
                          {option.logo && (
                            <img
                              src={option.logo}
                              alt=""
                              className="h-6 w-6 rounded-full object-contain"
                            />
                          )}
                          <span className={on ? 'font-semibold text-char' : 'text-moringa-muted'}>
                            {option.title}
                          </span>
                        </label>
                      );
                    })}
                  </div>
                </fieldset>
                {vendors.length > 1 && paymentMethod !== 'cash' && (
                  <p className="mt-3 text-xs text-moringa-muted">
                    You pay once for all {vendors.length} shops.
                  </p>
                )}

                <hr className="my-5 border-moringa/10" />

                {quoteError ? (
                  <div className="flex items-start gap-2 rounded-2xl bg-red-50 p-3 text-sm text-red-700">
                    <AlertTriangle className="mt-0.5 h-4 w-4 shrink-0" />
                    <span className="flex-1">{quoteError}</span>
                    {fulfillmentMethod === 'Delivery' && (
                      <button
                        type="button"
                        onClick={() => setQuoteRetry((n) => n + 1)}
                        className="shrink-0 cursor-pointer rounded-full border border-red-300 px-3 py-1 font-semibold hover:bg-red-100"
                      >
                        Try again
                      </button>
                    )}
                  </div>
                ) : !quote ? (
                  <p className="text-sm text-moringa-muted">
                    {fulfillmentMethod === 'Delivery' && deliveryLocation
                      ? 'Getting your delivery price from our courier. This can take up to a minute…'
                      : 'Calculating your total…'}
                  </p>
                ) : (
                  <dl className="space-y-3 text-base">
                    <div className="flex justify-between">
                      <dt className="text-moringa-muted">Subtotal</dt>
                      <dd className="text-char">{formatRwf(totals.subtotal)}</dd>
                    </div>
                    <div className="flex justify-between">
                      <dt className="text-moringa-muted">
                        Delivery fee
                        {vendors.length > 1 && totals.deliveryFee > 0
                          ? ` (${vendors.length} shops)`
                          : ''}
                      </dt>
                      <dd className="text-char">
                        {quote?.options?.deliveryNeedsLocation
                          ? 'Set your location'
                          : totals.deliveryFee === 0
                            ? 'Free'
                            : formatRwf(totals.deliveryFee)}
                      </dd>
                    </div>
                    {totals.tax > 0 && (
                      <div className="flex justify-between">
                        <dt className="text-moringa-muted">
                          {taxLabel} ({quote.options.taxPercent}%)
                        </dt>
                        <dd className="text-char">{formatRwf(totals.tax)}</dd>
                      </div>
                    )}
                  </dl>
                )}

                <hr className="my-5 border-moringa/10" />
                <div className="flex justify-between text-xl font-bold text-char">
                  <span>Total</span>
                  <span>{totals ? formatRwf(totals.total) : '—'}</span>
                </div>

                <button
                  type="button"
                  onClick={handleCheckout}
                  disabled={checkoutDisabled}
                  className="mt-6 hidden h-14 w-full cursor-pointer items-center justify-center rounded-full bg-moringa text-base font-semibold text-fufu transition hover:bg-moringa-dark disabled:cursor-not-allowed disabled:opacity-60 md:flex"
                >
                  {confirmLabel}
                </button>
                {fulfillmentMethod === 'Delivery' && !deliveryLocation && (
                  <p className="mt-3 flex items-center gap-1.5 text-sm text-moringa-muted">
                    <MapPin className="h-4 w-4" />
                    Set your delivery address to continue
                  </p>
                )}
              </section>

              <section className="flex items-start gap-4 rounded-3xl bg-fufu p-6">
                <span className="flex h-11 w-11 shrink-0 items-center justify-center rounded-full bg-lime">
                  <Leaf className="h-5 w-5 text-moringa" aria-hidden="true" />
                </span>
                <p className="text-sm leading-relaxed text-char">
                  {quote?.impact ? (
                    <>
                      This order rescues about <strong>{formatImpactKg(quote.impact.kg)}</strong> of
                      food and avoids about <strong>{formatImpactKg(quote.impact.co2e)}</strong> of
                      CO₂e (estimates).{' '}
                    </>
                  ) : (
                    'Every order rescues food that would otherwise be wasted. '
                  )}
                  <Link to="/how-we-calculate-impact" className="font-semibold underline">
                    How we calculate this
                  </Link>
                </p>
              </section>
            </div>
          </div>
        )}
      </div>

      {/* Phones: total and Confirm ride above the tab bar, reachable from anywhere on the page. */}
      {getTotalCartItems() > 0 && (
        <div className="fixed inset-x-0 bottom-[calc(3.5rem+env(safe-area-inset-bottom))] z-20 flex items-center gap-4 border-t border-surface-border bg-white px-4 py-3 shadow-[0_-4px_12px_rgba(0,0,0,0.06)] md:hidden">
          <div className="min-w-0">
            <p className="text-xs text-moringa-muted">Total</p>
            <p className="text-lg font-bold text-char">{totals ? formatRwf(totals.total) : '—'}</p>
          </div>
          <button
            type="button"
            onClick={handleCheckout}
            disabled={checkoutDisabled}
            className="ml-auto flex h-12 flex-1 cursor-pointer items-center justify-center rounded-full bg-moringa text-sm font-semibold text-fufu disabled:cursor-not-allowed disabled:opacity-60"
          >
            {confirmLabel}
          </button>
        </div>
      )}

      {paymentTarget && (
        <MobileMoneyPaymentModal
          target={paymentTarget}
          initialProvider={paymentMethod === 'airtel' ? 'airtel' : 'momo'}
          initialPhone={user?.phone || ''}
          onClose={() => {
            setPaymentTarget(null);
            navigate('/my-orders');
          }}
          onPaid={() => {
            setPaymentTarget(null);
            navigate('/my-orders');
          }}
        />
      )}
    </div>
  );
};

export default Checkout;
