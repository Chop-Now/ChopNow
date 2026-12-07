import React, { useState } from 'react';
import { Link } from 'react-router-dom';
import { ArrowRight } from 'lucide-react';
import pastryBox from '../assets/pastry_box.webp';
import chickenSalad from '../assets/chicken_salad.webp';
// eslint-disable-next-line no-unused-vars
import { motion } from 'motion/react';

// Three steps per audience; the toggle below picks which set shows.
const stepsByAudience = {
  consumer: [
    {
      id: '01',
      title: 'Find a deal',
      description: 'Browse surplus food from bakeries, restaurants and grocers near you.',
    },
    {
      id: '02',
      title: 'Reserve and pay',
      description: 'Pay with MTN MoMo, Airtel Money or in person when you collect.',
    },
    {
      id: '03',
      title: 'Pick up or get it delivered',
      description: 'Show your pickup code at the shop, or a rider brings it to you.',
    },
  ],
  business: [
    {
      id: '01',
      title: 'List your surplus',
      description:
        'Snap a photo, set a rescue price, quantity and pickup window. It takes about a minute.',
    },
    {
      id: '02',
      title: 'Customers order and pay',
      description: 'They pay in the app with MTN MoMo or Airtel Money, or in person.',
    },
    {
      id: '03',
      title: 'Hand over and get paid',
      description: "Scan the customer's code to confirm pickup, or send it out with a courier.",
    },
  ],
  rider: [
    {
      id: '01',
      title: 'Ride when you want',
      description: 'Go online when it suits you. No fixed shifts.',
    },
    {
      id: '02',
      title: 'Get paid to mobile money',
      description: 'Request payouts of what you earn to your MoMo number.',
    },
    {
      id: '03',
      title: 'Short city trips',
      description: 'Deliveries across Kigali neighbourhoods like Kimironko, Kacyiru and Remera.',
    },
  ],
};

const audiences = [
  { key: 'consumer', label: 'For Consumers' },
  { key: 'business', label: 'For Businesses' },
  { key: 'rider', label: 'For Riders' },
];

// Colour pairs are from the root CLAUDE.md contrast table: Fufu on Moringa
// 11:1, Yellow on Moringa 7.7:1, Moringa on Yellow 7.7:1. A button on a
// panel of its own colour would vanish, so each panel takes the other's.
const joinCards = [
  {
    eyebrow: 'For businesses',
    title: 'Turn surplus into sales.',
    body: 'List what did not sell, reach nearby customers and get paid by Mobile Money.',
    cta: 'Register your business',
    to: '/signup?type=business',
    image: pastryBox,
    alt: 'Box of fresh pastries',
    panel: 'bg-moringa',
    eyebrowColor: 'text-yellow',
    titleColor: 'text-fufu',
    bodyColor: 'text-fufu/85',
    button: 'bg-yellow text-char hover:bg-yellow-dark',
  },
  {
    eyebrow: 'For riders',
    title: 'Deliver and earn.',
    body: 'Pick up orders from local shops and deliver across Kigali on your own schedule.',
    cta: 'Become a rider',
    to: '/rider-verification',
    image: chickenSalad,
    alt: 'Bowl of chicken salad',
    panel: 'bg-yellow',
    eyebrowColor: 'text-moringa',
    titleColor: 'text-moringa',
    bodyColor: 'text-moringa',
    button: 'bg-moringa text-fufu hover:bg-moringa-dark',
  },
];

