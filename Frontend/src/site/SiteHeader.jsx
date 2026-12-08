import React, { useEffect, useRef, useState } from 'react';
import { Link, useLocation } from 'react-router-dom';
import { ChevronDown, Menu, X } from 'lucide-react';
import logoDark from '../assets/site/logo-dark.svg';
import { useAppContext } from '../context/AppContext';
import { homeForRole } from '../utils/appMode';
import { MARKETPLACE_PATH, NAV_LINKS } from './config';
import { StoreBadges } from './PhoneMockup';
import { Btn, cx } from './ui';

export const Logo = ({ className, height = 30 }) => (
  <img
    src={logoDark}
    alt="ChopNow"
    width={Math.round(height * 4.55)}
    height={height}
    className={cx('w-auto', className)}
    style={{ height }}
  />
);

const linkClass = (active) =>
  cx(
    'relative inline-flex min-h-11 items-center whitespace-nowrap px-0.5 text-[15px] font-medium transition-colors',
    "after:absolute after:inset-x-0 after:bottom-1.5 after:h-0.5 after:origin-left after:rounded-full after:bg-yellow after:transition-transform after:duration-300 after:content-['']",
    active
      ? 'text-yellow after:scale-x-100'
      : 'text-fufu after:scale-x-0 hover:text-yellow hover:after:scale-x-100'
  );

// A link to a page is active on that page; a link to a section of the landing page is active while
// the address points at that section.
const isActive = (link, pathname) =>
  link.to === '/' ? pathname === '/' : pathname === link.to || pathname.startsWith(`${link.to}/`);

/** "Get the app": opens a small panel with both store badges. */
const GetTheApp = () => {
  const [open, setOpen] = useState(false);
  const ref = useRef(null);

  useEffect(() => {
    if (!open) return undefined;
    const onDown = (e) => {
      if (ref.current && !ref.current.contains(e.target)) setOpen(false);
    };
    const onKey = (e) => e.key === 'Escape' && setOpen(false);
    document.addEventListener('mousedown', onDown);
    document.addEventListener('keydown', onKey);
    return () => {
      document.removeEventListener('mousedown', onDown);
      document.removeEventListener('keydown', onKey);
    };
  }, [open]);

  return (
    <div ref={ref} className="relative hidden lg:block">
      <button
        type="button"
        onClick={() => setOpen((v) => !v)}
        aria-expanded={open}
        aria-haspopup="true"
        className="inline-flex min-h-11 items-center gap-1.5 rounded-xl border border-fufu/30 px-4 text-[15px] font-semibold text-fufu transition-colors hover:border-yellow hover:text-yellow focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-yellow"
      >
        Get the app
        <ChevronDown
          className={cx('h-4 w-4 transition-transform', open && 'rotate-180')}
          aria-hidden="true"
        />
      </button>
      {open && (
        <div className="absolute right-0 top-[calc(100%+0.75rem)] z-50 w-[19rem] rounded-2xl bg-fufu p-5 shadow-[0_24px_48px_-20px_rgba(0,0,0,0.5)]">
          <p className="font-mono text-xs uppercase tracking-[0.18em] text-pepper-deep">
            The mobile app
          </p>
          <p className="mt-2 text-[15px] leading-snug text-moringa">
            Find food near you, pay with Mobile Money and collect it with your pickup code.
          </p>
          <StoreBadges className="mt-4 flex-col" />
        </div>
      )}
    </div>
  );
};

/**
 * The website header: Moringa bar, logo, the pages and sections, and the way into the app. "Get started"
 * opens the marketplace; someone already signed in sees "Open app" instead (and admins their dashboard).
 */
