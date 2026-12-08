import React, { useEffect, useRef, useState } from 'react';
import { CalendarBlankIcon, CaretDownIcon, CheckIcon } from '@phosphor-icons/react';
import { presets, rangeLabel } from './range';

// Presets as rows, custom range tucked in the footer (Gameroo admin pattern).
export default function RangePicker({ value, onChange }) {
  const [open, setOpen] = useState(false);
  const [from, setFrom] = useState(value.from ?? '');
  const [to, setTo] = useState(value.to ?? '');
  const ref = useRef(null);

  useEffect(() => {
    if (!open) return undefined;
    const close = (e) => !ref.current?.contains(e.target) && setOpen(false);
    document.addEventListener('mousedown', close);
    return () => document.removeEventListener('mousedown', close);
  }, [open]);

  return (
    <div className="relative" ref={ref}>
      <button
        type="button"
        aria-expanded={open}
        onClick={() => setOpen((o) => !o)}
        className="inline-flex cursor-pointer items-center gap-1.5 rounded-lg border border-black/10 bg-white px-2.5 py-1.5 text-[12px] font-medium shadow-[0_1px_0_rgba(0,0,0,0.05)] hover:bg-black/[0.02] dark:border-white/10 dark:bg-[#131c19] dark:hover:bg-white/[0.04]"
      >
        <CalendarBlankIcon size={14} />
        {rangeLabel(value)}
        <CaretDownIcon size={11} weight="bold" />
      </button>
      {open && (
        <div className="absolute left-0 top-full z-30 mt-1 w-64 rounded-xl border border-black/10 bg-white p-1.5 text-[12px] shadow-xl dark:border-white/10 dark:bg-[#131c19]">
          {presets.map((p) => {
            const on = !value.from && value.days === p.days;
            return (
              <button
                key={p.days}
                type="button"
                onClick={() => {
                  onChange({ days: p.days });
                  setOpen(false);
                }}
                className="flex w-full cursor-pointer items-center justify-between rounded-lg px-2.5 py-2 text-left hover:bg-black/[0.04] dark:hover:bg-white/[0.06]"
              >
                {p.label}
                {on && <CheckIcon size={16} weight="bold" />}
              </button>
            );
          })}
          <form
            className="mt-1 border-t border-black/10 px-2.5 pb-1 pt-2.5 dark:border-white/10"
            onSubmit={(e) => {
              e.preventDefault();
              if (from && to && from <= to) {
                onChange({ from, to, days: 30 });
                setOpen(false);
              }
            }}
          >
            <p className="mb-2 font-medium">Custom range</p>
            <div className="flex items-center gap-2">
              <input
                type="date"
                value={from}
                max={to || undefined}
                onChange={(e) => setFrom(e.target.value)}
                aria-label="From"
                className="w-full rounded-md border border-black/15 bg-transparent px-1.5 py-1 dark:border-white/15"
              />
              <input
                type="date"
                value={to}
                min={from || undefined}
                onChange={(e) => setTo(e.target.value)}
                aria-label="To"
                className="w-full rounded-md border border-black/15 bg-transparent px-1.5 py-1 dark:border-white/15"
              />
            </div>
            <button
              type="submit"
              disabled={!from || !to || from > to}
              className="mt-2 w-full cursor-pointer rounded-lg bg-moringa py-1.5 font-medium text-fufu disabled:opacity-40"
            >
              Apply
            </button>
          </form>
        </div>
      )}
    </div>
  );
}
