import React from 'react';
import { useOnScreen } from '../motion';

// What shops list, and what the site promises. Plain words, no claims beyond what the product does.
const ITEMS = [
  'Jollof rice',
  'Fresh bread',
  'Up to 70% off',
  'Fufu and soup',
  'Pickup near you',
  'Puff-puff',
  'MoMo and Airtel Money',
  'Grilled skewers',
  'Fruit and veg',
  'Made in Kigali',
];

const Copy = ({ dup = false }) => (
  <ul
    className={`flex shrink-0 items-center ${dup ? 'marquee-dup' : ''}`}
    aria-hidden={dup ? 'true' : undefined}
  >
    {ITEMS.map((item) => (
      <li
        key={item}
        className="flex items-center gap-6 whitespace-nowrap pr-6 font-display text-[1.375rem] uppercase leading-none tracking-[0.01em] text-moringa sm:gap-8 sm:pr-8 sm:text-[1.75rem]"
      >
        {item}
        <span className="h-2 w-2 shrink-0 rounded-full bg-moringa" aria-hidden="true" />
      </li>
    ))}
  </ul>
);

/** A slow, endless ribbon of food and promises under the hero. Pauses on hover and off screen. */
const MarqueeBand = () => {
  const [ref, active] = useOnScreen();
  return (
    <div
      ref={ref}
      data-active={active ? 'true' : 'false'}
      className="marquee overflow-hidden border-y border-moringa/15 bg-yellow py-4 sm:py-5"
    >
      <div className="marquee-track">
        <Copy />
        <Copy dup />
      </div>
    </div>
  );
};

export default MarqueeBand;
