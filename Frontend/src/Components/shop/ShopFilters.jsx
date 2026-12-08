import React, { useEffect, useRef, useState } from 'react';
import {
  Banknote,
  Check,
  ChevronDown,
  Clock,
  ListFilter,
  Loader2,
  LocateFixed,
  Minus,
  Plus,
  SlidersHorizontal,
  Star,
  Timer,
  X,
} from 'lucide-react';
import { useAppContext } from '../../context/AppContext';
import { getCategoryBackend } from '../../utils/transforms';
import { DEFAULT_FILTERS, SORT_OPTIONS, activeFilterCount, visibleDeals } from './filterLogic';

const fmt = (n) => `RWF ${Number(n).toLocaleString()}`;

const chipClass = (on) =>
  `flex h-10 shrink-0 cursor-pointer items-center gap-1.5 rounded-full border px-3.5 text-[13px] font-medium transition-colors ${
    on
      ? 'border-moringa bg-moringa text-fufu'
      : 'border-moringa/15 bg-surface text-char hover:border-moringa/40'
  }`;

/**
 * A popup under a chip. Positioned against the viewport (fixed), not inside
 * the chip row: the row scrolls sideways on phones and would clip it. It
 * follows its chip when the page scrolls or resizes (closing on scroll made it
 * vanish as soon as a slider got focus), and closes on Escape or an outside click.
 */
const Popover = ({ anchor, anchorEl, title, onClose, children, footer }) => {
  const ref = useRef(null);
  const [rect, setRect] = useState(anchor);
  const width = Math.min(340, window.innerWidth - 32);
  const left = Math.max(16, Math.min(rect.left, window.innerWidth - width - 16));

  useEffect(() => {
    const onKey = (e) => e.key === 'Escape' && onClose();
    // Clicks on the chip that opened it are left to the chip, which toggles it shut.
    const onDown = (e) =>
      ref.current && !ref.current.contains(e.target) && !anchorEl?.contains(e.target) && onClose();
    const follow = () => anchorEl && setRect(anchorEl.getBoundingClientRect());
    window.addEventListener('keydown', onKey);
    window.addEventListener('mousedown', onDown);
    window.addEventListener('resize', follow);
    window.addEventListener('scroll', follow, { passive: true, capture: true });
    return () => {
      window.removeEventListener('keydown', onKey);
      window.removeEventListener('mousedown', onDown);
      window.removeEventListener('resize', follow);
      window.removeEventListener('scroll', follow, { capture: true });
    };
  }, [onClose, anchorEl]);

  return (
    <div
      ref={ref}
      role="dialog"
      aria-label={title}
      className="fixed z-40 overflow-hidden rounded-2xl border border-moringa/10 bg-surface shadow-xl"
      style={{ top: rect.bottom + 8, left, width }}
    >
      <div className="flex items-center justify-between border-b border-moringa/10 px-5 py-4">
        <h2 className="text-base font-semibold text-char">{title}</h2>
        <button
          type="button"
          onClick={onClose}
          aria-label="Close"
          className="cursor-pointer text-moringa hover:opacity-70"
        >
          <X size={20} />
        </button>
      </div>
      <div className="px-5 py-5">{children}</div>
      {footer && (
        <div className="flex items-center justify-between border-t border-moringa/10 px-5 py-4">
          {footer}
        </div>
      )}
    </div>
  );
};

/** Two thumbs on one track: two range inputs stacked (styles: .dual-range in index.css). */
const DualRange = ({ min, max, step, value, onChange }) => {
  const [lo, hi] = value;
  const span = max - min || 1;
  const left = ((lo - min) / span) * 100;
  const right = ((hi - min) / span) * 100;
  return (
    <div>
      <div className="dual-range relative h-8">
        <div className="absolute inset-x-0 top-1/2 h-1.5 -translate-y-1/2 rounded-full bg-moringa/10" />
        <div
          className="absolute top-1/2 h-1.5 -translate-y-1/2 rounded-full bg-moringa"
          style={{ left: `${left}%`, width: `${right - left}%` }}
        />
        <input
          type="range"
          min={min}
          max={max}
          step={step}
          value={lo}
          aria-label="Minimum price"
          onChange={(e) => onChange([Math.min(Number(e.target.value), hi - step), hi])}
        />
        <input
          type="range"
          min={min}
          max={max}
          step={step}
          value={hi}
          aria-label="Maximum price"
          onChange={(e) => onChange([lo, Math.max(Number(e.target.value), lo + step)])}
        />
      </div>
      <div className="mt-2 flex justify-between text-[13px] font-semibold text-char">
        <span>{fmt(lo)}</span>
        <span>{fmt(hi)}</span>
      </div>
    </div>
  );
};

