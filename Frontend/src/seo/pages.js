/**
 * Titles and descriptions of the public pages, for search engines and link previews.
 * Used by the app (Components/RouteMeta.jsx) and at build time by
 * scripts/prerender-meta.mjs, which writes them into each page's HTML so crawlers
 * that do not run JavaScript (WhatsApp, Facebook, X previews) see them too.
 * Plain JS only: Node reads this file directly.
 */
export const SITE = 'https://www.chopnow.app';

export const HOME_TITLE = 'ChopNow: Surplus Food Deals in Kigali, Up to 70% Off';

export const PAGES = {
  '/': {
    title: HOME_TITLE,
    description:
      'Buy good surplus food from bakeries, restaurants and grocers in Kigali at up to 70% off. Order on ChopNow, pick it up or get it delivered, and stop good food going to waste.',
  },
  '/shop': {
    title: 'Shop surplus food deals in Kigali',
    description:
      'Browse today’s surplus food deals from local bakeries, restaurants and grocers in Kigali. Pastries, meals and groceries at up to 70% off, ready for pickup or delivery.',
  },
  '/signup': {
    title: 'Sign up',
    description:
      'Create a free ChopNow account to buy surplus food deals in Kigali, or register your bakery, restaurant or shop to sell what you have left.',
  },
  '/login': {
    title: 'Log in',
    description:
      'Log in to ChopNow to order surplus food deals, track your orders and see your impact.',
  },
  '/contact-us': {
    title: 'Contact us',
    description:
      'Questions about an order, a payment or selling on ChopNow? Write to contact@chopnow.app or send us a message and we will get back to you.',
  },
  '/how-we-calculate-impact': {
    title: 'How we calculate impact',
    description:
      'How ChopNow estimates the meals rescued, CO2e avoided and water saved by every order of surplus food.',
  },
  '/privacy-policy': {
    title: 'Privacy policy',
    description: 'How ChopNow collects, uses and protects your personal information.',
  },
  '/terms-of-service': {
    title: 'Terms of service',
    description: 'The terms for buying, selling and delivering surplus food on ChopNow.',
  },
};

/** "<page> | ChopNow", or the title as is when it already starts with the brand. */
export const fullTitle = (title) =>
  !title || title === 'ChopNow'
    ? 'ChopNow'
    : title.startsWith('ChopNow')
      ? title
      : `${title} | ChopNow`;
