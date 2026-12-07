import React, { useState } from 'react';
import {
  ClockIcon,
  PackageIcon,
  ScalesIcon,
  StorefrontIcon,
  ArrowCounterClockwiseIcon,
  WalletIcon,
} from '@phosphor-icons/react';
import StatsGrid from './StatsGrid';
import ChartSection from './ChartSection';
import TableSection from './TableSection';
import DisputesTable from './DisputesTable';
import ActivityFeed from './ActivityFeed';
import DataAuditCard from './DataAuditCard';
import MoneyBreakdown from './MoneyBreakdown';
import { useAdminMode } from '../../context/AdminModeContext';
import { TrendChart, BarList } from '../../ui/charts';
import { change, money, num, percent, countryName, flag } from '../../ui/format';
import RangePicker from '../../ui/RangePicker';
import { Card, Delta, LiveDot, Pill, Tabs } from '../../ui/ui';
import { rangeToQuery, useAdminFetch, useLiveVisitors } from '../../ui/data';

// Change against the previous period of the same length. "New" when there was nothing
// before to compare with (a dash looked like the trend was missing).
function Trend({ cur, prev }) {
  if (!prev && cur > 0)
    return (
      <span className="rounded-full bg-[#d8f5e1] px-1.5 text-[10px] font-semibold text-[#0a5c27] dark:bg-[#1f3a2c] dark:text-[#8fd4ac]">
        New
      </span>
    );
  return <Delta value={change(cur, prev)} />;
}

const compareLabel = (r) =>
  r?.from && r?.to ? 'vs the same length of time before' : `vs the previous ${r?.days ?? 30} days`;

const tabClass = (on) =>
  `min-w-0 cursor-pointer rounded-lg px-3 py-2 text-left transition-colors ${on ? 'bg-black/[0.05] dark:bg-white/[0.08]' : 'hover:bg-black/[0.03] dark:hover:bg-white/[0.04]'}`;
const tabTitle =
  'text-[12px] font-semibold underline decoration-black/20 decoration-dotted underline-offset-4 dark:decoration-white/25';

function KpiTabs({ kpis, selected, onSelect, value, delta }) {
  return (
    <div
      className="-mx-1 mb-4 grid grid-cols-2 gap-1 lg:grid-cols-4 [&>*]:min-w-0"
      role="tablist"
      aria-label="Metric"
    >
      {kpis.map((k) => (
        <button
          key={k.key}
          type="button"
          role="tab"
          aria-selected={selected === k.key}
          onClick={() => onSelect(k.key)}
          className={tabClass(selected === k.key)}
        >
          <p className={tabTitle} title={k.help}>
            {k.label}
          </p>
          <p className="mt-1 flex flex-wrap items-baseline gap-x-2 text-[15px] font-semibold tabular-nums">
            {value(k)}
            {delta && delta(k)}
          </p>
        </button>
      ))}
    </div>
  );
}

// ---------------------------------------------------------------------------
// Website admin home
// ---------------------------------------------------------------------------
const siteKpis = [
  {
    key: 'sales',
    label: 'Food sales',
    help: 'Items subtotal of paid orders placed in the period (delivery fees and cancelled orders not included)',
    format: (n) => money(n),
    compact: (n) => money(n, true),
    pick: (d) => d.sales,
  },
  {
    key: 'sessions',
    label: 'Website visits',
    help: 'Visits to the website (a visit ends after 30 minutes without activity)',
    format: (n) => num(n),
    compact: (n) => num(n, true),
    pick: (d) => d.sessions,
  },
  {
    key: 'orders',
    label: 'Orders',
    help: 'Paid orders placed in the period, all apps',
    format: (n) => num(n),
    compact: (n) => num(n, true),
    pick: (d) => d.orders,
  },
  {
    key: 'conversion',
    label: 'Conversion rate',
    help: 'Orders divided by website visits',
    format: percent,
    compact: (n) => `${Math.round(n * 100)}%`,
    pick: (d) => d.conversion,
  },
];

const deviceLabel = { mobile: 'Phone', tablet: 'Tablet', desktop: 'Laptop / desktop', tv: 'TV' };