const HowItWorks = () => {
  const [active, setActive] = useState('consumer');
  const steps = stepsByAudience[active];

  return (
    <div id="howItWorks" className="py-14 w-full relative overflow-hidden bg-surface">
      {/* Section Title */}
      <motion.div
        className="text-center mb-8 px-4"
        initial={{ y: -30, opacity: 0 }}
        whileInView={{ y: 0, opacity: 1 }}
        viewport={{ once: true }}
        transition={{ duration: 0.6, ease: 'easeOut' }}
      >
        <h1 className="text-3xl md:text-4xl font-semibold mb-4 text-moringa">How ChopNow Works</h1>
        <p className="max-w-2xl mx-auto text-sm md:text-base text-moringa-muted">
          Inspired by the simplicity of rescue platforms you love. Three steps to fresher eats.
        </p>
      </motion.div>

      {/* Toggle Switch */}
      <motion.div
        className="flex justify-center mb-8 md:mb-16"
        initial={{ scale: 0.9, opacity: 0 }}
        whileInView={{ scale: 1, opacity: 1 }}
        viewport={{ once: true }}
        transition={{ duration: 0.5, delay: 0.2 }}
      >
        <div className="glass flex gap-1 rounded-xl p-1.5" role="group" aria-label="Who is it for">
          {audiences.map(({ key, label }) => (
            <button
              key={key}
              onClick={() => setActive(key)}
              aria-pressed={active === key}
              className={`relative cursor-pointer rounded-lg px-3 py-2.5 text-sm font-semibold transition-colors duration-300 sm:px-6 sm:text-base ${
                active === key ? 'text-fufu' : 'text-moringa-muted hover:text-moringa'
              }`}
            >
              {/* One shared pill: motion's layoutId animates it from the old
                  tab to the new one. A soft spring with a little overshoot
                  makes it look pulled across rather than jumping. */}
              {active === key && (
                <motion.span
                  layoutId="audiencePill"
                  aria-hidden="true"
                  className="absolute inset-0 rounded-lg bg-moringa"
                  transition={{ type: 'spring', stiffness: 380, damping: 28, mass: 0.9 }}
                />
              )}
              <span className="relative">{label}</span>
            </button>
          ))}
        </div>
      </motion.div>

      {/* Steps. A faint green blob sits behind the glass cards: frosted glass
          over a flat fill looks like plain white, the blur needs something
          to blur. (No yellow blob: it tinted the first card orange.) */}
      <div className="relative max-w-4xl mx-auto px-6">
        <div
          aria-hidden="true"
          className="pointer-events-none absolute -bottom-6 right-[10%] h-72 w-72 rounded-full bg-moringa/15 blur-3xl"
        />
        <div className="relative grid grid-cols-1 gap-4 md:grid-cols-3 md:gap-8">
          {steps.map((step, index) => (
            <motion.div
              key={`${active}-${step.id}`}
              className={`glass rounded-2xl p-5 md:p-7 md:h-[340px] flex flex-row md:flex-col items-center gap-4 md:gap-0 text-left md:text-center transition-all duration-300 hover:-translate-y-2 max-w-sm w-full mx-auto md:max-w-none md:mx-0 ${
                index === 1 ? 'md:mt-12' : 'md:mt-0'
              }`}
              initial={{ y: 30, opacity: 0 }}
              animate={{ y: 0, opacity: 1 }}
              transition={{ duration: 0.4, delay: index * 0.1 }}
            >
              {/* Step number */}
              <p
                aria-hidden="true"
                className="text-4xl md:text-5xl font-extrabold text-moringa/60 md:mb-6 shrink-0"
              >
                {step.id}
              </p>

              <div>
                {/* Title */}
                <h3 className="font-bold text-lg md:text-xl mb-1 md:mb-4 text-moringa">
                  {step.title}
                </h3>

                {/* Description */}
                <p className="text-sm leading-relaxed text-moringa-muted">{step.description}</p>
              </div>
            </motion.div>
          ))}
        </div>
      </div>
      <p className="mx-auto mt-8 max-w-2xl px-6 text-center text-sm text-moringa-muted">
        Coming next: we are planning AI-powered meal recommendations and surplus forecasting.{' '}
        <a
          href="#innovation"
          onClick={(e) => {
            e.preventDefault();
            document.getElementById('innovation')?.scrollIntoView({ behavior: 'smooth' });
          }}
          className="font-semibold text-moringa underline"
        >
          Read about our plans
        </a>
        .
      </p>
      {/* Join-us cards: businesses (Moringa) and riders (Now Yellow). */}
      <div className="mx-auto mt-12 grid max-w-6xl grid-cols-1 gap-5 px-4 md:mt-24 md:grid-cols-2 md:px-6">
        {joinCards.map((card, index) => (
          <motion.article
            key={card.eyebrow}
            className={`flex flex-col overflow-hidden rounded-2xl shadow-lg ${card.panel}`}
            initial={{ y: 40, opacity: 0 }}
            whileInView={{ y: 0, opacity: 1 }}
            viewport={{ once: true }}
            transition={{ duration: 0.5, delay: index * 0.1 }}
          >
            <img
              src={card.image}
              alt={card.alt}
              loading="lazy"
              decoding="async"
              className="h-48 w-full object-cover md:h-52"
            />
            <div className="flex flex-1 flex-col items-start p-6 md:p-7">
              <p
                className={`font-mono text-[11px] font-medium uppercase tracking-[0.2em] ${card.eyebrowColor}`}
              >
                {card.eyebrow}
              </p>
              <h3
                className={`mt-2 font-display text-3xl uppercase leading-none md:text-4xl ${card.titleColor}`}
              >
                {card.title}
              </h3>
              <p className={`mt-3 text-sm leading-relaxed md:text-base ${card.bodyColor}`}>
                {card.body}
              </p>
              <Link
                to={card.to}
                className={`mt-6 inline-flex h-11 items-center gap-2 rounded-lg px-5 text-sm font-semibold transition active:scale-95 ${card.button}`}
              >
                {card.cta}
                <ArrowRight size={16} aria-hidden="true" />
              </Link>
            </div>
          </motion.article>
        ))}
      </div>
    </div>
  );
};

export default HowItWorks;