const RATINGS = [
  { value: 0, label: 'Any rating' },
  { value: 3, label: '3+ stars' },
  { value: 4, label: '4+ stars' },
  { value: 4.5, label: '4.5+ stars' },
];

/**
 * Filter chips under the category strip: All filters (sort), Price (range
 * slider), Open now, Ratings, Ending soon.
 */
// What the location button says (tooltip + screen readers) for each state.
const DISTANCE_TEXT = {
  idle: 'Show distances from me',
  locating: 'Finding you…',
  granted: 'Showing distances from you',
  denied: 'Location is blocked. Allow it in your browser settings to see distances.',
  unavailable: 'Could not get distances right now. Tap to try again.',
};

/**
 * Icon-only "show distances" button; its text shows on hover and focus. Asks
 * for location only when tapped (AppContext.requestNearby), then the cards get
 * a distance and "Distance (Nearest First)" can really sort by it.
 */
const DistanceButton = () => {
  const { locationStatus, requestNearby } = useAppContext();
  const status = DISTANCE_TEXT[locationStatus] ? locationStatus : 'idle';
  const on = status === 'granted';
  return (
    <div className="group/dist relative shrink-0">
      <button
        type="button"
        onClick={requestNearby}
        disabled={status === 'locating'}
        aria-label={DISTANCE_TEXT[status]}
        aria-pressed={on}
        className={`flex h-10 w-10 cursor-pointer items-center justify-center rounded-full border transition-colors disabled:cursor-wait ${
          on
            ? 'border-moringa bg-moringa text-fufu'
            : status === 'denied' || status === 'unavailable'
              ? 'border-pepper-dark/40 text-pepper-dark hover:border-pepper-dark'
              : 'border-moringa/15 text-char hover:border-moringa/40'
        }`}
      >
        {status === 'locating' ? (
          <Loader2 className="h-4 w-4 animate-spin" aria-hidden="true" />
        ) : (
          <LocateFixed className="h-4 w-4" aria-hidden="true" />
        )}
      </button>
      <span
        role="tooltip"
        className="pointer-events-none absolute right-0 top-full z-30 mt-2 w-max max-w-64 rounded-lg bg-char px-3 py-2 text-xs font-medium text-fufu opacity-0 shadow-lg transition-opacity group-hover/dist:opacity-100 group-focus-within/dist:opacity-100"
      >
        {DISTANCE_TEXT[status]}
      </span>
      <span className="sr-only" aria-live="polite">
        {status === 'idle' ? '' : DISTANCE_TEXT[status]}
      </span>
    </div>
  );
};

/* ─────────────── Phones: "Filter | Sort" link and the side panel ─────────────── */

const sheetChip = (on) =>
  `flex h-8 cursor-pointer items-center rounded-full border px-3 text-xs transition-colors ${
    on
      ? 'border-moringa bg-moringa font-semibold text-fufu'
      : 'border-moringa/20 bg-white text-char hover:border-moringa/50'
  }`;

/** One fold-out section of the panel: title with + / −. */
const Fold = ({ title, open, onToggle, children }) => (
  <section className="border-b border-moringa/10 py-3">
    <button
      type="button"
      onClick={onToggle}
      aria-expanded={open}
      className="flex w-full cursor-pointer items-center justify-between text-left"
    >
      <span className="text-sm font-semibold text-char">{title}</span>
      {open ? (
        <Minus className="h-4 w-4 text-moringa" aria-hidden="true" />
      ) : (
        <Plus className="h-4 w-4 text-moringa" aria-hidden="true" />
      )}
    </button>
    {open && <div className="pt-3">{children}</div>}
  </section>
);

/**
 * Filters and sort in a panel that slides in from the right (phones). Changes are a
 * draft until "Show N deals"; the number is worked out with the grid's own rules.
 */