function SiteOverview({ onNavigate }) {
  const [range, setRange] = useState({ days: 30 });
  const [selected, setSelected] = useState('sales');
  const { data, loading, error } = useAdminFetch(
    `/api/analytics/admin/site-stats?${rangeToQuery(range)}`
  );
  const live = useLiveVisitors();
  const kpi = siteKpis.find((k) => k.key === selected);
  const q = data?.queue;
  const go = (page) => () => onNavigate?.(page);

  const queue = q
    ? [
        {
          n: q.ordersToFulfil,
          label: 'orders to fulfil',
          icon: PackageIcon,
          page: 'pending-orders',
        },
        {
          n: q.awaitingPayment,
          label: 'awaiting payment',
          icon: ClockIcon,
          page: 'all-orders',
          hideZero: true,
        },
        {
          n: q.vendorApplications,
          label: 'vendor applications',
          icon: StorefrontIcon,
          page: 'vendor-approval',
        },
        { n: q.openDisputes, label: 'open problems', icon: ScalesIcon, page: 'complaints' },
        { n: q.payoutRequests, label: 'payout requests', icon: WalletIcon, page: 'payouts' },
        {
          n: q.refundsToSend,
          label: 'refunds to send',
          icon: ArrowCounterClockwiseIcon,
          page: 'refunds',
          hideZero: true,
        },
      ].filter((i) => !(i.hideZero && !i.n))
    : [];

  return (
    <div className="flex flex-col gap-4">
      <div className="flex flex-wrap items-center gap-2">
        <RangePicker value={range} onChange={setRange} />
        <button type="button" onClick={go('live')} className="cursor-pointer">
          <Pill className="hover:bg-black/[0.02] dark:hover:bg-white/[0.04]">
            <LiveDot /> {live ? live.count : '–'} on the website now
          </Pill>
        </button>
      </div>

      {error && (
        <p
          role="alert"
          className="rounded-lg bg-[#fde2e1] px-3 py-2 text-[#8a1c13] dark:bg-[#3a1512] dark:text-[#ffb4a8]"
        >
          Could not load stats: {error.message}
        </p>
      )}

      <Card className={`transition-opacity ${loading && data ? 'opacity-60' : ''}`}>
        <KpiTabs
          kpis={siteKpis}
          selected={selected}
          onSelect={setSelected}
          value={(k) => (data ? k.format(data.current[k.key]) : '–')}
          delta={(k) => data && <Trend cur={data.current[k.key]} prev={data.previous[k.key]} />}
        />
        {data ? (
          <TrendChart
            series={data.series}
            pick={kpi.pick}
            format={kpi.format}
            compactFormat={kpi.compact}
            title={kpi.label}
            range={data.range}
            height={240}
          />
        ) : (
          <div className="h-[260px]" />
        )}
      </Card>

      {queue.length > 0 && (
        <div className="flex flex-wrap gap-2">
          {queue.map(({ n, label, icon: Icon, page }) => (
            <button key={label} type="button" onClick={go(page)} className="cursor-pointer">
              <Pill className="hover:bg-black/[0.02] dark:hover:bg-white/[0.04]">
                <Icon size={15} /> {n} {label}
              </Pill>
            </button>
          ))}
        </div>
      )}

      {data && (
        <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4 [&>*]:min-w-0">
          {[
            ['Average order value', 'aov', money],
            ['Visitors', 'visitors', num],
            ['New sign-ups', 'newUsers', num],
            ['Returning customer rate', 'returningRate', percent],
          ].map(([title, key, fmt]) => (
            <Card key={key} title={title}>
              <p className="flex flex-wrap items-baseline gap-x-2 text-[20px] font-semibold tabular-nums">
                {fmt(data.current[key])}
                <Trend cur={data.current[key]} prev={data.previous[key]} />
              </p>
              <p className="mt-1 text-[11px] text-black/45 dark:text-white/45">
                {compareLabel(range)}
              </p>
            </Card>
          ))}
        </div>
      )}

      {data && (
        <div className="grid gap-4 md:grid-cols-2 xl:grid-cols-4 [&>*]:min-w-0">
          <Card title="Top pages">
            <BarList
              items={data.topPages.map((d) => ({ name: d.name, value: d.sessions }))}
              empty="No visits yet"
            />
          </Card>
          <Card title="Came from">
            <BarList
              items={data.referrers.map((d) => ({ name: d.name, value: d.sessions }))}
              label={(n) => (n === 'Unknown' ? 'Direct' : n)}
              empty="No visits yet"
            />
          </Card>
          <Card title="Devices">
            <BarList
              items={data.devices.map((d) => ({ name: d.name, value: d.sessions }))}
              label={(n) => deviceLabel[n] ?? n}
              empty="No visits yet"
            />
          </Card>
          <Card title="Countries">
            <BarList
              items={data.countries.map((d) => ({ name: d.name, value: d.sessions }))}
              label={(c) => `${flag(c)}  ${countryName(c)}`}
              empty="No visits yet"
            />
          </Card>
        </div>
      )}

      <MoneyBreakdown />

      <div>
        <h2 className="mb-2 text-[13px] font-semibold text-black/60 dark:text-white/60">
          All-time platform totals
        </h2>
        <StatsGrid />
      </div>

      <ChartSection />

      <div className="grid grid-cols-1 items-stretch gap-4 xl:grid-cols-3">
        <div className="h-full xl:col-span-2">
          <DisputesTable onNavigate={onNavigate} />
        </div>
        <div className="h-full">
          <ActivityFeed onNavigate={onNavigate} />
        </div>
      </div>

      <DataAuditCard />
    </div>
  );
}

