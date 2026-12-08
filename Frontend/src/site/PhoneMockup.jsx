import React from 'react';
import {
  Bell,
  Heart,
  MapPin,
  Search,
  ShoppingBag,
  SlidersHorizontal,
  ChevronLeft,
} from 'lucide-react';
import { AppleLogo } from '@phosphor-icons/react';
import markYellow from '../assets/site/mark-yellow.svg';
import skewersPhoto from '../assets/site/jollof-skewers.jpg';
import jollofFishPhoto from '../assets/site/jollof-fish.jpg';
import jollofChickenPhoto from '../assets/site/jollof-chicken.jpg';
import { STORE_LINKS } from './config';
import { cx } from './ui';

/* budget:allow-small-text (see scripts/check-mobile-budget.mjs: these are drawings of the app, not page copy) */

/* Phone screens drawn in HTML, following the ChopNow mobile app (forest header, Anton headlines,
   mono eyebrows, cream cards). They are illustrations of the app, so they are hidden from screen readers;
   the text around them says everything that matters. */

export const PhoneFrame = ({ children, className }) => (
  <div
    aria-hidden="true"
    className={cx(
      'relative mx-auto w-[248px] rounded-[2.6rem] bg-forest p-[9px] shadow-[0_32px_60px_-24px_rgba(6,43,32,0.55)] ring-1 ring-black/10 sm:w-[272px]',
      className
    )}
  >
    <div className="relative h-[500px] overflow-hidden rounded-[2.1rem] bg-fufu sm:h-[548px]">
      {children}
    </div>
  </div>
);

const Wordmark = ({ className }) => (
  <span className={cx('inline-flex items-center gap-1.5', className)}>
    <img src={markYellow} alt="" width="18" height="18" className="h-[18px] w-[18px]" />
    <span className="text-[15px] font-extrabold leading-none tracking-tight text-fufu">
      ChopNow
    </span>
  </span>
);

/** The app's Home screen: forest header with search, then the "Ending soon" shelf. */
export const AppHomeScreen = () => (
  <div className="flex h-full flex-col">
    <div className="bg-moringa px-4 pb-4 pt-5">
      <div className="flex items-center justify-between">
        <Wordmark />
        <span className="flex items-center gap-1.5">
          <span className="flex h-7 w-7 items-center justify-center rounded-full border border-fufu/25 text-fufu">
            <Bell className="h-3.5 w-3.5" />
          </span>
          <span className="flex h-7 w-7 items-center justify-center rounded-full border border-fufu/25 text-fufu">
            <ShoppingBag className="h-3.5 w-3.5" />
          </span>
          <span className="flex h-7 w-7 items-center justify-center rounded-full bg-yellow text-[10px] font-extrabold text-moringa">
            KU
          </span>
        </span>
      </div>
      <p className="mt-3 flex items-center gap-1 font-mono text-[8px] uppercase tracking-[0.18em] text-yellow">
        <MapPin className="h-3 w-3" /> Pick up near
      </p>
      <p className="mt-0.5 text-[13px] font-bold text-fufu">Kimironko, Kigali</p>
      <div className="mt-3 flex items-center gap-2">
        <span className="flex h-9 flex-1 items-center gap-2 rounded-xl bg-fufu px-3 text-[11px] text-moringa-muted">
          <Search className="h-3.5 w-3.5 text-moringa" /> Search food and shops
        </span>
        <span className="flex h-9 w-9 items-center justify-center rounded-xl bg-yellow text-moringa">
          <SlidersHorizontal className="h-4 w-4" />
        </span>
      </div>
    </div>
    <div className="flex-1 overflow-hidden px-4 pt-4">
      <p className="font-mono text-[8px] uppercase tracking-[0.18em] text-pepper-deep">
        Good afternoon
      </p>
      <p className="mt-1 font-display text-[22px] uppercase leading-[0.98] text-moringa">
        Ready to rescue good food today?
      </p>
      <div className="mt-3 flex items-center justify-between">
        <p className="font-display text-[17px] uppercase text-moringa">Ending soon</p>
        <span className="text-[10px] font-bold text-moringa underline">See all</span>
      </div>
      <div className="mt-2 overflow-hidden rounded-2xl border border-fufu-border bg-surface">
        <div className="relative h-[82px] overflow-hidden">
          <img src={skewersPhoto} alt="" className="h-full w-full object-cover" />
          <span className="absolute left-2 top-2 rounded-full bg-moringa px-2 py-0.5 text-[8px] font-bold text-yellow">
            Ends in 1h 20m
          </span>
          <span className="absolute right-2 top-2 flex h-5 w-5 items-center justify-center rounded-full bg-surface text-moringa">
            <Heart className="h-3 w-3" />
          </span>
        </div>
        <div className="px-3 py-2">
          <p className="font-mono text-[7px] uppercase tracking-[0.14em] text-moringa-muted">
            Restaurant · Kimihurura
          </p>
          <p className="mt-0.5 text-[11px] font-bold text-moringa">
            Jollof rice and chicken skewers
          </p>
          <p className="mt-0.5 font-display text-[16px] text-moringa">
            RWF 2,500{' '}
            <span className="font-sans text-[9px] font-medium text-moringa-muted line-through">
              RWF 5,500
            </span>
          </p>
        </div>
      </div>
    </div>
  </div>
);

