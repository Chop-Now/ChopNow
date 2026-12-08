import React, { useState } from 'react';
import { Link } from 'react-router-dom';
import { ArrowRight, Instagram, Linkedin } from 'lucide-react';
import { assets } from '../assets/assets';
import { useIsAppMode } from '../utils/appMode';
import { useAppContext } from '../context/AppContext';
import { company } from '../config/company';
import { subscribeToNewsletter } from '../services/newsletter';

// X's current logo (lucide only has the old Twitter bird).
const XLogo = (props) => (
  <svg viewBox="0 0 24 24" fill="currentColor" {...props}>
    <path d="M18.244 2.25h3.308l-7.227 8.26 8.502 11.24H16.17l-5.214-6.817L4.99 21.75H1.68l7.73-8.835L1.254 2.25H8.08l4.713 6.231zm-1.161 17.52h1.833L7.084 4.126H5.117z" />
  </svg>
);

const socialLinks = [
  { label: 'Instagram', href: 'https://www.instagram.com/chopnowapp', Icon: Instagram },
  { label: 'X', href: 'https://x.com/chopnowapp', Icon: XLogo },
  { label: 'LinkedIn', href: 'https://www.linkedin.com/company/chop-now/', Icon: Linkedin },
];

const columns = [
  {
    title: 'Shop',
    links: [
      { label: 'All deals', to: '/shop' },
      { label: 'Bakery & Breads', to: '/shop/Bakery' },
      { label: 'Fresh Fruits', to: '/shop/Fruits' },
      { label: 'Vegetables', to: '/shop/Vegetables' },
      { label: 'Dairy Products', to: '/shop/Dairy' },
      { label: 'Drinks', to: '/shop/Drinks' },
    ],
  },
  {
    title: 'ChopNow',
    links: [
      { label: 'How it works', to: '/#howItWorks' },
      { label: 'Why ChopNow', to: '/#whyChopNow' },
      { label: 'Get the app', to: '/#getTheApp' },
      { label: 'Sell on ChopNow', to: '/signup?type=business' },
      { label: 'Become a rider', to: '/rider-verification' },
      { label: 'How we calculate impact', to: '/how-we-calculate-impact' },
    ],
  },
];

const linkClass = 'transition-colors hover:text-yellow';

// The footer's saw-tooth top edge: Moringa (#0f3d2e) triangles pointing up,
// transparent between them, repeated across. Keep the fill in step with
// --color-moringa in index.css.
const TEETH = `url("data:image/svg+xml,${encodeURIComponent(
  '<svg xmlns="http://www.w3.org/2000/svg" width="16" height="24"><polygon points="0,24 8,0 16,24" fill="#0f3d2e"/></svg>'
)}")`;

/**
 * Newsletter sign-up (double opt-in through Brevo, see Backend
 * services/newsletterService.js). The hidden "website" field is a honeypot:
 * people never see it, bots fill it in.
 */
const NewsletterForm = () => {
  const [email, setEmail] = useState('');
  const [website, setWebsite] = useState('');
  const [state, setState] = useState({ status: 'idle', message: '' });
  const sending = state.status === 'sending';

  const onSubmit = async (e) => {
    e.preventDefault();
    setState({ status: 'sending', message: '' });
    try {
      const message = await subscribeToNewsletter(email.trim(), website);
      setState({ status: 'done', message });
      setEmail('');
    } catch (err) {
      setState({ status: 'error', message: err.message });
    }
  };

  return (
    <form onSubmit={onSubmit}>
      <label htmlFor="newsletter-email" className="mb-2 block text-sm font-semibold">
        Get deals and news by email
      </label>
      <div className="flex max-w-md items-center gap-3 rounded-lg border border-fufu/40 px-4 py-2 transition-colors focus-within:border-fufu">
        <input
          id="newsletter-email"
          type="email"
          required
          autoComplete="email"
          placeholder="Your email"
          value={email}
          onChange={(e) => setEmail(e.target.value)}
          aria-describedby="newsletter-note newsletter-status"
          className="w-0 min-w-0 flex-1 bg-transparent py-1.5 text-sm text-fufu placeholder:text-fufu/60 focus:outline-none"
        />
        <input
          type="text"
          name="website"
          tabIndex={-1}
          autoComplete="off"
          aria-hidden="true"
          value={website}
          onChange={(e) => setWebsite(e.target.value)}
          className="hidden"
        />
        <button
          type="submit"
          disabled={sending}
          className="flex shrink-0 items-center gap-2 text-sm font-semibold uppercase disabled:opacity-60"
        >
          {sending ? 'Sending' : 'Subscribe'}
          <span className="flex h-8 w-8 items-center justify-center rounded-md bg-yellow text-char">
            <ArrowRight size={16} aria-hidden="true" />
          </span>
        </button>
      </div>
      <p
        id="newsletter-status"
        role="status"
        className={`mt-2 min-h-5 text-xs ${state.status === 'error' ? 'text-yellow' : 'text-fufu'}`}
      >
        {state.message}
      </p>
      <p id="newsletter-note" className="mt-1 max-w-md text-xs text-fufu/70">
        We send a confirmation email first. Unsubscribe any time.{' '}
        <Link to="/privacy-policy" className="underline hover:text-yellow">
          Privacy Policy
        </Link>
      </p>
    </form>
  );
};

