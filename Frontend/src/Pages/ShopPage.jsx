import React, { useEffect, useMemo, useRef, useState } from 'react';
import { Link, useNavigate, useParams } from 'react-router-dom';
import {
  BadgeCheck,
  ChevronRight,
  Clock,
  ExternalLink,
  Heart,
  MapPin,
  Minus,
  Plus,
  Search,
  Star,
} from 'lucide-react';
import toast from 'react-hot-toast';
import PageNavbar from '../Components/PageNavbar';
import { Helmet } from 'react-helmet-async';
import SEO from '../Components/SEO';
import { BrandLoader } from '../Components/brand/Kit';
import { Bag } from '../Components/brand/Illustrations';
import { businessService, favoriteService, listingService } from '../services';
import { useAppContext } from '../context/AppContext';
import { getCategoryDisplay } from '../utils/transforms';
import { optimizedImage } from '../utils/imageUrl';
import { formatAddress } from '../utils/address';

const rwf = (n) => `RWF ${Math.round(n || 0).toLocaleString()}`;
const DAYS = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];

/** "17:30" -> "5:30 PM" */
const clock = (hhmm) => {
  if (!hhmm) return '';
  const [h, m] = hhmm.split(':').map(Number);
  return `${((h + 11) % 12) + 1}:${String(m).padStart(2, '0')} ${h < 12 ? 'AM' : 'PM'}`;
};
const minutes = (hhmm) => {
  const [h, m] = (hhmm || '').split(':').map(Number);
  return Number.isFinite(h) ? h * 60 + (m || 0) : null;
};

/** What to say about opening hours right now, from the shop's weekly hours. */
const openingLine = (hours, now = new Date()) => {
  const today = hours?.find((h) => h.day === DAYS[now.getDay()]);
  if (!today) return null;
  if (today.closed || !today.from || !today.to) return 'Closed today';
  const nowMin = now.getHours() * 60 + now.getMinutes();
  const from = minutes(today.from);
  const to = minutes(today.to);
  if (nowMin < from) return `Opens at ${clock(today.from)}`;
  if (nowMin <= to) return `Open until ${clock(today.to)}`;
  return 'Closed for today';
};

const VERIFIED = ['verified', 'approved'];

/**
 * A shop's page (/store/:id): the shop on the left (cover, name, verified,
 * rating, opening hours, where to find it) and its live deals on the right,
 * searchable and grouped by category with tabs that jump to each group.
 */
