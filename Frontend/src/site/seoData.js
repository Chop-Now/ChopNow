// Per-page search metadata. Plain data with no JSX, so the browser app (Seo.jsx) and the build step
// that writes each page's static <head> (scripts/prerender-meta.mjs) read exactly the same text.

export const SITE_URL = 'https://www.chopnow.app';
export const SITE_NAME = 'ChopNow';
export const OG_IMAGE = `${SITE_URL}/og-image.png`;

// path -> { title, description, priority, changefreq }
// Titles stay under about 60 characters and descriptions under about 160, so search engines do not cut them.
export const PAGES = {
  '/': {
    title: 'ChopNow | Rescue surplus food in Kigali at up to 70% off',
    description:
      'Bakeries, restaurants and grocers in Kigali sell their surplus food on ChopNow at up to 70% off. Reserve it, pay with MTN MoMo or Airtel Money, and pick it up.',
    priority: '1.0',
    changefreq: 'daily',
  },
  '/for-businesses': {
    title: 'Sell your surplus food on ChopNow | For businesses',
    description:
      'Turn food that did not sell today into income. List it on ChopNow, reach nearby customers in Kigali and get paid to MTN Mobile Money, Airtel Money or your bank account.',
    priority: '0.8',
    changefreq: 'monthly',
  },
  '/riders': {
    title: 'Deliver with ChopNow | Rider deliveries coming soon',
    description:
      'ChopNow rider deliveries are coming soon. Join the newsletter and we will tell you the day riders can apply.',
    priority: '0.4',
    changefreq: 'monthly',
  },
  '/contact-us': {
    title: 'Contact ChopNow | We read every message',
    description:
      'Questions about an order or selling on ChopNow? Send a message and the ChopNow team will reply by email.',
    priority: '0.5',
    changefreq: 'monthly',
  },
  '/privacy-policy': {
    title: 'Privacy Policy | ChopNow',
    description:
      'What personal information ChopNow collects, how it is used, who it is shared with and the choices you have.',
    priority: '0.3',
    changefreq: 'yearly',
  },
  '/terms-of-service': {
    title: 'Terms of Service | ChopNow',
    description: 'The terms that apply when you use the ChopNow website and app.',
    priority: '0.3',
    changefreq: 'yearly',
  },
  // The marketplace itself. Its own page sets its title; this entry feeds the sitemap.
  '/shop': {
    title: 'Surplus food deals near you | ChopNow',
    description:
      'Browse surplus food from Kigali bakeries, restaurants and grocers at up to 70% off. Reserve online and collect with a pickup code.',
    priority: '0.9',
    changefreq: 'hourly',
  },
};

export const MARKETING_PATHS = Object.keys(PAGES);
