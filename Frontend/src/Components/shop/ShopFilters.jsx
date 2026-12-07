import React, { useEffect, useRef, useState } from 'react';
import { Banknote, Check, ChevronDown, Clock, ListFilter, Star, Timer, X } from 'lucide-react';
import { DEFAULT_FILTERS, SORT_OPTIONS, activeFilterCount } from './filterLogic';

const fmt = (n) => `RWF ${Number(n).toLocaleString()}`;

const chipClass = (on) =>
  `flex h-11 shrink-0 cursor-pointer items-center gap-2 rounded-full border px-4 text-sm font-medium transition-colors ${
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
      <div className="mt-3 flex justify-between text-sm font-semibold text-char">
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
const ShopFilters = ({ filters, setFilters, bounds }) => {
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
    <div className="border-b border-moringa/10 bg-surface">
      <div className="mx-auto flex max-w-[1440px] gap-3 overflow-x-auto px-6 py-4 md:px-8 lg:px-12 xl:px-16">
        <button
          type="button"
          onClick={toggle('all')}
          aria-expanded={open?.name === 'all'}
          className="flex h-11 shrink-0 cursor-pointer items-center gap-2 rounded-full bg-moringa/5 px-4 text-sm font-medium text-char hover:bg-moringa/10"
        >
          <ListFilter size={18} aria-hidden="true" />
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
          <Banknote size={18} aria-hidden="true" />
          {filters.price ? `${fmt(filters.price[0])} – ${fmt(filters.price[1])}` : 'Price'}
          <ChevronDown size={16} aria-hidden="true" />
        </button>

        <button
          type="button"
          onClick={() => update({ openNow: !filters.openNow })}
          aria-pressed={filters.openNow}
          className={chipClass(filters.openNow)}
        >
          <Clock size={18} aria-hidden="true" />
          Open now
        </button>

        <button
          type="button"
          onClick={toggle('rating')}
          aria-expanded={open?.name === 'rating'}
          className={chipClass(filters.minRating > 0)}
        >
          <Star size={18} aria-hidden="true" />
          {filters.minRating > 0 ? `${filters.minRating}+ stars` : 'Ratings'}
          <ChevronDown size={16} aria-hidden="true" />
        </button>

        <button
          type="button"
          onClick={() => update({ endingSoon: !filters.endingSoon })}
          aria-pressed={filters.endingSoon}
          className={chipClass(filters.endingSoon)}
        >
          <Timer size={18} aria-hidden="true" />
          Ending soon
        </button>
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
  );
};

export default ShopFilters;
