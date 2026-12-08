import React, { useState } from 'react';
import { Link } from 'react-router-dom';
import { company } from '../config/company';
import { usePlatformSettings } from '../context/PlatformSettingsContext';
import { subscribeToNewsletter } from '../services/newsletter';
import { CONTACT_EMAIL, FOOTER_LINKS } from './config';
import { StoreBadges } from './PhoneMockup';
import { Logo } from './SiteHeader';
import { Container, Eyebrow, cx } from './ui';

/** Newsletter sign-up. The server emails a confirmation link first (double opt-in). */
export const NewsletterForm = ({ tone = 'dark', className }) => {
  const [email, setEmail] = useState('');
  const [website, setWebsite] = useState(''); // honeypot: people never see it, bots fill it in
  const [state, setState] = useState({ status: 'idle', message: '' });
  const sending = state.status === 'sending';
  const dark = tone === 'dark';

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
    <form onSubmit={onSubmit} className={cx('w-full max-w-md', className)}>
      <label
        htmlFor={`newsletter-email-${tone}`}
        className={cx('block text-[15px] font-semibold', dark ? 'text-fufu' : 'text-moringa')}
      >
        Get deals and news by email
      </label>
      <div className="mt-3 flex gap-2">
        <input
          id={`newsletter-email-${tone}`}
          type="email"
          required
          autoComplete="email"
          placeholder="Your email"
          value={email}
          onChange={(e) => setEmail(e.target.value)}
          aria-describedby={`newsletter-status-${tone}`}
          className={cx(
            'h-12 min-w-0 flex-1 rounded-xl border px-4 text-base outline-none transition-colors placeholder:text-moringa-muted/80 focus:border-yellow',
            dark
              ? 'border-fufu/25 bg-fufu text-moringa'
              : 'border-fufu-border bg-surface text-moringa'
          )}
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
          className={cx(
            'inline-flex h-12 shrink-0 items-center rounded-xl px-5 text-[15px] font-semibold transition-colors focus-visible:outline-2 focus-visible:outline-offset-2 disabled:opacity-60',
            dark
              ? 'bg-yellow text-moringa hover:bg-yellow-dark focus-visible:outline-yellow'
              : 'bg-moringa text-fufu hover:bg-moringa-dark focus-visible:outline-moringa'
          )}
        >
          {sending ? 'Sending' : 'Subscribe'}
        </button>
      </div>
      <p
        id={`newsletter-status-${tone}`}
        role="status"
        className={cx(
          'mt-2 min-h-5 text-sm',
          state.status === 'error'
            ? dark
              ? 'text-[#ffb4a2]'
              : 'text-[#9f1f10]'
            : dark
              ? 'text-yellow'
              : 'text-moringa'
        )}
      >
        {state.message}
      </p>
      <p className={cx('mt-1 text-[13px]', dark ? 'text-fufu/70' : 'text-moringa-muted')}>
        We send a confirmation email first. Unsubscribe any time.{' '}
        <Link to="/privacy-policy" className="underline underline-offset-2 hover:text-yellow">
          Privacy Policy
        </Link>
      </p>
    </form>
  );
};

/** The dark footer from the design: brand and app badges on the left, three link columns, small print. */
const SiteFooter = () => {
  const { settings } = usePlatformSettings();
  const email = CONTACT_EMAIL;
  const phone = settings?.supportPhone;

  return (
    <footer className="bg-forest text-fufu">
      <Container className="pb-8 pt-14 sm:pt-16 lg:pt-20">
        <div className="grid gap-12 lg:grid-cols-[1.25fr_2fr] lg:gap-16">
          <div>
            <Logo height={30} />
            <p className="mt-5 max-w-sm text-base leading-relaxed text-fufu/75">
              Surplus food from Kigali bakeries, restaurants and grocers, at great prices.
            </p>
            <StoreBadges className="mt-6" />
          </div>
          <div className="grid grid-cols-2 gap-x-6 gap-y-10 sm:grid-cols-3">
            {Object.entries(FOOTER_LINKS).map(([heading, links]) => (
              <nav key={heading} aria-label={heading}>
                <Eyebrow tone="dark" className="text-[12px]">
                  {heading}
                </Eyebrow>
                <ul className="mt-5 space-y-1">
                  {links.map((l) => (
                    <li key={l.to + l.label}>
                      <Link
                        to={l.to}
                        className="inline-flex min-h-10 items-center text-base text-fufu transition-colors hover:text-yellow"
                      >
                        {l.label}
                      </Link>
                    </li>
                  ))}
                </ul>
              </nav>
            ))}
          </div>
        </div>

        <div className="mt-12 border-t border-fufu/12 pt-10">
          <NewsletterForm />
        </div>

        <div className="mt-10 flex flex-col gap-2 border-t border-fufu/12 pt-6 text-sm text-fufu/70 sm:flex-row sm:items-center sm:justify-between">
          <p>
            © {new Date().getFullYear()} {company.legalName} · Kigali, Rwanda
          </p>
          <p className="flex flex-wrap gap-x-3">
            <a
              href={`mailto:${email}`}
              className="underline-offset-2 hover:text-yellow hover:underline"
            >
              {email}
            </a>
            {phone && (
              <>
                <span aria-hidden="true">·</span>
                <a
                  href={`tel:${phone.replace(/\s+/g, '')}`}
                  className="underline-offset-2 hover:text-yellow hover:underline"
                >
                  {phone}
                </a>
              </>
            )}
          </p>
        </div>
      </Container>
    </footer>
  );
};

export default SiteFooter;