const ShopPage = () => {
  const { id } = useParams();
  const navigate = useNavigate();
  const { cartItems, addToCart, removeFromCart, products, isAuthenticated } = useAppContext();
  const [shop, setShop] = useState(null);
  const [listings, setListings] = useState(null);
  const [failed, setFailed] = useState(false);
  const [query, setQuery] = useState('');
  const [active, setActive] = useState(null);
  const [moreInfo, setMoreInfo] = useState(false);
  const [saved, setSaved] = useState(false);
  const sectionRefs = useRef({});

  useEffect(() => {
    let alive = true;
    setShop(null);
    setListings(null);
    setFailed(false);
    Promise.all([
      businessService.getBusinessById(id),
      listingService.getListingsByBusiness(id, 'active', 100),
    ])
      .then(([b, l]) => {
        if (!alive) return;
        setShop(b?.business || b);
        setListings(l?.listings || l || []);
      })
      .catch(() => alive && setFailed(true));
    return () => {
      alive = false;
    };
  }, [id]);

  useEffect(() => {
    if (!isAuthenticated) return undefined;
    let alive = true;
    favoriteService
      .checkFavorite('business', id)
      .then((d) => alive && setSaved(!!d?.isFavorite))
      .catch(() => {});
    return () => {
      alive = false;
    };
  }, [id, isAuthenticated]);

  const visible = useMemo(() => {
    const q = query.trim().toLowerCase();
    const list = (listings || []).filter((l) => (l.inventory?.quantity ?? 1) > 0);
    return q
      ? list.filter(
          (l) => l.title?.toLowerCase().includes(q) || l.description?.toLowerCase().includes(q)
        )
      : list;
  }, [listings, query]);

  const groups = useMemo(() => {
    const map = new Map();
    for (const l of visible) {
      const key = l.category || 'other';
      if (!map.has(key)) map.set(key, []);
      map.get(key).push(l);
    }
    return [...map.entries()].map(([key, items]) => ({
      key,
      label: getCategoryDisplay(key),
      items,
    }));
  }, [visible]);

  // The tab of the group nearest the top of the screen is the active one.
  useEffect(() => {
    if (!groups.length) return undefined;
    setActive((a) => a || groups[0].key);
    const io = new IntersectionObserver(
      (entries) => {
        const top = entries
          .filter((e) => e.isIntersecting)
          .sort((a, b) => a.boundingClientRect.top - b.boundingClientRect.top)[0];
        if (top) setActive(top.target.dataset.group);
      },
      { rootMargin: '-160px 0px -60% 0px' }
    );
    Object.values(sectionRefs.current).forEach((el) => el && io.observe(el));
    return () => io.disconnect();
  }, [groups]);

  const jump = (key) => {
    setActive(key);
    sectionRefs.current[key]?.scrollIntoView({ behavior: 'smooth', block: 'start' });
  };

  const toggleSaved = async () => {
    if (!isAuthenticated) {
      navigate('/login');
      return;
    }
    try {
      const r = await favoriteService.toggleFavorite('business', id);
      setSaved(r.isFavorite);
      toast.success(r.isFavorite ? 'Shop saved' : 'Shop removed from saved');
    } catch {
      toast.error('Could not update saved shops');
    }
  };

  if (failed) {
    return (
      <div className="min-h-screen bg-surface pt-16 md:pt-[72px]">
        <PageNavbar />
        <div className="mx-auto max-w-xl px-6 py-24 text-center">
          <p className="text-lg font-semibold text-char">We could not find this shop.</p>
          <Link to="/shop" className="mt-4 inline-block font-semibold text-moringa underline">
            Back to the shop
          </Link>
        </div>
      </div>
    );
  }

  if (!shop || !listings) {
    return (
      <div className="min-h-screen bg-surface pt-16 md:pt-[72px]">
        <PageNavbar />
        <div className="flex justify-center py-32">
          <BrandLoader className="w-10 text-moringa" label="Loading shop" />
        </div>
      </div>
    );
  }

  const cover = shop.media?.coverImage || shop.media?.photos?.[0] || listings[0]?.images?.[0];
  const verified = VERIFIED.includes(shop.verification?.status);
  const hoursToday = shop.businessHours?.find((h) => h.day === DAYS[new Date().getDay()]);
  const opening = openingLine(shop.businessHours);
  const address = formatAddress(shop.address) || shop.address?.text;
  const [lng, lat] = shop.address?.location?.coordinates || shop.location?.coordinates || [];
  const mapsUrl =
    Number.isFinite(lat) && Number.isFinite(lng)
      ? `https://www.google.com/maps?q=${lat},${lng}`
      : `https://www.google.com/maps/search/?api=1&query=${encodeURIComponent(address || shop.name)}`;
  const inShop = (lid) => products.some((p) => p._id === lid);

  // Address, map link and weekly hours. Desktop: in the shop column. Phones: after
  // the deals, so the deals are not pushed below a week of opening hours.
  const findUs = (
    <>
      <p className="eyebrow text-[11px] text-char">Find us</p>
      <div className="mt-3 rounded-2xl bg-fufu p-4">
        <p className="flex items-start gap-2 text-sm text-char">
          <MapPin className="mt-0.5 h-4 w-4 shrink-0 text-moringa" aria-hidden="true" />
          {address || 'Address not set yet'}
        </p>
        <a
          href={mapsUrl}
          target="_blank"
          rel="noopener noreferrer"
          className="mt-2 inline-flex items-center gap-1.5 text-sm font-semibold text-moringa hover:underline"
        >
          <ExternalLink className="h-4 w-4" aria-hidden="true" />
          Open in Google Maps
        </a>
        {shop.businessHours?.length > 0 && (
          <dl className="mt-4 space-y-1 border-t border-moringa/10 pt-3 text-xs">
            {shop.businessHours.map((h) => (
              <div
                key={h.day}
                className={`flex justify-between ${h.day === DAYS[new Date().getDay()] ? 'font-semibold text-char' : 'text-moringa-muted'}`}
              >
                <dt>{h.day}</dt>
                <dd>{h.closed || !h.from ? 'Closed' : `${clock(h.from)} – ${clock(h.to)}`}</dd>
              </div>
            ))}
          </dl>
        )}
      </div>
    </>
  );

  // Tells search engines this page is a local food business (name, place, rating), the
  // input for showing it in local results such as "bakery Kigali".
  const SCHEMA_TYPE = { bakery: 'Bakery', restaurant: 'Restaurant', supermarket: 'GroceryStore' };
  const shopSchema = {
    '@context': 'https://schema.org',
    '@type': SCHEMA_TYPE[shop.type] || 'FoodEstablishment',
    name: shop.name,
    url: `https://www.chopnow.app/store/${shop._id}`,
    ...(shop.tagline || shop.description ? { description: shop.tagline || shop.description } : {}),
    ...(shop.media?.logo || cover ? { image: shop.media?.logo || cover } : {}),
    ...(address
      ? {
          address: {
            '@type': 'PostalAddress',
            streetAddress: address,
            addressLocality: 'Kigali',
            addressCountry: 'RW',
          },
        }
      : {}),
    ...(Number.isFinite(lat) && Number.isFinite(lng)
      ? { geo: { '@type': 'GeoCoordinates', latitude: lat, longitude: lng } }
      : {}),
    ...(shop.rating?.count > 0
      ? {
          aggregateRating: {
            '@type': 'AggregateRating',
            ratingValue: Number(shop.rating.average.toFixed(1)),
            reviewCount: shop.rating.count,
          },
        }
      : {}),
  };

  return (
    <div className="min-h-screen bg-surface pt-16 md:pt-[72px]">
      <SEO
        title={`${shop.name}: surplus food deals in Kigali`}
        description={
          (shop.tagline || shop.description || '').slice(0, 110) ||
          `${shop.name} sells its surplus food on ChopNow at a discount.` +
            ` See today's deals${address ? ` at ${address.slice(0, 60)}` : ''} and order for pickup or delivery.`
        }
        url={`https://www.chopnow.app/store/${shop._id}`}
        image={cover ? optimizedImage(cover, 1200) : undefined}
      />
      <Helmet>
        <script type="application/ld+json">{JSON.stringify(shopSchema)}</script>
      </Helmet>
      <PageNavbar />

      <div className="mx-auto grid max-w-[1440px] grid-cols-1 lg:grid-cols-[380px_minmax(0,1fr)]">
        {/* ── The shop ── */}
        <aside className="border-moringa/10 px-4 pb-8 pt-8 sm:px-8 lg:sticky lg:top-[72px] lg:h-[calc(100dvh-72px)] lg:overflow-y-auto lg:border-r lg:px-10">
          <nav aria-label="Breadcrumb" className="eyebrow flex items-center gap-2 text-[11px]">
            <Link to="/shop" className="text-moringa-muted hover:text-moringa">
              Home
            </Link>
            <ChevronRight className="h-3 w-3 text-moringa-muted" aria-hidden="true" />
            <span className="text-char">Shops</span>
          </nav>

          <div className="relative mt-4 aspect-[5/3] overflow-hidden rounded-3xl bg-mint">
            {cover ? (
              <img src={optimizedImage(cover, 760)} alt="" className="h-full w-full object-cover" />
            ) : (
              <Bag className="absolute -bottom-6 left-1/2 w-40 -translate-x-1/2" />
            )}
            <span className="absolute bottom-3 left-3 flex h-14 w-14 items-center justify-center overflow-hidden rounded-full border-2 border-white bg-moringa text-xl font-bold text-yellow shadow-md">
              {shop.media?.logo ? (
                <img
                  src={optimizedImage(shop.media.logo, 112)}
                  alt=""
                  className="h-full w-full object-cover"
                />
              ) : (
                (shop.name || '?').trim()[0]?.toUpperCase()
              )}
            </span>
            {hoursToday && !hoursToday.closed && hoursToday.from && (
              <span className="absolute bottom-4 left-20 flex h-9 items-center gap-1.5 rounded-full bg-white px-3 text-xs font-semibold text-char shadow">
                <Clock className="h-4 w-4" aria-hidden="true" />
                {clock(hoursToday.from)} – {clock(hoursToday.to)}
              </span>
            )}
            <button
              type="button"
              onClick={toggleSaved}
              aria-pressed={saved}
              aria-label={saved ? 'Remove shop from saved' : 'Save this shop'}
              className="absolute bottom-3 right-3 flex h-10 w-10 cursor-pointer items-center justify-center rounded-full bg-white shadow transition hover:scale-105"
            >
              <Heart
                className={`h-5 w-5 ${saved ? 'fill-pepper-dark text-pepper-dark' : 'text-char'}`}
              />
            </button>
          </div>

          <h1 className="mt-5 text-2xl font-bold leading-tight text-char md:text-[28px]">
            {shop.name}
          </h1>
          {verified && (
            <p className="mt-2 flex items-center gap-1.5 text-sm font-medium text-moringa">
              <BadgeCheck className="h-5 w-5 fill-lime text-moringa" aria-hidden="true" />
              Verified
            </p>
          )}
          <p className="mt-3 text-sm text-moringa-muted">
            {shop.type ? shop.type.charAt(0).toUpperCase() + shop.type.slice(1) : 'Shop'}{' '}
            <button
              type="button"
              onClick={() => setMoreInfo((v) => !v)}
              aria-expanded={moreInfo}
              className="cursor-pointer font-semibold text-moringa underline"
            >
              {moreInfo ? 'Less info' : 'More info'}
            </button>
          </p>
          {moreInfo && (shop.tagline || shop.description) && (
            <p className="mt-2 text-sm leading-relaxed text-char">
              {shop.tagline || shop.description}
            </p>
          )}
          <p className="mt-3 flex items-center gap-1.5 text-sm text-char">
            <Star className="h-4 w-4 fill-yellow text-yellow" aria-hidden="true" />
            {shop.rating?.count > 0 ? (
              <>
                <span className="font-semibold">{shop.rating.average.toFixed(1)}</span>
                <span className="text-moringa-muted">({shop.rating.count})</span>
              </>
            ) : (
              <span className="text-moringa-muted">New on ChopNow</span>
            )}
          </p>
          {opening && <p className="eyebrow mt-3 text-[11px] text-char">{opening}</p>}
          {shop.acceptingOrders === false && (
            <p className="mt-2 text-sm font-medium text-pepper-dark">
              Not taking orders right now.
            </p>
          )}

          <hr className="my-6 border-moringa/10" />

          <div className="hidden lg:block">{findUs}</div>
        </aside>

        {/* ── Its deals ── */}
        <div className="min-w-0 px-4 pb-20 pt-8 sm:px-8 lg:px-10">
          <label className="flex items-center gap-3 rounded-2xl bg-moringa/5 px-5 ring-moringa/25 focus-within:ring-2">
            <Search className="h-5 w-5 shrink-0 text-moringa" aria-hidden="true" />
            <input
              type="search"
              value={query}
              onChange={(e) => setQuery(e.target.value)}
              placeholder={`Search ${shop.name}`}
              aria-label={`Search ${shop.name}`}
              style={{ outline: 'none' }}
              className="h-12 w-full min-w-0 bg-transparent text-sm text-char placeholder:text-moringa-muted"
            />
          </label>

          {groups.length > 0 && (
            <div className="sticky top-16 z-10 -mx-4 mt-4 overflow-x-auto border-b border-moringa/10 bg-surface px-4 sm:-mx-8 sm:px-8 md:top-[72px] lg:-mx-10 lg:px-10">
              <div role="tablist" aria-label="Categories" className="flex gap-8">
                {groups.map((g) => (
                  <button
                    key={g.key}
                    type="button"
                    role="tab"
                    aria-selected={active === g.key}
                    onClick={() => jump(g.key)}
                    className={`relative shrink-0 cursor-pointer whitespace-nowrap py-4 text-sm font-semibold ${
                      active === g.key ? 'text-char' : 'text-moringa-muted hover:text-char'
                    }`}
                  >
                    {g.label}
                    {active === g.key && (
                      <span className="absolute inset-x-0 bottom-0 h-1 rounded-t bg-moringa" />
                    )}
                  </button>
                ))}
              </div>
            </div>
          )}

          {groups.length === 0 ? (
            <div className="mt-10 rounded-3xl bg-fufu px-6 py-14 text-center">
              <p className="text-lg font-semibold text-char">
                {query ? `Nothing matches "${query}"` : 'No deals right now'}
              </p>
              <p className="mt-1 text-sm text-moringa-muted">
                {query
                  ? 'Try another word.'
                  : 'This shop lists its surplus during the day. Check back later.'}
              </p>
            </div>
          ) : (
            groups.map((g) => (
              <section
                key={g.key}
                ref={(el) => (sectionRefs.current[g.key] = el)}
                data-group={g.key}
                aria-labelledby={`group-${g.key}`}
                className="scroll-mt-40 pt-8"
              >
                <h2 id={`group-${g.key}`} className="text-xl font-bold text-char">
                  {g.label}
                </h2>
                <ul className="mt-4 grid gap-5 xl:grid-cols-2">
                  {g.items.map((l) => {
                    const price = l.pricing?.price;
                    const was = l.pricing?.originalPrice;
                    const qty = cartItems?.[l._id] || 0;
                    const link = `/shop/${(l.category || 'all').toLowerCase()}/${l._id}`;
                    const canAdd = inShop(l._id) && shop.acceptingOrders !== false;
                    return (
                      <li
                        key={l._id}
                        className="flex min-h-44 overflow-hidden rounded-3xl border border-moringa/10 bg-surface transition hover:shadow-md"
                      >
                        <Link to={link} className="flex min-w-0 flex-1 flex-col p-5">
                          <p className="font-semibold text-char">{l.title}</p>
                          {l.description && (
                            <p className="mt-1 line-clamp-2 text-sm text-moringa-muted">
                              {l.description}
                            </p>
                          )}
                          <p className="mt-auto flex flex-wrap items-baseline gap-x-2 pt-4 text-sm">
                            {was > price && (
                              <span className="text-moringa-muted line-through">{rwf(was)}</span>
                            )}
                            <span className="font-semibold text-char">{rwf(price)}</span>
                          </p>
                        </Link>
                        <div className="relative w-36 shrink-0 bg-moringa/5 sm:w-44">
                          <Link to={link} tabIndex={-1} aria-hidden="true">
                            <img
                              src={optimizedImage(l.images?.[0], 360) || '/placeholder-food.svg'}
                              alt=""
                              loading="lazy"
                              className="h-full w-full object-cover"
                            />
                          </Link>
                          {canAdd &&
                            (qty === 0 ? (
                              <button
                                type="button"
                                onClick={() => addToCart(l._id)}
                                aria-label={`Add ${l.title} to cart`}
                                className="absolute bottom-3 left-1/2 flex h-10 -translate-x-1/2 cursor-pointer items-center gap-2 rounded-full bg-white px-4 text-sm font-semibold text-char shadow-md hover:bg-fufu"
                              >
                                Add <Plus className="h-4 w-4" aria-hidden="true" />
                              </button>
                            ) : (
                              <div className="absolute bottom-3 left-1/2 flex h-10 -translate-x-1/2 items-center gap-3 rounded-full bg-white px-3 text-sm font-semibold text-char shadow-md">
                                <button
                                  type="button"
                                  onClick={() => removeFromCart(l._id)}
                                  aria-label={`One less ${l.title}`}
                                  className="cursor-pointer"
                                >
                                  <Minus className="h-4 w-4" />
                                </button>
                                <span aria-live="polite">{qty}</span>
                                <button
                                  type="button"
                                  onClick={() => addToCart(l._id)}
                                  disabled={qty >= (l.inventory?.quantity ?? Infinity)}
                                  aria-label={`One more ${l.title}`}
                                  className="cursor-pointer disabled:opacity-40"
                                >
                                  <Plus className="h-4 w-4" />
                                </button>
                              </div>
                            ))}
                        </div>
                      </li>
                    );
                  })}
                </ul>
              </section>
            ))
          )}
          <div className="mt-12 lg:hidden">{findUs}</div>
        </div>
      </div>
    </div>
  );
};

export default ShopPage;
