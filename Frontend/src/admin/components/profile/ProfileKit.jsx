import React from 'react';
import { ArrowLeftIcon } from '@phosphor-icons/react';
import { Card } from '../../ui/ui';

/*
 * Full-page profile (a vendor or a rider) in the admin, in place of the old pop-ups:
 * a back link, a header with the person and their actions, then tabbed sections.
 */

export function ProfileShell({ backLabel, onBack, header, tabs, tab, onTab, children }) {
  return (
    <div className="flex flex-col gap-4">
      <button
        type="button"
        onClick={onBack}
        className="flex w-fit cursor-pointer items-center gap-1.5 text-[12px] font-medium text-black/60 hover:text-black dark:text-white/60 dark:hover:text-white"
      >
        <ArrowLeftIcon size={14} weight="bold" /> {backLabel}
      </button>
      {header}
      {tabs && (
        <div
          className="flex gap-1 overflow-x-auto border-b border-black/[0.08] dark:border-white/[0.1]"
          role="tablist"
        >
          {tabs.map((t) => (
            <button
              key={t.value}
              type="button"
              role="tab"
              aria-selected={tab === t.value}
              onClick={() => onTab(t.value)}
              className={`-mb-px shrink-0 cursor-pointer border-b-2 px-3 py-2 text-[13px] font-medium ${
                tab === t.value
                  ? 'border-moringa text-char dark:border-[#B9E07A] dark:text-white'
                  : 'border-transparent text-black/55 hover:text-black dark:text-white/55 dark:hover:text-white'
              }`}
            >
              {t.label}
              {t.count != null && (
                <span className="ml-1.5 rounded-full bg-black/[0.06] px-1.5 text-[11px] dark:bg-white/[0.1]">
                  {t.count}
                </span>
              )}
            </button>
          ))}
        </div>
      )}
      {children}
    </div>
  );
}

export function ProfileHeader({ image, initials, title, subtitle, badges, actions }) {
  return (
    <Card>
      <div className="flex flex-col gap-4 md:flex-row md:items-center md:justify-between">
        <div className="flex min-w-0 items-center gap-4">
          {image ? (
            <img
              src={image}
              alt=""
              className="h-16 w-16 shrink-0 rounded-xl border border-black/[0.06] object-cover dark:border-white/[0.1]"
            />
          ) : (
            <span className="flex h-16 w-16 shrink-0 items-center justify-center rounded-xl bg-moringa text-xl font-semibold text-yellow">
              {initials}
            </span>
          )}
          <div className="min-w-0">
            <h1 className="truncate text-[20px] font-semibold tracking-[-0.02em]">{title}</h1>
            {subtitle && (
              <p className="mt-0.5 text-[13px] text-black/60 dark:text-white/60">{subtitle}</p>
            )}
            {badges && <div className="mt-2 flex flex-wrap gap-1.5">{badges}</div>}
          </div>
        </div>
        {actions && <div className="flex flex-wrap gap-2">{actions}</div>}
      </div>
    </Card>
  );
}

const BADGE = {
  green: 'bg-[#d8f5e1] text-[#0a5c27] dark:bg-[#1f3a2c] dark:text-[#8fd4ac]',
  yellow: 'bg-[#fff1c2] text-[#6b4e00] dark:bg-[#3a3214] dark:text-[#f5d36b]',
  red: 'bg-[#fde2e1] text-[#8a1c13] dark:bg-[#3a1512] dark:text-[#ffb4a8]',
  grey: 'bg-black/[0.06] text-black/70 dark:bg-white/[0.1] dark:text-white/70',
  blue: 'bg-[#dcefe3] text-moringa dark:bg-[#1f3a2c] dark:text-[#B9E07A]',
};
export const Badge = ({ tone = 'grey', children }) => (
  <span className={`rounded-full px-2 py-0.5 text-[11px] font-semibold ${BADGE[tone]}`}>
    {children}
  </span>
);

/** Label / value rows inside a card. Empty values show a dash. */
export function Facts({ rows }) {
  return (
    <dl className="grid grid-cols-1 gap-x-6 gap-y-3 sm:grid-cols-2">
      {rows.filter(Boolean).map(([label, value, wide]) => (
        <div key={label} className={wide ? 'sm:col-span-2' : ''}>
          <dt className="text-[11px] font-medium uppercase tracking-wide text-black/45 dark:text-white/45">
            {label}
          </dt>
          <dd className="mt-0.5 break-words text-[13px]">
            {value === null || value === undefined || value === '' ? (
              <span className="text-black/35 dark:text-white/35">—</span>
            ) : (
              value
            )}
          </dd>
        </div>
      ))}
    </dl>
  );
}

export function Stat({ label, value }) {
  return (
    <Card>
      <p className="text-[12px] text-black/55 dark:text-white/55">{label}</p>
      <p className="mt-1 text-[20px] font-semibold tabular-nums">{value ?? '–'}</p>
    </Card>
  );
}

/** Simple table for the tabs (listings, orders, deliveries, payouts). */
export function MiniTable({ columns, rows, empty, loading }) {
  if (loading) return <p className="py-8 text-center text-black/50 dark:text-white/50">Loading…</p>;
  if (!rows?.length)
    return <p className="py-8 text-center text-black/50 dark:text-white/50">{empty}</p>;
  return (
    <div className="overflow-x-auto">
      <table className="w-full min-w-[560px] text-left text-[12px]">
        <thead className="text-black/50 dark:text-white/50">
          <tr>
            {columns.map((c) => (
              <th key={c.label} className={`pb-2 font-medium ${c.right ? 'text-right' : ''}`}>
                {c.label}
              </th>
            ))}
          </tr>
        </thead>
        <tbody>
          {rows.map((r, i) => (
            <tr
              key={r._id || i}
              className="border-t border-black/[0.06] align-top dark:border-white/[0.08]"
            >
              {columns.map((c) => (
                <td
                  key={c.label}
                  className={`py-2.5 pr-3 ${c.right ? 'text-right tabular-nums' : ''}`}
                >
                  {c.get(r)}
                </td>
              ))}
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}

export const actionBtn = (tone = 'neutral') =>
  `inline-flex cursor-pointer items-center gap-1.5 rounded-lg px-3 py-2 text-[12px] font-semibold transition-colors disabled:cursor-not-allowed disabled:opacity-50 ${
    {
      primary: 'bg-moringa text-white hover:bg-moringa-dark',
      danger:
        'border border-red-200 text-red-700 hover:bg-red-50 dark:border-red-900/50 dark:text-red-400 dark:hover:bg-red-950/40',
      neutral:
        'border border-black/10 bg-white hover:bg-black/[0.03] dark:border-white/10 dark:bg-[#131c19] dark:hover:bg-white/[0.05]',
    }[tone]
  }`;
