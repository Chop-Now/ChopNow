// Shared facts for the public website: navigation, footer links and store links.
// Change a link or a store address here and every page follows.

// Where people write to us. One place, so every page, email link and form hint agrees.
export const CONTACT_EMAIL = 'contact@chopnow.app';

// Sections of the landing page. "to" is a link into that section from any page.
export const NAV_LINKS = [
  { to: '/', label: 'Home' },
  { to: '/for-businesses', label: 'For businesses' },
  { to: '/riders', label: 'Riders' },
  { to: '/contact-us', label: 'Contact' },
];

export const FOOTER_LINKS = {
  Company: [
    { to: '/#about', label: 'About' },
    { to: '/#impact', label: 'Our impact' },
    { to: '/contact-us', label: 'Contact' },
  ],
  Partners: [
    { to: '/for-businesses', label: 'For businesses' },
    { to: '/riders', label: 'Riders (coming soon)' },
    { to: '/#how-it-works', label: 'How it works' },
  ],
  Help: [
    { to: '/#faq', label: 'FAQ' },
    { to: '/login', label: 'Log in' },
    { to: '/privacy-policy', label: 'Privacy Policy' },
    { to: '/terms-of-service', label: 'Terms of Service' },
  ],
};

// Where a business starts: the same sign-up the web app uses, opened on the business form.
export const BUSINESS_SIGNUP_PATH = '/signup?type=business';

// Where the main call to action leads: the web marketplace.
export const MARKETPLACE_PATH = '/shop';

// Store listings. Leave a store as null until its page is live for the public; the badge then reads
// "Coming soon". Google Play: the app is in internal testing only, so this stays null until the
// production release is published. When it is, set it to
// 'https://play.google.com/store/apps/details?id=com.chopnow.chopnow'.
export const STORE_LINKS = {
  googlePlay: null,
  appStore: null,
};
