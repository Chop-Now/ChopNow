import React from 'react';
import { Link } from 'react-router-dom';
import { motion } from 'motion/react';
import { ArrowRight, MapPin, Tag, Wallet } from 'lucide-react';
import sandwich from '../assets/sandwich.webp';
import chickenSalad from '../assets/chicken_salad.webp';
import pastryBox from '../assets/pastry_box.webp';

const perks = [
  { Icon: Tag, label: 'Up to 70% off' },
  { Icon: Wallet, label: 'MoMo and Airtel Money' },
  { Icon: MapPin, label: 'Pickup or delivery' },
];

const fadeUp = (delay) => ({
  initial: { y: 24, opacity: 0 },
  animate: { y: 0, opacity: 1 },
  transition: { duration: 0.6, delay, ease: 'easeOut' },
});

const Hero = () => (
  // pt clears the transparent, absolutely positioned <Header>, which is styled
  // for a light ground: the dark band starts below it.
  <div className="bg-moringa pt-[4.5rem]" id="home">
    <section className="relative overflow-hidden bg-moringa">
      {/* Decorative ring, top right */}
      <div
        aria-hidden="true"
        className="pointer-events-none absolute -right-40 -top-40 h-[34rem] w-[34rem] rounded-full border border-fufu/10"
      />

      <div className="relative mx-auto grid max-w-[1440px] items-center gap-12 px-6 py-16 md:px-12 lg:grid-cols-[1.1fr_1fr] lg:gap-8 lg:px-24 lg:py-24">
        {/* Copy */}
        <div className="text-center lg:text-left">
          <motion.p
            className="mb-4 font-mono text-xs font-medium uppercase tracking-[0.25em] text-yellow"
            {...fadeUp(0.1)}
          >
            Good food. Less waste.
          </motion.p>

          <motion.h1
            className="font-display uppercase leading-[0.95] text-fufu"
            style={{ fontSize: 'clamp(2.75rem, 5.6vw, 5.25rem)' }}
            {...fadeUp(0.2)}
          >
            {/* One line each from sm up, as designed; free to wrap on phones. */}
            <span className="block sm:whitespace-nowrap">Rescue good food</span>
            <span className="block sm:whitespace-nowrap">at great prices.</span>
          </motion.h1>

          <motion.p
            className="mx-auto mt-6 max-w-xl text-base leading-relaxed text-fufu/85 md:text-lg lg:mx-0"
            {...fadeUp(0.3)}
          >
            Bakeries, restaurants and grocers in Kigali sell their surplus food at up to 70% off.
            You pick it up or get it delivered.
          </motion.p>

          <motion.div
            className="mt-8 flex flex-col items-center gap-3 sm:flex-row sm:justify-center lg:justify-start"
            {...fadeUp(0.4)}
          >
            <Link
              to="/shop"
              className="flex h-12 w-full items-center justify-center gap-2 rounded-lg bg-yellow px-6 text-sm font-semibold text-char transition hover:bg-yellow-dark active:scale-95 sm:w-auto sm:text-base"
            >
              Find food near you
              <ArrowRight size={18} aria-hidden="true" />
            </Link>
            <Link
              to="/signup?type=business"
              className="flex h-12 w-full items-center justify-center rounded-lg border border-fufu/60 px-6 text-sm font-semibold text-fufu transition hover:bg-fufu/10 active:scale-95 sm:w-auto sm:text-base"
            >
              Sell your surplus
            </Link>
          </motion.div>

          <motion.ul
            className="mt-8 flex flex-wrap justify-center gap-x-6 gap-y-3 lg:justify-start"
            {...fadeUp(0.5)}
          >
            {perks.map(({ Icon, label }) => (
              <li key={label} className="flex items-center gap-2 text-sm font-medium text-fufu">
                <Icon size={16} className="shrink-0 text-yellow" aria-hidden="true" />
                {label}
              </li>
            ))}
          </motion.ul>
        </div>

        {/* Photo collage. Never starts invisible: it holds the page's largest
            paint, so it only slides in. */}
        <motion.div
          className="relative mx-auto h-[320px] w-full max-w-[480px] sm:h-[400px] lg:h-[460px]"
          initial={{ x: 40 }}
          animate={{ x: 0 }}
          transition={{ duration: 0.6, ease: 'easeOut' }}
        >
          <img
            src={sandwich}
            alt="Freshly made sandwich"
            decoding="async"
            className="absolute left-0 top-[12%] h-[48%] w-[48%] -rotate-3 rounded-2xl object-cover shadow-2xl"
          />
          <img
            src={chickenSalad}
            alt="Bowl of chicken salad"
            decoding="async"
            className="absolute right-0 top-0 h-[60%] w-[50%] rounded-2xl object-cover shadow-2xl"
          />
          <div className="absolute bottom-0 left-[20%] h-[56%] w-[60%]">
            <img
              src={pastryBox}
              alt="Box of fresh pastries"
              fetchPriority="high"
              decoding="async"
              className="h-full w-full rounded-2xl border-4 border-moringa object-cover shadow-2xl"
            />
            {/* pepper-dark, not pepper: white small text needs 4.5:1 */}
            <span className="absolute -right-4 bottom-8 rounded-md bg-pepper-dark px-2.5 py-1 font-mono text-[11px] font-semibold uppercase tracking-wider text-white shadow-lg">
              Up to 70% off
            </span>
          </div>
        </motion.div>
      </div>
    </section>
  </div>
);

export default Hero;
