import React from 'react';
import { Link } from 'react-router-dom';
import { motion } from 'motion/react';
import browse from '../assets/screens/screen-browse.webp';
import listing from '../assets/screens/screen-listing.webp';
import checkout from '../assets/screens/screen-checkout.webp';
import pickup from '../assets/screens/screen-pickup.webp';

// Real screenshots of the ChopNow web app on a phone. They were taken with sample listings and
// sample vendors (clearly named "Sample ..."), because the shop is being filled by real vendors.
// Each tile is a pale tint of a brand colour; the chips call out one fact from the screen.
const steps = [
  {
    src: browse,
    alt: 'ChopNow shop on a phone: discounted meals from nearby vendors with prices and a discount badge',
    caption: 'Browse surplus food near you, with the saving shown on every deal.',
    tile: 'bg-yellow/25',
    chips: [
      { label: 'Up to 70% off', className: '-left-6 top-[30%]' },
      { label: 'Near you', className: '-right-6 top-[55%]' },
    ],
  },
  {
    src: listing,
    alt: 'A ChopNow vendor listing with photo, price, original price and stock left',
    caption: 'Open a deal to see the photo, the price and how many are left.',
    tile: 'bg-fufu-dim',
    chips: [{ label: 'Portions left', className: '-right-5 top-[40%]' }],
  },
  {
    src: checkout,
    alt: 'ChopNow checkout with the vendor address and MTN Mobile Money or Airtel Money payment',
    caption: 'Reserve your food and pay with MTN MoMo or Airtel Money.',
    tile: 'bg-pepper/15',
    chips: [
      { label: 'MTN MoMo', className: '-right-6 top-[28%]' },
      { label: 'Airtel Money', className: '-left-6 top-[52%]' },
    ],
  },
  {
    src: pickup,
    alt: 'A ChopNow pickup pass showing a QR code and pickup code for the vendor',
    caption: 'Show your pickup code at the shop, or have it delivered.',
    tile: 'bg-moringa/10',
    chips: [{ label: 'Your pickup code', className: '-left-6 top-[38%]' }],
  },
];

const AppShowcase = () => (
  <section
    id="seeItInAction"
    className="bg-surface px-4 py-16 md:py-20"
    aria-labelledby="in-action"
  >
    <motion.h2
      id="in-action"
      className="text-center text-3xl font-bold text-moringa md:text-5xl"
      initial={{ y: -20, opacity: 0 }}
      whileInView={{ y: 0, opacity: 1 }}
      viewport={{ once: true }}
      transition={{ duration: 0.6, ease: 'easeOut' }}
    >
      See ChopNow in action
    </motion.h2>

    <ol className="mx-auto mt-12 grid max-w-7xl grid-cols-1 gap-14 sm:grid-cols-2 sm:gap-x-8 lg:grid-cols-4 lg:gap-x-6">
      {steps.map((step, index) => (
        <motion.li
          key={step.caption}
          className="mx-auto w-full max-w-sm"
          initial={{ y: 40, opacity: 0 }}
          whileInView={{ y: 0, opacity: 1 }}
          viewport={{ once: true }}
          transition={{ duration: 0.5, delay: index * 0.1 }}
        >
          {/* Tile: the phone sits in the top of it and is cut off by the
              tile's bottom edge; the step number straddles that edge. */}
          <div className="relative">
            <div className={`relative aspect-square overflow-hidden rounded-3xl ${step.tile}`}>
              <div className="absolute left-1/2 top-[8%] w-[56%] -translate-x-1/2">
                <div className="overflow-hidden rounded-t-[1.75rem] border-[6px] border-b-0 border-char bg-surface shadow-xl">
                  <img
                    src={step.src}
                    alt={step.alt}
                    width="390"
                    height="844"
                    loading="lazy"
                    decoding="async"
                    className="block h-auto w-full"
                  />
                </div>
                {step.chips.map((chip) => (
                  <span
                    key={chip.label}
                    aria-hidden="true"
                    className={`absolute whitespace-nowrap rounded-lg bg-surface px-2.5 py-1.5 text-xs font-semibold sm:text-sm text-moringa shadow-lg ${chip.className}`}
                  >
                    {chip.label}
                  </span>
                ))}
              </div>
            </div>
            <span
              aria-hidden="true"
              className="absolute bottom-0 left-1/2 flex h-12 w-12 -translate-x-1/2 translate-y-1/2 items-center justify-center rounded-lg bg-moringa font-display text-2xl text-fufu"
            >
              {index + 1}
            </span>
          </div>

          <p className="mt-12 text-center text-base leading-relaxed text-moringa-muted">
            <span className="sr-only">Step {index + 1}: </span>
            {step.caption}
          </p>
        </motion.li>
      ))}
    </ol>

    <div className="mt-12 flex justify-center">
      <Link
        to="/shop"
        className="flex h-14 items-center justify-center rounded-xl bg-moringa px-10 text-lg font-semibold text-fufu transition hover:bg-moringa-dark active:scale-95"
      >
        Get started
      </Link>
    </div>

    <p className="mt-6 text-center text-xs text-moringa-muted">
      Screenshots show sample listings and sample vendors.
    </p>
  </section>
);

export default AppShowcase;
