import React from 'react';
import { ArrowDownRightIcon, ArrowUpRightIcon, InfoIcon } from '@phosphor-icons/react';

/*
 * Admin UI kit, after the Gameroo admin: hairline-bordered white cards on a
 * light grey ground, small 12-13px type, dotted-underlined card titles.
 * ChopNow colours and Inter; every piece has a dark-mode look.
 */

export function Card({ title, action, className = '', children }) {
  return (
    <section
      className={`min-w-0 rounded-xl border border-black/[0.06] bg-white p-4 shadow-[0_1px_0_rgba(0,0,0,0.04)] dark:border-white/[0.08] dark:bg-[#131c19] dark:shadow-none ${className}`}
    >
      {(title || action) && (
        <div className="mb-3 flex items-center justify-between gap-3">
          {title && (
            <h2 className="text-[13px] font-semibold tracking-[-0.01em] underline decoration-black/20 decoration-dotted underline-offset-4 dark:decoration-white/25">
              {title}
            </h2>
          )}
          {action}
        </div>
      )}
      {children}
    </section>
  );
}

// Up/down arrow + signed percentage. Direction is in the icon and sign, not colour alone.
export function Delta({ value }) {
  if (value === null || value === undefined || !Number.isFinite(value))
    return <span className="text-[11px] text-black/40 dark:text-white/40">—</span>;
  const up = value >= 0;
  const Icon = up ? ArrowUpRightIcon : ArrowDownRightIcon;
  return (
    <span
      className={`inline-flex items-center gap-0.5 text-[11px] font-medium ${up ? 'text-[#0a7d32] dark:text-[#7ed99a]' : 'text-[#b42318] dark:text-[#ff9b8f]'}`}
    >
      <Icon size={11} weight="bold" aria-hidden="true" />
      {up ? '+' : '−'}
      {Math.abs(value * 100).toFixed(1)}%
    </span>
  );
}

export function Pill({ children, className = '' }) {
  return (
    <span
      className={`inline-flex items-center gap-1.5 rounded-lg border border-black/10 bg-white px-2.5 py-1.5 text-[12px] font-medium shadow-[0_1px_0_rgba(0,0,0,0.05)] dark:border-white/10 dark:bg-[#131c19] ${className}`}
    >
      {children}
    </span>
  );
}

export function LiveDot() {
  return (
    <span className="relative flex h-2 w-2" aria-hidden="true">
      <span className="absolute inline-flex h-full w-full animate-ping rounded-full bg-[#1aa34a] opacity-60" />
      <span className="relative inline-flex h-2 w-2 rounded-full bg-[#1aa34a]" />
    </span>
  );
}

// Plain-language explanation at the top of a page: what it is for.
export function PageIntro({ title, children, actions }) {
  return (
    <div className="flex flex-wrap items-start justify-between gap-3">
      <div className="max-w-[720px]">
        <h1 className="text-[18px] font-semibold tracking-[-0.03em]">{title}</h1>
        {children && (
          <p className="mt-1 text-[13px] leading-[1.45] text-black/60 dark:text-white/60">
            {children}
          </p>
        )}
      </div>
      {actions && <div className="flex flex-wrap gap-2">{actions}</div>}
    </div>
  );
}

// A small "how this works" note.
export function HelpBox({ children }) {
  return (
    <div className="flex gap-2.5 rounded-lg border border-mint bg-mint/40 px-3.5 py-2.5 text-[12px] leading-[1.45] text-moringa dark:border-white/10 dark:bg-white/[0.04] dark:text-white/80">
      <InfoIcon size={16} className="mt-px shrink-0" />
      <div>{children}</div>
    </div>
  );
}

// Segmented tabs (Live View "Right now / History", etc.).
export function Tabs({ value, onChange, options, label }) {
  return (
    <div
      className="flex gap-1 rounded-xl bg-black/[0.05] p-1 dark:bg-white/[0.06]"
      role="tablist"
      aria-label={label}
    >
      {options.map((o) => (
        <button
          key={o.value}
          type="button"
          role="tab"
          aria-selected={value === o.value}
          onClick={() => onChange(o.value)}
          className={`cursor-pointer rounded-lg px-3 py-1.5 text-[12px] font-medium ${value === o.value ? 'bg-white shadow-[0_1px_0_rgba(0,0,0,0.05)] dark:bg-white/[0.12]' : 'text-black/60 hover:bg-black/[0.04] dark:text-white/60 dark:hover:bg-white/[0.06]'}`}
        >
          {o.label}
        </button>
      ))}
    </div>
  );
}