// A small stand-in for the pickup QR: three finder squares and a seeded pattern. It is decoration; a real
// code is generated per order in the app.
const QR_CELLS = (() => {
  const n = 21;
  let seed = 7;
  const cells = [];
  for (let y = 0; y < n; y += 1) {
    for (let x = 0; x < n; x += 1) {
      const finder = (x < 7 && y < 7) || (x > 13 && y < 7) || (x < 7 && y > 13);
      if (finder) continue;
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      if (seed % 100 < 46) cells.push([x, y]);
    }
  }
  return cells;
})();

const QrArt = () => (
  <svg
    viewBox="0 0 21 21"
    className="h-[78px] w-[78px] rounded-lg bg-fufu p-1.5"
    shapeRendering="crispEdges"
  >
    {[
      [0, 0],
      [14, 0],
      [0, 14],
    ].map(([x, y]) => (
      <g key={`${x}-${y}`}>
        <rect x={x} y={y} width="7" height="7" fill="#0F3D2E" />
        <rect x={x + 1} y={y + 1} width="5" height="5" fill="#FAF3E4" />
        <rect x={x + 2} y={y + 2} width="3" height="3" fill="#0F3D2E" />
      </g>
    ))}
    {QR_CELLS.map(([x, y]) => (
      <rect key={`${x}-${y}`} x={x} y={y} width="1" height="1" fill="#0F3D2E" />
    ))}
  </svg>
);

/** The app's order screen after payment: progress steps and the pickup code card. */
export const AppPickupScreen = () => (
  <div className="flex h-full flex-col">
    <div className="bg-moringa px-4 pb-4 pt-5">
      <div className="flex items-center justify-between">
        <span className="flex h-7 w-7 items-center justify-center rounded-full bg-fufu text-moringa">
          <ChevronLeft className="h-4 w-4" />
        </span>
        <span className="text-center">
          <Wordmark />
          <span className="mt-1 block font-mono text-[7px] uppercase tracking-[0.18em] text-yellow">
            Your order
          </span>
        </span>
        <span className="h-7 w-7" />
      </div>
    </div>
    <div className="flex-1 space-y-3 overflow-hidden px-4 pt-4">
      <div className="rounded-2xl border border-fufu-border bg-surface px-3 py-3">
        <div className="flex items-start justify-between">
          {['Paid', 'Confirmed', 'Prep', 'Ready', 'Picked up'].map((label, i) => (
            <span key={label} className="flex w-1/5 flex-col items-center gap-1">
              <span
                className={cx(
                  'h-3.5 w-3.5 rounded-full border-2',
                  i < 3 && 'border-moringa bg-moringa',
                  i === 3 && 'border-moringa bg-yellow',
                  i === 4 && 'border-fufu-border bg-surface'
                )}
              />
              <span
                className={cx(
                  'text-[7px] font-semibold',
                  i === 4 ? 'text-moringa-muted' : 'text-moringa'
                )}
              >
                {label}
              </span>
            </span>
          ))}
        </div>
      </div>
      <div className="flex items-center justify-between rounded-2xl bg-moringa px-4 py-4">
        <div>
          <p className="font-mono text-[7px] uppercase tracking-[0.2em] text-yellow">Pickup code</p>
          <p className="mt-1 font-display text-[28px] leading-none tracking-[0.04em] text-fufu">
            7B3E9A
          </p>
          <span className="mt-2 inline-block rounded-full bg-yellow px-2.5 py-1 text-[8px] font-bold text-moringa">
            Copy code
          </span>
        </div>
        <QrArt />
      </div>
      <div className="rounded-2xl border border-fufu-border bg-surface px-3 py-3">
        <p className="text-[11px] font-bold text-moringa">Kimihurura Kitchen</p>
        <p className="mt-0.5 text-[9px] text-moringa-muted">
          KG 9 Ave, Kimihurura · Pickup 6 to 8pm
        </p>
        <div className="mt-2 flex gap-2">
          <span className="flex-1 rounded-lg bg-moringa py-1.5 text-center text-[9px] font-bold text-fufu">
            Get directions
          </span>
          <span className="flex-1 rounded-lg border border-fufu-border bg-fufu py-1.5 text-center text-[9px] font-bold text-moringa">
            Call shop
          </span>
        </div>
      </div>
      <div className="rounded-2xl bg-yellow px-3 py-3">
        <p className="font-mono text-[7px] uppercase tracking-[0.18em] text-moringa">
          Your impact so far
        </p>
        <div className="mt-2 grid grid-cols-3 gap-2 text-moringa">
          {[
            ['3', 'meals'],
            ['1.2 kg', 'food saved'],
            ['2.1 kg', 'CO2e'],
          ].map(([big, label]) => (
            <span key={label}>
              <span className="block font-display text-[17px] leading-none">{big}</span>
              <span className="mt-1 block text-[8px] font-semibold">{label}</span>
            </span>
          ))}
        </div>
      </div>
    </div>
  </div>
);