const FilterPanel = ({ open, onClose, filters, setFilters, bounds, category }) => {
  const { products, searchQuery, locationStatus, requestNearby } = useAppContext();
  const [draft, setDraft] = useState(filters);
  const [folds, setFolds] = useState({
    sort: true,
    price: false,
    availability: false,
    rating: false,
    distance: false,
  });
  const step = bounds.max - bounds.min > 20000 ? 500 : 100;

  // Start from the live filters each time it opens.
  const [wasOpen, setWasOpen] = useState(open);
  if (open !== wasOpen) {
    setWasOpen(open);
    if (open) setDraft(filters);
  }

  useEffect(() => {
    if (!open) return undefined;
    const onKey = (e) => e.key === 'Escape' && onClose();
    document.addEventListener('keydown', onKey);
    const previous = document.body.style.overflow;
    document.body.style.overflow = 'hidden';
    return () => {
      document.removeEventListener('keydown', onKey);
      document.body.style.overflow = previous;
    };
  }, [open, onClose]);

  const set = (patch) => setDraft((d) => ({ ...d, ...patch }));
  const fold = (key) => () => setFolds((f) => ({ ...f, [key]: !f[key] }));
  const count = visibleDeals(
    products,
    { category, searchQuery, filters: draft },
    getCategoryBackend
  ).length;
  const price = draft.price || [bounds.min, bounds.max];
  const distanceText = DISTANCE_TEXT[locationStatus] || DISTANCE_TEXT.idle;

  return (
    <div
      className={`fixed inset-0 z-[60] md:hidden ${open ? 'visible' : 'pointer-events-none invisible'}`}
      aria-hidden={!open}
    >
      <div
        onClick={onClose}
        className={`absolute inset-0 bg-char/50 transition-opacity duration-300 ${open ? 'opacity-100' : 'opacity-0'}`}
      />
      <aside
        role="dialog"
        aria-modal="true"
        aria-label="Filters and sort"
        className={`absolute inset-y-0 right-0 flex w-[90vw] max-w-sm flex-col bg-white shadow-2xl transition-transform duration-300 ease-out ${
          open ? 'translate-x-0' : 'translate-x-full'
        }`}
      >
        <header className="flex items-center justify-between px-5 pb-2 pt-5">
          <h2 className="flex items-center gap-2 text-lg font-semibold tracking-tight text-moringa">
            <SlidersHorizontal className="h-4 w-4" aria-hidden="true" />
            Filters <span className="h-4 w-px bg-moringa" aria-hidden="true" /> Sort
          </h2>
          <button
            type="button"
            onClick={onClose}
            aria-label="Close filters"
            className="flex h-10 w-10 cursor-pointer items-center justify-center rounded-full text-moringa hover:bg-moringa/5"
          >
            <X className="h-5 w-5" strokeWidth={1.75} />
          </button>
        </header>

        <div className="flex-1 overflow-y-auto px-5">
          <Fold title="Sort by" open={folds.sort} onToggle={fold('sort')}>
            <div className="flex flex-wrap gap-2">
              {SORT_OPTIONS.map((o) => (
                <button
                  key={o}
                  type="button"
                  onClick={() => set({ sortBy: o })}
                  aria-pressed={draft.sortBy === o}
                  data-compact
                  className={sheetChip(draft.sortBy === o)}
                >
                  {o}
                </button>
              ))}
            </div>
          </Fold>

          <Fold title="Price" open={folds.price} onToggle={fold('price')}>
            <DualRange
              min={bounds.min}
              max={bounds.max}
              step={step}
              value={price}
              onChange={(v) => set({ price: v[0] <= bounds.min && v[1] >= bounds.max ? null : v })}
            />
          </Fold>

          <Fold title="Availability" open={folds.availability} onToggle={fold('availability')}>
            <div className="flex flex-wrap gap-2">
              <button
                type="button"
                onClick={() => set({ openNow: !draft.openNow })}
                aria-pressed={draft.openNow}
                data-compact
                className={sheetChip(draft.openNow)}
              >
                Open now
              </button>
              <button
                type="button"
                onClick={() => set({ endingSoon: !draft.endingSoon })}
                aria-pressed={draft.endingSoon}
                data-compact
                className={sheetChip(draft.endingSoon)}
              >
                Ending soon
              </button>
            </div>
          </Fold>

          <Fold title="Rating" open={folds.rating} onToggle={fold('rating')}>
            <div className="flex flex-wrap gap-2">
              {RATINGS.map((r) => (
                <button
                  key={r.value}
                  type="button"
                  onClick={() => set({ minRating: r.value })}
                  aria-pressed={draft.minRating === r.value}
                  data-compact
                  className={sheetChip(draft.minRating === r.value)}
                >
                  {r.label}
                </button>
              ))}
            </div>
          </Fold>

          <Fold title="Distance" open={folds.distance} onToggle={fold('distance')}>
            <button
              type="button"
              onClick={requestNearby}
              disabled={locationStatus === 'locating'}
              data-compact
              className={sheetChip(locationStatus === 'granted')}
            >
              {locationStatus === 'locating' ? (
                <Loader2 className="mr-1.5 h-4 w-4 animate-spin" aria-hidden="true" />
              ) : (
                <LocateFixed className="mr-1.5 h-4 w-4" aria-hidden="true" />
              )}
              {locationStatus === 'granted' ? 'Showing distances' : 'Show distances from me'}
            </button>
            {(locationStatus === 'denied' || locationStatus === 'unavailable') && (
              <p className="mt-2 text-xs text-pepper-text">{distanceText}</p>
            )}
          </Fold>
        </div>

        <footer className="flex gap-3 border-t border-moringa/10 px-5 pb-[max(1.5rem,calc(env(safe-area-inset-bottom)+0.75rem))] pt-4">
          <button
            type="button"
            onClick={() => setDraft(DEFAULT_FILTERS)}
            className="h-11 flex-1 cursor-pointer rounded-lg border border-moringa text-[13px] font-semibold text-moringa hover:bg-moringa/5"
          >
            Clear
          </button>
          <button
            type="button"
            onClick={() => {
              setFilters(draft);
              onClose();
            }}
            className="h-11 flex-[2] cursor-pointer rounded-lg bg-moringa text-[13px] font-semibold text-fufu hover:bg-moringa-dark"
          >
            Show {count} {count === 1 ? 'deal' : 'deals'}
          </button>
        </footer>
      </aside>
    </div>
  );
};

