import React from 'react';
import { Link } from 'react-router-dom';
import { motion } from 'motion/react';
import {
  Ban,
  Check,
  CircleX,
  Gift,
  HandHeart,
  SlidersHorizontal,
  TicketPercent,
} from 'lucide-react';

// ChopNow vs. buying the same food at full price. Keep every row true of
// ChopNow today: no promised features.
const rows = [
  { Icon: SlidersHorizontal, label: 'Bakeries, restaurants and grocers in one place' },
  { Icon: HandHeart, label: 'Every order keeps good food out of the bin' },
  { Icon: Ban, label: 'No wasted trips: see what is left before you go' },
  { Icon: TicketPercent, label: 'Up to 70% off the usual price' },
  { Icon: Gift, label: 'See the food and CO2e you have saved' },
];

const Yes = () => (
  <span className="mx-auto flex h-8 w-8 items-center justify-center rounded-full bg-moringa">
    <Check size={18} strokeWidth={3} className="text-fufu" aria-hidden="true" />
    <span className="sr-only">Yes</span>
  </span>
);

const No = () => (
  <span className="mx-auto flex justify-center">
    <CircleX size={32} strokeWidth={1.75} className="text-moringa-muted" aria-hidden="true" />
    <span className="sr-only">No</span>
  </span>
);

const WhyChopNow = () => (
  <section
    id="whyChopNow"
    className="bg-moringa/5 px-5 py-16 md:py-24"
    aria-labelledby="why-chopnow"
  >
    <div className="mx-auto grid max-w-6xl items-center gap-12 lg:grid-cols-[0.8fr_1.2fr] lg:gap-16">
      <motion.div
        className="text-center lg:text-left"
        initial={{ y: 20, opacity: 0 }}
        whileInView={{ y: 0, opacity: 1 }}
        viewport={{ once: true }}
        transition={{ duration: 0.6, ease: 'easeOut' }}
      >
        <p className="font-mono text-xs font-medium uppercase tracking-[0.25em] text-pepper-text">
          Why ChopNow
        </p>
        <h2
          id="why-chopnow"
          className="mt-3 font-display text-5xl uppercase leading-[0.95] text-moringa md:text-6xl"
        >
          Save more.
          <br />
          Waste less.
        </h2>
        <p className="mx-auto mt-5 max-w-sm text-base leading-relaxed text-moringa-muted md:text-lg lg:mx-0">
          Shops sell the good food they have left at up to 70% off, so you pay less and it gets
          eaten instead of thrown away.
        </p>
        <Link
          to="/shop"
          className="mt-8 inline-flex h-14 items-center justify-center rounded-xl bg-moringa px-10 text-lg font-semibold text-fufu transition hover:bg-moringa-dark active:scale-95"
        >
          Start saving
        </Link>
      </motion.div>

      <motion.div
        initial={{ y: 30, opacity: 0 }}
        whileInView={{ y: 0, opacity: 1 }}
        viewport={{ once: true }}
        transition={{ duration: 0.6, delay: 0.15, ease: 'easeOut' }}
      >
        {/* The ChopNow column is one white card: each of its cells is white,
            and the first and last round the corners (border-separate keeps
            the cells' own backgrounds and radii). */}
        <table className="w-full border-separate border-spacing-0 text-left">
          <caption className="sr-only">ChopNow compared with buying at full price</caption>
          <thead>
            <tr>
              <th scope="col" className="w-full">
                <span className="sr-only">Feature</span>
              </th>
              <th
                scope="col"
                className="rounded-t-3xl bg-surface px-3 pb-4 pt-6 text-center text-base font-bold text-moringa sm:px-8 md:text-lg"
              >
                ChopNow
              </th>
              <th
                scope="col"
                className="px-3 pb-4 pt-6 text-center text-base font-bold text-char sm:px-8 md:text-lg"
              >
                {/* non-breaking hyphen: keep "Full-price" on one line */}
                Full‑price shopping
              </th>
            </tr>
          </thead>
          <tbody>
            {rows.map(({ Icon, label }, i) => {
              const last = i === rows.length - 1;
              const line = last ? '' : 'border-b border-moringa/10';
              return (
                <tr key={label}>
                  <th scope="row" className={`py-5 pr-3 font-normal ${line}`}>
                    <span className="flex items-center gap-3 sm:gap-4">
                      <Icon
                        size={26}
                        strokeWidth={1.75}
                        className="shrink-0 text-char"
                        aria-hidden="true"
                      />
                      <span className="text-sm text-char sm:text-base md:text-lg">{label}</span>
                    </span>
                  </th>
                  <td className={`bg-surface px-3 py-5 ${line} ${last ? 'rounded-b-3xl' : ''}`}>
                    <Yes />
                  </td>
                  <td className={`px-3 py-5 ${line}`}>
                    <No />
                  </td>
                </tr>
              );
            })}
          </tbody>
        </table>
      </motion.div>
    </div>
  </section>
);

export default WhyChopNow;
