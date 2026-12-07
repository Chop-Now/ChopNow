import React, { useId } from 'react';
import {
  Area,
  CartesianGrid,
  ComposedChart,
  Line,
  LineChart,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from 'recharts';
import { longDate, shortDate } from './format';
import { chartColors, useAdminTheme } from './theme';

/*
 * Recharts, as in the Gameroo admin: the current period is a solid line with a
 * soft fill, the previous period dashed. ChopNow colours (Moringa / lime in
 * dark mode).
 */

function TrendTooltip({ active, payload, label, format, title, c, labelFormat }) {
  if (!active || !payload?.length) return null;
  const row = payload[0].payload;
  return (
    <div className="min-w-[170px] rounded-lg border border-black/10 bg-white px-3 py-2 text-[12px] shadow-lg dark:border-white/10 dark:bg-[#131c19]">
      <p className="mb-1.5 font-semibold">{title}</p>
      <div className="flex items-center gap-2">
        <span className="h-0.5 w-3" style={{ background: c.current }} aria-hidden="true" />
        <span className="text-black/60 dark:text-white/60">{labelFormat(label)}</span>
      </div>
      <p className="mb-1.5 pl-5 font-semibold">{format(row.value)}</p>
      {row.prevDate && (
        <>
          <div className="flex items-center gap-2">
            <span
              className="h-0 w-3 border-t-2 border-dashed"
              style={{ borderColor: c.previous }}
              aria-hidden="true"
            />
            <span className="text-black/60 dark:text-white/60">{labelFormat(row.prevDate)}</span>
          </div>
          <p className="pl-5 font-semibold">{format(row.prevValue)}</p>
        </>
      )}
    </div>
  );
}

export function Legend({ range }) {
  const { isDark } = useAdminTheme();
  const c = chartColors(isDark);
  if (!range) return null;
  const fmt = (a, b) => `${longDate(a)} – ${longDate(b)}`;
  return (
    <div className="mt-2 flex flex-wrap justify-center gap-x-6 gap-y-1 text-[11px] text-black/60 dark:text-white/60">
      <span className="flex items-center gap-2">
        <span className="h-0.5 w-4" style={{ background: c.current }} aria-hidden="true" />
        {fmt(range.from, range.to)}
      </span>
      {range.prevFrom && (
        <span className="flex items-center gap-2">
          <span
            className="w-4 border-t-2 border-dashed"
            style={{ borderColor: c.previous }}
            aria-hidden="true"
          />
          {fmt(range.prevFrom, range.prevTo)}
        </span>
      )}
    </div>
  );
}

// Current vs previous period for one metric. `series` rows: { date, ...metrics, prev? }.
export function TrendChart({
  series,
  pick,
  format,
  compactFormat = format,
  title,
  height = 220,
  range,
  // x-axis ticks and tooltip labels; defaults read `date` as YYYY-MM-DD
  xFormat = shortDate,
  labelFormat = (d) => longDate(`${d}T00:00:00Z`),
}) {
  const { isDark } = useAdminTheme();
  const c = chartColors(isDark);
  const data = series.map((d) => ({
    date: d.date,
    value: pick(d),
    prevValue: d.prev ? pick(d.prev) : null,
    prevDate: d.prev?.date,
  }));
  const fillId = `fill${useId().replace(/[^a-zA-Z0-9]/g, '')}`;
  const axis = { fontSize: 11, fill: c.axis };
  return (
    <div>
      <div style={{ height }}>
        <ResponsiveContainer width="100%" height="100%">
          <ComposedChart data={data} margin={{ top: 6, right: 8, bottom: 0, left: 0 }}>
            <defs>
              <linearGradient id={fillId} x1="0" y1="0" x2="0" y2="1">
                <stop offset="0%" stopColor={c.current} stopOpacity={0.14} />
                <stop offset="100%" stopColor={c.current} stopOpacity={0} />
              </linearGradient>
            </defs>
            <CartesianGrid vertical={false} stroke={c.grid} />
            <XAxis
              dataKey="date"
              tickFormatter={xFormat}
              tick={axis}
              axisLine={false}
              tickLine={false}
              minTickGap={24}
            />
            <YAxis
              tickFormatter={compactFormat}
              tick={axis}
              axisLine={false}
              tickLine={false}
              width={56}
            />
            <Tooltip
              content={
                <TrendTooltip format={format} title={title} c={c} labelFormat={labelFormat} />
              }
              cursor={{ stroke: c.cursor, strokeWidth: 1 }}
            />
            <Area
              type="monotone"
              dataKey="value"
              stroke="none"
              fill={`url(#${fillId})`}
              isAnimationActive={false}
            />
            <Line
              type="monotone"
              dataKey="prevValue"
              stroke={c.previous}
              strokeWidth={2}
              strokeDasharray="4 4"
              dot={false}
              activeDot={{ r: 4 }}
              isAnimationActive={false}
            />
            <Line
              type="monotone"
              dataKey="value"
              stroke={c.current}
              strokeWidth={2}
              dot={false}
              activeDot={{ r: 4, stroke: c.tooltipBg, strokeWidth: 2 }}
              isAnimationActive={false}
            />
          </ComposedChart>
        </ResponsiveContainer>
      </div>
      <Legend range={range} />
    </div>
  );
}

// Tiny trend line for stat cards (decorative: the number beside it carries the value).
export function Sparkline({ series, pick }) {
  const { isDark } = useAdminTheme();
  return (
    <div className="h-8 w-24" aria-hidden="true">
      <ResponsiveContainer width="100%" height="100%">
        <LineChart data={series.map((d) => ({ v: pick(d) }))}>
          <Line
            type="monotone"
            dataKey="v"
            stroke={chartColors(isDark).current}
            strokeWidth={1.5}
            dot={false}
            isAnimationActive={false}
          />
        </LineChart>
      </ResponsiveContainer>
    </div>
  );
}

// Ranked horizontal bars with the name and value beside each bar (doubles as the table view).
export function BarList({ items, format = (n) => n, label = (n) => n, empty = 'No data yet' }) {
  const { isDark } = useAdminTheme();
  if (!items?.length)
    return <p className="py-6 text-center text-[12px] text-black/50 dark:text-white/50">{empty}</p>;
  const max = Math.max(...items.map((i) => i.value), 1);
  return (
    <ul className="flex flex-col gap-2.5">
      {items.map((i) => (
        <li key={i.name} className="group">
          <div className="mb-1 flex items-baseline justify-between gap-3 text-[12px]">
            <span className="truncate">{label(i.name)}</span>
            <span className="shrink-0 font-medium tabular-nums">{format(i.value)}</span>
          </div>
          <div className="h-1.5 rounded-full bg-black/[0.05] dark:bg-white/[0.08]">
            <div
              className="h-full rounded-full transition-[width] duration-500 group-hover:opacity-80"
              style={{
                width: `${(i.value / max) * 100}%`,
                background: chartColors(isDark).current,
              }}
            />
          </div>
        </li>
      ))}
    </ul>
  );
}