/** Phones: "All deals (N)" and the small "Filter | Sort" link that opens the panel. */
const MobileFilterBar = ({ filters, setFilters, bounds, category, title }) => {
  const [open, setOpen] = useState(false);
  const { products, searchQuery } = useAppContext();
  const total = visibleDeals(
    products,
    { category, searchQuery, filters },
    getCategoryBackend
  ).length;
  const active = activeFilterCount(filters);
  const close = React.useCallback(() => setOpen(false), []);
  return (
    <div className="border-b border-moringa/10 bg-white md:hidden">
      <div className="flex items-center justify-between gap-3 px-4 py-3">
        <h2 className="min-w-0 truncate text-[17px] font-semibold tracking-tight text-moringa">
          {title}
          <sup className="ml-1 text-xs font-medium text-moringa-muted">{total}</sup>
        </h2>
        <button
          type="button"
          onClick={() => setOpen(true)}
          aria-haspopup="dialog"
          className="flex shrink-0 cursor-pointer items-center gap-1.5 text-[13px] text-char"
        >
          <SlidersHorizontal className="h-4 w-4" aria-hidden="true" />
          Filter <span className="h-3.5 w-px bg-char" aria-hidden="true" /> Sort
          {active > 0 && (
            <span className="ml-0.5 flex h-5 min-w-5 items-center justify-center rounded-full bg-moringa px-1.5 text-xs text-fufu">
              {active}
            </span>
          )}
        </button>
      </div>
      <FilterPanel
        open={open}
        onClose={close}
        filters={filters}
        setFilters={setFilters}
        bounds={bounds}
        category={category}
      />
    </div>
  );
};