/**
 * Site footer: Moringa like the header, mono type, dotted rules, and a giant
 * Now Yellow wordmark (an approved lockup: yellow on Moringa) cut off by the
 * bottom edge.
 */
const Footer = () => {
  // Signed-in users are in the app: no marketing footer. Admins are the
  // exception: they browse the public site as visitors see it (see HomeRoute).
  const isApp = useIsAppMode();
  const { activeRole, user } = useAppContext();
  const isAdmin = (activeRole || user?.activeRole || user?.role) === 'admin';
  if (isApp && !isAdmin) return null;

  return (
    <>
      {/* Saw-tooth edge. It overlaps the bottom of whatever comes before the
          footer (-mt-6), so that section's colour shows between the teeth. */}
      <div
        aria-hidden="true"
        className="relative -mt-6 h-6 bg-repeat-x"
        style={{ backgroundImage: TEETH, backgroundSize: '16px 24px' }}
      />
      <footer className="overflow-hidden bg-moringa font-sans text-fufu">
        <div className="mx-auto max-w-7xl px-6 md:px-12">
          <div className="grid grid-cols-1 gap-12 border-b border-dotted border-fufu/30 py-10 lg:grid-cols-[1fr_1.4fr] lg:gap-0">
            {/* Left: tagline, contact email, payment methods */}
            <div className="flex flex-col justify-between gap-10 lg:pr-12">
              <p className="max-w-md text-lg leading-snug md:text-xl">
                Good food deserves to be eaten, not thrown away.
              </p>
              <div>
                <NewsletterForm />
                <div className="mt-6 flex items-center gap-3">
                  <span className="text-xs text-fufu/70">We accept</span>
                  <img
                    src={assets.momo}
                    alt="MTN Mobile Money"
                    loading="lazy"
                    className="h-8 w-8 rounded-full bg-surface object-contain p-1"
                  />
                  <img
                    src={assets.airtel_money}
                    alt="Airtel Money"
                    loading="lazy"
                    className="h-8 w-8 rounded-full bg-surface object-contain p-1"
                  />
                </div>
              </div>
            </div>

            {/* Right: link columns, social icons, legal row */}
            <div className="flex flex-col justify-between gap-10 border-dotted border-fufu/30 lg:border-l lg:pl-12">
              <div className="grid grid-cols-2 gap-10 sm:flex sm:justify-between">
                {columns.map((col) => (
                  <nav key={col.title} aria-label={col.title}>
                    <h2 className="mb-4 text-sm font-semibold">{col.title}</h2>
                    <ul className="space-y-3 text-sm text-fufu/80 sm:whitespace-nowrap">
                      {col.links.map((l) => (
                        <li key={l.label}>
                          <Link to={l.to} className={linkClass}>
                            {l.label}
                          </Link>
                        </li>
                      ))}
                    </ul>
                  </nav>
                ))}
                <div>
                  <h2 className="mb-4 text-sm font-semibold">Social</h2>
                  <ul className="flex gap-3">
                    {socialLinks.map(({ label, href, Icon }) => (
                      <li key={label}>
                        <a
                          href={href}
                          target="_blank"
                          rel="noopener noreferrer"
                          aria-label={`ChopNow on ${label}`}
                          className="flex h-10 w-10 items-center justify-center rounded-full border border-fufu/40 transition-colors hover:border-yellow hover:text-yellow"
                        >
                          <Icon width={18} height={18} aria-hidden="true" />
                        </a>
                      </li>
                    ))}
                  </ul>
                </div>
              </div>

              <div className="flex flex-wrap items-center gap-x-8 gap-y-3 text-sm">
                <Link to="/privacy-policy" className={linkClass}>
                  Privacy Policy
                </Link>
                <Link to="/terms-of-service" className={linkClass}>
                  Terms of Service
                </Link>
                <Link to="/contact-us" className={linkClass}>
                  Contact us
                </Link>
                <span className="text-fufu/70 sm:ml-auto">
                  © {company.legalName} {new Date().getFullYear()}
                </span>
              </div>
            </div>
          </div>

          {/* Giant wordmark along the bottom, shown whole (the p's tail included). Decorative:
            the brand name is already in the copyright line. */}
          <p
            aria-hidden="true"
            className="font-wordmark select-none pb-[0.12em] pt-6 text-center font-extrabold leading-[1.1] tracking-tight text-yellow"
            // ~4.9x the font size wide: this keeps it inside the padded content width.
            style={{ fontSize: 'clamp(3rem, 17.5vw, 15rem)' }}
          >
            ChopNow
          </p>
        </div>
      </footer>
    </>
  );
};

export default Footer;
