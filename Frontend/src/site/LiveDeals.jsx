import React, { useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import { Clock } from 'lucide-react';
import api from '../services/api';
import { optimizedImage, optimizedSrcSet } from '../utils/imageUrl';
import { MARKETPLACE_PATH } from './config';
import { Reveal } from './motion';
import { Btn, Pill, cx } from './ui';

const CATEGORIES = [
  { key: '', label: 'All' },
  { key: 'baked-goods', label: 'Baked goods' },
  { key: 'meals', label: 'Prepared meals' },
  { key: 'fruit-veg', label: 'Fruits and veg' },
  { key: 'dairy', label: 'Dairy and eggs' },
  { key: 'beverages', label: 'Drinks' },
  { key: 'pantry', label: 'Pantry' },
];

const CATEGORY_NAME = {
  'fruit-veg': 'Fruits and veg',
  'baked-goods': 'Baked goods',
  meals: 'Prepared meals',
  dairy: 'Dairy and eggs',
  meat: 'Meat and seafood',
  beverages: 'Drinks',
  pantry: 'Pantry',
  other: 'Food',
};

const PLACEHOLDER = '/placeholder-food.svg';

export const endsIn = (until) => {
  const ms = new Date(until) - Date.now();
  if (!Number.isFinite(ms) || ms <= 0) return null;
  const mins = Math.max(1, Math.round(ms / 60000));
  if (mins < 60) return `Ends in ${mins}m`;
  const h = Math.floor(mins / 60);
  const m = mins % 60;
  if (h < 24) return m ? `Ends in ${h}h ${m}m` : `Ends in ${h}h`;
  return `Ends in ${Math.floor(h / 24)}d`;
};

const rwf = (n) => `RWF ${Number(n || 0).toLocaleString('en-US')}`;

const DealCard = ({ listing, priority }) => {
  const price = listing.pricing?.price ?? 0;
  const original = listing.pricing?.originalPrice;
  const ends = endsIn(listing.timeWindow?.availableUntil);
  const image = listing.images?.[0];
  const category = CATEGORY_NAME[listing.category] || 'Food';
  return (
    <article className="group relative h-full overflow-hidden rounded-3xl border border-fufu-border bg-surface shadow-[0_1px_0_rgba(15,61,46,0.04),0_14px_30px_-22px_rgba(15,61,46,0.35)] transition-[translate,box-shadow] duration-300 hover:-translate-y-1.5 hover:shadow-[0_26px_44px_-22px_rgba(15,61,46,0.5)]">
      <div className="relative aspect-[4/3] overflow-hidden bg-fufu-dim">
        <img
          src={optimizedImage(image, 640) || PLACEHOLDER}
          srcSet={optimizedSrcSet(image, [320, 480, 800])}
          sizes="(min-width: 1024px) 380px, (min-width: 640px) 45vw, 92vw"
          alt=""
          width="640"
          height="480"
          loading={priority ? 'eager' : 'lazy'}
          decoding="async"
          className="h-full w-full object-cover transition-transform duration-700 ease-out group-hover:scale-[1.06]"
          onError={(e) => {
            if (!e.currentTarget.src.endsWith(PLACEHOLDER)) e.currentTarget.src = PLACEHOLDER;
          }}
        />
        {ends && (
          <span className="absolute left-3 top-3 inline-flex items-center gap-1.5 rounded-full bg-moringa px-3 py-1.5 text-[13px] font-semibold text-yellow">
            <Clock className="h-3.5 w-3.5" aria-hidden="true" />
            {ends}
          </span>
        )}
      </div>
      <div className="p-5 sm:p-6">
        <p className="font-mono text-[12px] uppercase tracking-[0.16em] text-moringa-muted">
          {category}
        </p>
        <h3 className="mt-2 text-[1.25rem] font-bold leading-snug text-moringa">
          <Link
            to={`/shop/${listing.category || 'all'}/${listing._id}`}
            className="after:absolute after:inset-0 after:content-[''] focus-visible:outline-2 focus-visible:outline-offset-[-2px] focus-visible:outline-moringa"
          >
            {listing.title}
          </Link>
        </h3>
        {listing.business?.name && (
          <p className="mt-1 text-[15px] text-moringa-muted">{listing.business.name}</p>
        )}
        <p className="mt-3 flex items-baseline gap-3">
          <span className="font-display text-[2rem] leading-none text-moringa">{rwf(price)}</span>
          {original > price && (
            <span className="text-[15px] font-medium text-moringa-muted line-through">
              {rwf(original)}
            </span>
          )}
        </p>
      </div>
    </article>
  );
};

const SkeletonCard = () => (
  <div
    className="overflow-hidden rounded-3xl border border-fufu-border bg-surface"
    aria-hidden="true"
  >
    <div className="aspect-[4/3] animate-pulse bg-fufu-dim" />
    <div className="space-y-3 p-6">
      <div className="h-3 w-1/3 animate-pulse rounded bg-fufu-dim" />
      <div className="h-5 w-3/4 animate-pulse rounded bg-fufu-dim" />
      <div className="h-8 w-1/2 animate-pulse rounded bg-fufu-dim" />
    </div>
  </div>
);

/**
 * Real, live listings from the marketplace (the same public feed the Shop page reads), soonest-ending
 * first. Nothing here is a sample: when no shop has a deal live the section says so.
 */
const LiveDeals = () => {
  const [category, setCategory] = useState('');
  const [state, setState] = useState({ status: 'loading', listings: [] });

  useEffect(() => {
    let alive = true;
    setState((s) => ({ ...s, status: 'loading' }));
    api
      .get('/api/listings', {
        params: { limit: 12, ...(category ? { category } : {}) },
        silent: true,
      })
      .then(({ data }) => {
        if (!alive) return;
        const all = Array.isArray(data) ? data : data?.listings || [];
        const live = all
          .filter((l) => l?.title && l.status !== 'sold_out' && (l.inventory?.quantity ?? 1) > 0)
          .sort(
            (a, b) =>
              new Date(a.timeWindow?.availableUntil || 8.64e15) -
              new Date(b.timeWindow?.availableUntil || 8.64e15)
          )
          .slice(0, 3);
        setState({ status: 'ready', listings: live });
      })
      .catch(() => alive && setState({ status: 'error', listings: [] }));
    return () => {
      alive = false;
    };
  }, [category]);

  return (
    <div>
      <div
        role="group"
        aria-label="Filter deals by category"
        className="-mx-5 flex gap-2 overflow-x-auto px-5 pb-1 sm:mx-0 sm:flex-wrap sm:overflow-visible sm:px-0"
      >
        {CATEGORIES.map((c) => (
          <Pill
            key={c.key || 'all'}
            as="button"
            type="button"
            active={category === c.key}
            aria-pressed={category === c.key}
            onClick={() => setCategory(c.key)}
            className="shrink-0"
          >
            {c.label}
          </Pill>
        ))}
      </div>

      <div
        className={cx('mt-8 grid gap-5 sm:grid-cols-2 lg:grid-cols-3 lg:gap-6')}
        aria-live="polite"
      >
        {state.status === 'loading' && [0, 1, 2].map((i) => <SkeletonCard key={i} />)}
        {state.status === 'ready' &&
          state.listings.map((l, i) => (
            <Reveal key={l._id} variant="scale" delay={(i % 3) * 110} className="h-full">
              <DealCard listing={l} priority={i === 0} />
            </Reveal>
          ))}
      </div>

      {state.status !== 'loading' && state.listings.length === 0 && (
        <div className="mt-8 rounded-3xl border border-dashed border-moringa/30 bg-surface p-8 text-center sm:p-10">
          <p className="font-display text-[1.75rem] uppercase text-moringa">
            {state.status === 'error' ? 'Deals did not load' : 'No deals live right now'}
          </p>
          <p className="mx-auto mt-3 max-w-md text-base text-moringa-muted">
            {state.status === 'error'
              ? 'Check your connection and try again, or open the marketplace.'
              : 'Shops post new surplus every day. Open the marketplace to see everything on offer.'}
          </p>
          <Btn to={MARKETPLACE_PATH} variant="moringa" className="mt-6" arrow>
            Open the marketplace
          </Btn>
        </div>
      )}

      {state.listings.length > 0 && (
        <div className="mt-10">
          <Btn to={MARKETPLACE_PATH} variant="outline-dark" size="lg" arrow>
            See all deals
          </Btn>
        </div>
      )}
    </div>
  );
};

export default LiveDeals;