/** The app's Welcome screen (what people see first): forest ground, tilted photos, big headline, three buttons. */
export const AppWelcomeScreen = () => (
  <div className="relative flex h-full flex-col overflow-hidden bg-moringa px-4 pb-5 pt-6">
    <span
      aria-hidden="true"
      className="pointer-events-none absolute -right-24 top-24 h-56 w-56 rounded-full border border-yellow/20"
    />
    <Wordmark />
    <div className="relative mt-4 h-[168px] sm:h-[182px]">
      <img
        src={jollofFishPhoto}
        alt=""
        className="absolute left-0 top-0 h-[104px] w-[62%] -rotate-[3deg] rounded-[14px] object-cover sm:h-[112px]"
      />
      <img
        src={jollofChickenPhoto}
        alt=""
        className="absolute right-0 top-[26px] h-[116px] w-[48%] rotate-[3deg] rounded-[14px] border-[3px] border-moringa object-cover sm:h-[126px]"
      />
      <span className="absolute bottom-0 left-2 rounded-md bg-pepper px-2 py-1 font-mono text-[8px] font-bold uppercase tracking-[0.1em] text-char">
        Up to 70% off
      </span>
    </div>
    <p className="mt-3 font-display text-[34px] uppercase leading-[0.96] text-fufu sm:text-[38px]">
      Good food,
      <br />
      not waste.
    </p>
    <p className="mt-2 text-[10.5px] leading-snug text-fufu/80">
      Surplus food from Kigali shops at great prices. Pick it up near you.
    </p>
    <div className="mt-auto space-y-2">
      <span className="flex h-9 items-center justify-center rounded-xl bg-yellow text-[11px] font-bold text-moringa">
        Create account
      </span>
      <span className="flex h-9 items-center justify-center rounded-xl border border-fufu/30 text-[11px] font-bold text-fufu">
        Log in
      </span>
      <span className="block text-center text-[10px] font-semibold text-yellow underline">
        Continue as guest
      </span>
    </div>
  </div>
);

/** Google Play's mark: four coloured faces of the triangle. */
export const GooglePlayMark = ({ className }) => (
  <svg viewBox="0 0 512 512" className={className} aria-hidden="true" focusable="false">
    <path fill="#00A0FF" d="M60 16 L60 496 L282 256 Z" />
    <path fill="#00F076" d="M60 16 L282 256 L352 195 Z" />
    <path fill="#FF3A44" d="M60 496 L282 256 L352 317 Z" />
    <path fill="#FFD500" d="M352 195 L452 256 L352 317 L282 256 Z" />
  </svg>
);

const Badge = ({ href, kicker, store, mark, label }) => {
  const inner = (
    <>
      {mark}
      <span className="flex flex-col text-left leading-none">
        <span className="text-[10px] font-medium uppercase tracking-[0.06em] text-white/80">
          {kicker}
        </span>
        <span className="mt-1 text-[19px] font-semibold tracking-tight text-white">{store}</span>
      </span>
    </>
  );
  const cls =
    'inline-flex h-[3.25rem] min-w-[10.5rem] items-center gap-3 rounded-[0.8rem] border border-white/35 bg-black px-4';
  return href ? (
    <a
      href={href}
      className={cx(cls, 'transition-colors hover:border-white/70')}
      rel="noopener"
      aria-label={label}
    >
      {inner}
    </a>
  ) : (
    <span className={cls} role="note" aria-label={`${label} (coming soon)`}>
      {inner}
    </span>
  );
};

/** App store badges. A store with no live page reads "Coming soon on ..." and is not a link. */
export const StoreBadges = ({ className }) => (
  <div className={cx('flex flex-wrap gap-3', className)}>
    <Badge
      href={STORE_LINKS.googlePlay}
      kicker={STORE_LINKS.googlePlay ? 'Get it on' : 'Coming soon on'}
      store="Google Play"
      label="Get ChopNow on Google Play"
      mark={<GooglePlayMark className="h-7 w-7 shrink-0" />}
    />
    <Badge
      href={STORE_LINKS.appStore}
      kicker={STORE_LINKS.appStore ? 'Download on the' : 'Coming soon on the'}
      store="App Store"
      label="Get ChopNow on the App Store"
      mark={<AppleLogo weight="fill" className="h-7 w-7 shrink-0 text-white" aria-hidden="true" />}
    />
  </div>
);
