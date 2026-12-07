import React, { useState } from 'react';
import { DesktopIcon } from '@phosphor-icons/react';
import { countryName, dateTime, flag } from '../../ui/format';
import RangePicker from '../../ui/RangePicker';
import { Card } from '../../ui/ui';
import { rangeToQuery, useAdminFetch } from '../../ui/data';
import { deviceIcon, deviceLabel } from './devices';

const PAGE = 50;
const COUNTRIES = ['RW', 'UG', 'KE', 'TZ', 'BI', 'CD', 'US', 'GB', 'FR', 'DE'];

const duration = (a, b) => {
  const s = Math.max(0, Math.round((new Date(b) - new Date(a)) / 1000));
  if (s < 60) return `${s}s`;
  if (s < 3600) return `${Math.floor(s / 60)}m ${s % 60}s`;
  return `${Math.floor(s / 3600)}h ${Math.floor((s % 3600) / 60)}m`;
};

const field =
  'rounded-lg border border-black/10 bg-white px-2 py-1.5 text-[12px] font-medium dark:border-white/10 dark:bg-[#131c19]';

/** Past visits: one row per session with the pages it went through, newest first. */
export default function VisitHistory() {
  const [range, setRange] = useState({ days: 7 });
  const [device, setDevice] = useState('');
  const [country, setCountry] = useState('');
  const [path, setPath] = useState('');
  const [page, setPage] = useState(0);
  const [open, setOpen] = useState(null);

  const qs = new URLSearchParams({ limit: PAGE, offset: page * PAGE });
  if (device) qs.set('device', device);
  if (country) qs.set('country', country);
  if (path.startsWith('/')) qs.set('path', path.trim());
  const { data, loading, error } = useAdminFetch(
    `/api/analytics/admin/visits?${rangeToQuery(range)}&${qs}`
  );
  const reset = (fn) => (v) => {
    setPage(0);
    fn(v);
  };

  return (
    <div className="flex flex-col gap-4">
      <div className="flex flex-wrap items-center gap-2">
        <RangePicker value={range} onChange={reset(setRange)} />
        <select
          aria-label="Device"
          value={device}
          onChange={(e) => reset(setDevice)(e.target.value)}
          className={field}
        >
          <option value="">All devices</option>
          <option value="mobile">Phone</option>
          <option value="tablet">Tablet</option>
          <option value="desktop">Laptop / desktop</option>
        </select>
        <select
          aria-label="Country"
          value={country}
          onChange={(e) => reset(setCountry)(e.target.value)}
          className={field}
        >
          <option value="">All countries</option>
          {COUNTRIES.map((c) => (
            <option key={c} value={c}>
              {countryName(c)}
            </option>
          ))}
        </select>
        <input
          aria-label="Visited page"
          value={path}
          onChange={(e) => reset(setPath)(e.target.value)}
          placeholder="Visited page, e.g. /shop"
          className={`${field} w-48 font-normal`}
        />
      </div>

      {error && (
        <p
          role="alert"
          className="rounded-lg bg-[#fde2e1] px-3 py-2 text-[#8a1c13] dark:bg-[#3a1512] dark:text-[#ffb4a8]"
        >
          Could not load visits: {error.message}
        </p>
      )}

      <Card title={data ? `${data.total.toLocaleString()} visits` : 'Visits'}>
        <div className={`overflow-x-auto transition-opacity ${loading ? 'opacity-60' : ''}`}>
          <table className="w-full min-w-[680px] text-left text-[12px]">
            <thead className="text-black/50 dark:text-white/50">
              <tr>
                <th className="pb-2 font-medium">When</th>
                <th className="pb-2 font-medium">Pages visited</th>
                <th className="pb-2 font-medium">Country</th>
                <th className="pb-2 font-medium">Device</th>
                <th className="pb-2 font-medium">Came from</th>
                <th className="pb-2 text-right font-medium">Time on site</th>
              </tr>
            </thead>
            <tbody>
              {data?.visits.map((v, i) => {
                const Icon = deviceIcon[v.device] ?? DesktopIcon;
                const key = `${v.startedAt}-${i}`;
                const expanded = open === key;
                return (
                  <tr
                    key={key}
                    className="border-t border-black/[0.06] align-top dark:border-white/[0.08]"
                  >
                    <td className="whitespace-nowrap py-2.5">
                      {dateTime(v.startedAt)}
                      <div className="mt-1 flex flex-wrap gap-1">
                        {v.returning && (
                          <span className="rounded-full bg-black/[0.06] px-1.5 text-[10px] dark:bg-white/10">
                            Returning
                          </span>
                        )}
                        {v.addedToCart && (
                          <span className="rounded-full bg-yellow/40 px-1.5 text-[10px] text-char dark:bg-yellow/20 dark:text-yellow">
                            Added to cart
                          </span>
                        )}
                        {v.checkout && (
                          <span className="rounded-full bg-mint px-1.5 text-[10px] text-moringa dark:bg-[#1f3a2c] dark:text-[#B9E07A]">
                            Reached checkout
                          </span>
                        )}
                      </div>
                    </td>
                    <td className="py-2.5">
                      <button
                        type="button"
                        onClick={() => setOpen(expanded ? null : key)}
                        className="cursor-pointer text-left"
                        aria-expanded={expanded}
                      >
                        <span className="font-medium">
                          {v.pages.length} page{v.pages.length === 1 ? '' : 's'}
                        </span>
                        <span className="text-black/50 dark:text-white/50">
                          {' '}
                          · {expanded ? 'hide' : 'show'} path
                        </span>
                      </button>
                      {expanded ? (
                        <ol className="mt-1.5 flex flex-wrap items-center gap-1">
                          {v.pages.map((p, j) => (
                            <li key={j} className="flex items-center gap-1">
                              {j > 0 && <span className="text-black/30 dark:text-white/30">→</span>}
                              <span className="rounded bg-black/[0.05] px-1.5 py-0.5 dark:bg-white/[0.08]">
                                {p}
                              </span>
                            </li>
                          ))}
                        </ol>
                      ) : (
                        <p className="max-w-[340px] truncate text-black/60 dark:text-white/60">
                          {v.pages.join(' → ')}
                        </p>
                      )}
                    </td>
                    <td className="whitespace-nowrap py-2.5">
                      {flag(v.country)} {countryName(v.country)}
                    </td>
                    <td className="whitespace-nowrap py-2.5">
                      <span className="inline-flex items-center gap-1.5">
                        <Icon size={14} /> {v.deviceName ?? deviceLabel[v.device] ?? 'Unknown'}
                      </span>
                      <p className="text-black/50 dark:text-white/50">
                        {[v.os, v.browser].filter(Boolean).join(' · ')}
                      </p>
                    </td>
                    <td className="py-2.5">
                      {v.referrer ?? (
                        <span className="text-black/40 dark:text-white/40">Direct</span>
                      )}
                    </td>
                    <td className="py-2.5 text-right tabular-nums">
                      {duration(v.startedAt, v.lastAt)}
                    </td>
                  </tr>
                );
              })}
            </tbody>
          </table>
          {data && !data.visits.length && (
            <p className="py-8 text-center text-black/50 dark:text-white/50">
              No visits match these filters.
            </p>
          )}
        </div>
        {data && data.total > PAGE && (
          <div className="mt-3 flex items-center justify-between text-[12px] text-black/60 dark:text-white/60">
            <span>
              {page * PAGE + 1}–{Math.min((page + 1) * PAGE, data.total)} of{' '}
              {data.total.toLocaleString()}
            </span>
            <div className="flex gap-2">
              <button
                type="button"
                disabled={page === 0}
                onClick={() => setPage((p) => p - 1)}
                className="cursor-pointer rounded-md border border-black/15 px-2 py-0.5 disabled:opacity-40 dark:border-white/15"
              >
                Previous
              </button>
              <button
                type="button"
                disabled={(page + 1) * PAGE >= data.total}
                onClick={() => setPage((p) => p + 1)}
                className="cursor-pointer rounded-md border border-black/15 px-2 py-0.5 disabled:opacity-40 dark:border-white/15"
              >
                Next
              </button>
            </div>
          </div>
        )}
      </Card>
    </div>
  );
}