// ---------------------------------------------------------------------------
// Shop (vendor) home
// ---------------------------------------------------------------------------
const shopKpis = [
  {
    key: 'totalSales',
    label: 'Sales',
    help: 'What your shop receives for completed orders (delivery fees not included)',
    format: (n) => money(n),
    compact: (n) => money(n, true),
    pick: (d) => d.sales,
  },
  {
    key: 'completedOrders',
    label: 'Completed orders',
    help: 'Orders picked up or delivered',
    format: (n) => num(n),
    compact: (n) => num(n, true),
    pick: (d) => d.orders,
  },
];

function ShopOverview({ onNavigate }) {
  const [range, setRange] = useState('week');
  const [selected, setSelected] = useState('totalSales');
  const { data, loading, error } = useAdminFetch(`/api/analytics/business/series?range=${range}`);
  const kpi = shopKpis.find((k) => k.key === selected);
  const series = (data?.buckets || []).map((b) => ({ ...b, date: b.label }));

  return (
    <div className="flex flex-col gap-4">
      <Card className={`transition-opacity ${loading && data ? 'opacity-60' : ''}`}>
        <div className="mb-3 flex flex-wrap items-center justify-between gap-2">
          <h2 className="text-[13px] font-semibold">Your sales</h2>
          <Tabs
            label="Period"
            value={range}
            onChange={setRange}
            options={[
              { value: 'week', label: 'This week' },
              { value: 'month', label: 'This month' },
              { value: 'year', label: '12 months' },
            ]}
          />
        </div>
        {error && (
          <p role="alert" className="mb-3 text-[#8a1c13] dark:text-[#ffb4a8]">
            Could not load your sales: {error.message}
          </p>
        )}
        <KpiTabs
          kpis={shopKpis}
          selected={selected}
          onSelect={setSelected}
          value={(k) => (data ? k.format(data[k.key]) : '–')}
          delta={(k) => data?.previous && <Trend cur={data[k.key]} prev={data.previous[k.key]} />}
        />
        <p className="-mt-2 mb-3 text-[11px] text-black/45 dark:text-white/45">
          {range === 'week'
            ? 'Compared with the 7 days before'
            : range === 'month'
              ? 'Compared with last month'
              : 'Compared with the 12 months before'}
        </p>
        {data ? (
          <TrendChart
            series={series}
            pick={kpi.pick}
            format={kpi.format}
            compactFormat={kpi.compact}
            title={kpi.label}
            height={220}
            xFormat={(d) => d}
            labelFormat={(d) => d}
          />
        ) : (
          <div className="h-[240px]" />
        )}
      </Card>

      <StatsGrid />
      <ChartSection />
      <TableSection onNavigate={onNavigate} />
    </div>
  );
}

const Content = ({ onNavigate }) => {
  const { adminMode } = useAdminMode();
  return adminMode === 'website' ? (
    <SiteOverview onNavigate={onNavigate} />
  ) : (
    <ShopOverview onNavigate={onNavigate} />
  );
};

export default Content;
