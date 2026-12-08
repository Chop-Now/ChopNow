import React, { useEffect, useState } from 'react';
import { DesktopIcon } from '@phosphor-icons/react';
import { deviceIcon, deviceLabel } from './devices';
import { BarList } from '../../ui/charts';
import { countryName, flag } from '../../ui/format';
import { Card, HelpBox, LiveDot, Tabs } from '../../ui/ui';
import { useLiveVisitors } from '../../ui/data';
import VisitHistory from './VisitHistory';

function useNow() {
  const [now, setNow] = useState(() => Date.now());
  useEffect(() => {
    const t = setInterval(() => setNow(Date.now()), 1000);
    return () => clearInterval(t);
  }, []);
  return now;
}

const since = (ms) => {
  const s = Math.max(0, Math.floor(ms / 1000));
  if (s < 60) return `${s}s`;
  if (s < 3600) return `${Math.floor(s / 60)}m ${s % 60}s`;
  return `${Math.floor(s / 3600)}h ${Math.floor((s % 3600) / 60)}m`;
};

/** Website admin: who is on the website now, and past visits. Not in the shop dashboard. */
const LiveView = () => {
  const [tab, setTab] = useState('now');
  return (
    <div className="flex flex-col gap-4">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <h1 className="flex items-center gap-2 text-[18px] font-semibold tracking-[-0.03em]">
          <LiveDot /> Live View
        </h1>
        <Tabs
          label="Live View"
          value={tab}
          onChange={setTab}
          options={[
            { value: 'now', label: 'Right now' },
            { value: 'history', label: 'History' },
          ]}
        />
      </div>
      <p className="-mt-2 max-w-[720px] text-[13px] text-black/60 dark:text-white/60">
        {tab === 'now'
          ? 'Who is on the ChopNow website right now and which page they are looking at. Updates by itself, no need to refresh.'
          : 'Past visits, newest first: the pages each visitor went through, where they came from and whether they added to cart or reached checkout.'}
      </p>
      {tab === 'now' ? <LiveNow /> : <VisitHistory />}
    </div>
  );
};

function LiveNow() {
  const live = useLiveVisitors();
  const now = useNow();
  const list = (key) => live?.[key]?.map((d) => ({ name: d.name, value: d.count }));

  return (
    <div className="flex flex-col gap-4">
      <div className="grid gap-4 md:grid-cols-3 xl:grid-cols-5 [&>*]:min-w-0">
        <Card title="Visitors right now">
          <p className="text-[40px] font-semibold leading-none tracking-[-0.04em] tabular-nums">
            {live ? live.count : '–'}
          </p>
          <p className="mt-2 text-[12px] text-black/50 dark:text-white/50">Updates in real time</p>
        </Card>
        <Card title="Pages being viewed">
          <BarList items={list('pages')} empty="No one online" />
        </Card>
        <Card title="Devices">
          <BarList
            items={list('devices')}
            label={(n) => deviceLabel[n] ?? n}
            empty="No one online"
          />
        </Card>
        <Card title="Device models">
          <BarList items={list('models')} empty="No one online" />
        </Card>
        <Card title="Countries">
          <BarList
            items={list('countries')}
            label={(c) => `${flag(c)}  ${countryName(c)}`}
            empty="No one online"
          />
        </Card>
      </div>

      <Card title="Active visitors">
        {!live?.visitors.length ? (
          <p className="py-8 text-center text-black/50 dark:text-white/50">
            No visitors on the website right now.
          </p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full min-w-[680px] text-left text-[12px]">
              <thead className="text-black/50 dark:text-white/50">
                <tr>
                  <th className="pb-2 font-medium">Page</th>
                  <th className="pb-2 font-medium">Country</th>
                  <th className="pb-2 font-medium">Device</th>
                  <th className="pb-2 font-medium">Browser</th>
                  <th className="pb-2 text-right font-medium">On site</th>
                </tr>
              </thead>
              <tbody>
                {live.visitors.map((v, i) => {
                  const Icon = deviceIcon[v.device] ?? DesktopIcon;
                  return (
                    <tr
                      key={`${v.since}-${i}`}
                      className="border-t border-black/[0.06] dark:border-white/[0.08]"
                    >
                      <td className="max-w-[320px] truncate py-2 font-medium">{v.path}</td>
                      <td className="py-2">
                        {flag(v.country)} {countryName(v.country)}
                      </td>
                      <td className="py-2">
                        <span className="inline-flex items-center gap-1.5">
                          <Icon size={14} /> {v.deviceName ?? deviceLabel[v.device ?? 'Unknown']}
                        </span>
                        {v.os && <p className="text-black/50 dark:text-white/50">{v.os}</p>}
                      </td>
                      <td className="py-2">{v.browser ?? 'Unknown'}</td>
                      <td className="py-2 text-right tabular-nums">{since(now - v.since)}</td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        )}
      </Card>
      <HelpBox>
        Visitors are anonymous: no names, emails or IP addresses are kept. Country comes from the
        network in front of our server, so it can show as Unknown. Laptops and desktops look the
        same to a browser, so they are grouped. Dashboard pages are not counted.
      </HelpBox>
    </div>
  );
}

export default LiveView;