const ShopFilters = ({ filters, setFilters, bounds, category, title = 'All deals' }) => {
  const [open, setOpen] = useState(null); // { name, anchor }
  const [draftPrice, setDraftPrice] = useState(null);
  const step = bounds.max - bounds.min > 20000 ? 500 : 100;

  const toggle = (name) => (e) => {
    if (open?.name === name) return setOpen(null);
    if (name === 'price') setDraftPrice(filters.price || [bounds.min, bounds.max]);
    setOpen({ name, anchor: e.currentTarget.getBoundingClientRect(), el: e.currentTarget });
  };
  const close = React.useCallback(() => setOpen(null), []);
  const update = (patch) => setFilters((f) => ({ ...f, ...patch }));
  const count = activeFilterCount(filters);

  return (
    <>
      <MobileFilterBar
        filters={filters}
        setFilters={setFilters}
        bounds={bounds}
        category={category}
        title={title}
      />
      <div className="hidden bg-surface md:block">
        <div className="mx-auto flex max-w-[1440px] items-center gap-3 px-6 pb-3 pt-4 md:px-8 lg:px-12 xl:px-16">
          {/* Chips scroll sideways on phones; the location button stays put on the right. */}
          <div className="flex min-w-0 flex-1 gap-2.5 overflow-x-auto">
            <button
              type="button"
              onClick={toggle('all')}
              aria-expanded={open?.name === 'all'}
              className="flex h-10 shrink-0 cursor-pointer items-center gap-1.5 rounded-full bg-moringa/5 px-3.5 text-[13px] font-medium text-char hover:bg-moringa/10"
            >
              <ListFilter size={16} aria-hidden="true" />
              All filters
              {count > 0 && (
                <span className="flex h-5 min-w-5 items-center justify-center rounded-full bg-moringa px-1.5 text-xs text-fufu">
                  {count}
                </span>
              )}
            </button>

            <button
              type="button"
              onClick={toggle('price')}
              aria-expanded={open?.name === 'price'}
              className={chipClass(!!filters.price)}
            >
              <Banknote size={16} aria-hidden="true" />
              {filters.price ? `${fmt(filters.price[0])} – ${fmt(filters.price[1])}` : 'Price'}
              <ChevronDown size={14} aria-hidden="true" />
            </button>

            <button
              type="button"
              onClick={() => update({ openNow: !filters.openNow })}
              aria-pressed={filters.openNow}
              className={chipClass(filters.openNow)}
            >
              <Clock size={16} aria-hidden="true" />
              Open now
            </button>

            <button
              type="button"
              onClick={toggle('rating')}
              aria-expanded={open?.name === 'rating'}
              className={chipClass(filters.minRating > 0)}
            >
              <Star size={16} aria-hidden="true" />
              {filters.minRating > 0 ? `${filters.minRating}+ stars` : 'Ratings'}
              <ChevronDown size={14} aria-hidden="true" />
            </button>

            <button
              type="button"
              onClick={() => update({ endingSoon: !filters.endingSoon })}
              aria-pressed={filters.endingSoon}
              className={chipClass(filters.endingSoon)}
            >
              <Timer size={16} aria-hidden="true" />
              Ending soon
            </button>
          </div>
          <DistanceButton />
        </div>

        {open?.name === 'price' && draftPrice && (
          <Popover
            anchor={open.anchor}
            anchorEl={open.el}
            title="Price"
            onClose={close}
            footer={
              <>
                <button
                  type="button"
                  onClick={() => {
                    update({ price: null });
                    close();
                  }}
                  className="cursor-pointer text-base font-semibold text-moringa-muted hover:text-char"
                >
                  Reset
                </button>
                <button
                  type="button"
                  onClick={() => {
                    const full = draftPrice[0] <= bounds.min && draftPrice[1] >= bounds.max;
                    update({ price: full ? null : draftPrice });
                    close();
                  }}
                  className="cursor-pointer text-base font-semibold text-moringa hover:underline"
                >
                  Apply
                </button>
              </>
            }
          >
            <DualRange
              min={bounds.min}
              max={bounds.max}
              step={step}
              value={draftPrice}
              onChange={setDraftPrice}
            />
          </Popover>
        )}

        {open?.name === 'rating' && (
          <Popover anchor={open.anchor} anchorEl={open.el} title="Ratings" onClose={close}>
            <ul className="space-y-1">
              {RATINGS.map((r) => (
                <li key={r.value}>
                  <button
                    type="button"
                    onClick={() => {
                      update({ minRating: r.value });
                      close();
                    }}
                    aria-pressed={filters.minRating === r.value}
                    className="flex w-full cursor-pointer items-center justify-between rounded-lg px-3 py-2.5 text-left text-sm text-char hover:bg-moringa/5"
                  >
                    {r.label}
                    {filters.minRating === r.value && (
                      <Check size={18} className="text-moringa" aria-hidden="true" />
                    )}
                  </button>
                </li>
              ))}
            </ul>
          </Popover>
        )}

        {open?.name === 'all' && (
          <Popover
            anchor={open.anchor}
            anchorEl={open.el}
            title="Sort by"
            onClose={close}
            footer={
              <>
                <button
                  type="button"
                  onClick={() => {
                    setFilters(DEFAULT_FILTERS);
                    close();
                  }}
                  className="cursor-pointer text-base font-semibold text-moringa-muted hover:text-char"
                >
                  Reset all
                </button>
                <button
                  type="button"
                  onClick={close}
                  className="cursor-pointer text-base font-semibold text-moringa hover:underline"
                >
                  Done
                </button>
              </>
            }
          >
            <ul className="space-y-1">
              {SORT_OPTIONS.map((option) => (
                <li key={option}>
                  <button
                    type="button"
                    onClick={() => update({ sortBy: option })}
                    aria-pressed={filters.sortBy === option}
                    className="flex w-full cursor-pointer items-center justify-between rounded-lg px-3 py-2.5 text-left text-sm text-char hover:bg-moringa/5"
                  >
                    {option}
                    {filters.sortBy === option && (
                      <Check size={18} className="text-moringa" aria-hidden="true" />
                    )}
                  </button>
                </li>
              ))}
            </ul>
          </Popover>
        )}
      </div>
    </>
  );
};

export default ShopFilters;