const SiteHeader = () => {
  const [open, setOpen] = useState(false);
  const [scrolled, setScrolled] = useState(false);
  const progressRef = useRef(null);
  const { pathname, hash } = useLocation();
  const { isAuthenticated, activeRole, user } = useAppContext();
  const role = activeRole || user?.activeRole || user?.role;
  const cta = isAuthenticated
    ? { to: homeForRole(role), label: role === 'admin' ? 'Admin dashboard' : 'Open app' }
    : { to: MARKETPLACE_PATH, label: 'Get started' };

  // A soft shadow once the page has scrolled, and a thin yellow bar showing how far down you are.
  // The bar is moved straight on the element (no re-render on every scroll event).
  useEffect(() => {
    let frame = 0;
    const update = () => {
      frame = 0;
      const y = window.scrollY;
      const max = document.documentElement.scrollHeight - window.innerHeight;
      setScrolled(y > 8);
      if (progressRef.current) {
        progressRef.current.style.transform = `scaleX(${max > 0 ? Math.min(1, y / max) : 0})`;
      }
    };
    const onScroll = () => {
      if (!frame) frame = window.requestAnimationFrame(update);
    };
    update();
    window.addEventListener('scroll', onScroll, { passive: true });
    window.addEventListener('resize', onScroll);
    return () => {
      window.removeEventListener('scroll', onScroll);
      window.removeEventListener('resize', onScroll);
      if (frame) window.cancelAnimationFrame(frame);
    };
  }, [pathname]);

  // Close the phone menu when the page changes, and while it is open keep the page behind it still.
  useEffect(() => setOpen(false), [pathname, hash]);
  useEffect(() => {
    if (!open) return undefined;
    const previous = document.body.style.overflow;
    document.body.style.overflow = 'hidden';
    const onKey = (e) => e.key === 'Escape' && setOpen(false);
    window.addEventListener('keydown', onKey);
    return () => {
      document.body.style.overflow = previous;
      window.removeEventListener('keydown', onKey);
    };
  }, [open]);

  return (
    <header
      className={cx(
        'sticky top-0 z-50 border-b border-fufu/10 bg-moringa transition-shadow duration-300',
        scrolled && 'shadow-[0_14px_30px_-18px_rgba(0,0,0,0.55)]'
      )}
    >
      <div className="mx-auto flex h-[68px] w-full max-w-[1280px] items-center justify-between gap-4 px-5 sm:px-8 lg:h-[84px] lg:px-10">
        <Link
          to="/"
          aria-label="ChopNow home"
          onClick={() => pathname === '/' && window.scrollTo({ top: 0 })}
          className="flex min-h-11 shrink-0 items-center"
        >
          <Logo height={28} />
        </Link>

        <nav aria-label="Main" className="hidden items-center gap-6 lg:flex lg:gap-8">
          {NAV_LINKS.map((l) => (
            <Link
              key={l.to}
              to={l.to}
              onClick={() => l.to === pathname && window.scrollTo({ top: 0 })}
              aria-current={isActive(l, pathname) ? 'page' : undefined}
              className={linkClass(isActive(l, pathname))}
            >
              {l.label}
            </Link>
          ))}
        </nav>

        <div className="flex items-center gap-2 sm:gap-3">
          <GetTheApp />
          <Btn to={cta.to} variant="yellow" size="sm" className="px-4 sm:px-5">
            {cta.label}
          </Btn>
          <button
            type="button"
            onClick={() => setOpen((v) => !v)}
            aria-expanded={open}
            aria-controls="site-menu"
            aria-label={open ? 'Close menu' : 'Open menu'}
            className="inline-flex h-11 w-11 items-center justify-center rounded-xl border border-fufu/25 text-fufu transition-colors hover:bg-fufu/10 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-yellow lg:hidden"
          >
            {open ? (
              <X className="h-5 w-5" aria-hidden="true" />
            ) : (
              <Menu className="h-5 w-5" aria-hidden="true" />
            )}
          </button>
        </div>
      </div>

      {open && (
        <div
          id="site-menu"
          className="menu-in fixed inset-x-0 bottom-0 top-[68px] z-40 overflow-y-auto bg-moringa px-5 pb-10 pt-4 sm:px-8 lg:top-[84px] lg:hidden"
        >
          <nav aria-label="Main" className="flex flex-col">
            {NAV_LINKS.map((l) => (
              <Link
                key={l.to}
                to={l.to}
                className={cx(
                  'flex min-h-14 items-center border-b border-fufu/10 text-[1.125rem] font-semibold',
                  isActive(l, pathname) ? 'text-yellow' : 'text-fufu'
                )}
              >
                {l.label}
              </Link>
            ))}
          </nav>
          <div className="mt-8">
            <p className="font-mono text-[12px] uppercase tracking-[0.18em] text-yellow">
              Get the app
            </p>
            <StoreBadges className="mt-4" />
          </div>
          <div className="mt-8 flex flex-col gap-3">
            <Btn to={cta.to} variant="yellow" size="lg" arrow>
              {cta.label}
            </Btn>
            {!isAuthenticated && (
              <Link
                to="/login"
                className="inline-flex min-h-11 items-center justify-center text-[15px] font-semibold text-fufu underline underline-offset-4"
              >
                Log in
              </Link>
            )}
          </div>
        </div>
      )}
      <span
        ref={progressRef}
        aria-hidden="true"
        className="pointer-events-none absolute -bottom-px left-0 h-[3px] w-full origin-left bg-yellow"
        style={{ transform: 'scaleX(0)' }}
      />
    </header>
  );
};

export default SiteHeader;
