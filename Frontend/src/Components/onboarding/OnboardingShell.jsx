import React from 'react';
import { Link } from 'react-router-dom';
import { Check, LifeBuoy } from 'lucide-react';
import { Logo } from '../brand/Kit';

/**
 * Frame for the sign-up follow-up pages (business verification, pending review,
 * rider sign-up, rider dashboard), in the homepage style: Moringa top bar with
 * the logo, the scaffold ground, white cards, small type.
 */

const cx = (...c) => c.filter(Boolean).join(' ');

export const OnboardingShell = ({
  steps,
  current,
  eyebrow,
  title,
  intro,
  actions,
  children,
  wide,
}) => (
  <div className="min-h-screen bg-scaffold text-char">
    <header className="bg-moringa">
      <div className="mx-auto flex h-16 max-w-[1440px] items-center justify-between gap-4 px-4 sm:px-8">
        <Link to="/" aria-label="ChopNow home">
          <Logo tone="dark" size="sm" />
        </Link>
        <div className="flex items-center gap-2">
          {actions}
          <Link
            to="/contact-us"
            className="flex h-9 items-center gap-1.5 rounded-lg px-3 text-[13px] font-semibold text-fufu transition hover:bg-fufu/10"
          >
            <LifeBuoy className="h-4 w-4" aria-hidden="true" />
            <span className="hidden sm:inline">Need help?</span>
          </Link>
        </div>
      </div>
    </header>

    <main className={cx('mx-auto px-4 pb-16 pt-8 sm:px-6', wide ? 'max-w-6xl' : 'max-w-2xl')}>
      {steps && <Stepper steps={steps} current={current} />}
      {(eyebrow || title) && (
        <div className={cx('mb-6', steps && 'mt-8')}>
          {eyebrow && (
            <p className="mb-2 font-mono text-[11px] font-medium uppercase tracking-[0.2em] text-pepper-text">
              {eyebrow}
            </p>
          )}
          {title && <h1 className="text-2xl font-semibold text-moringa md:text-[28px]">{title}</h1>}
          {intro && (
            <p className="mt-2 max-w-xl text-[13px] leading-relaxed text-moringa-muted">{intro}</p>
          )}
        </div>
      )}
      {children}
    </main>
  </div>
);

/** Where the person is in the sign-up journey. */
export const Stepper = ({ steps, current }) => (
  <ol className="flex items-start" aria-label="Sign-up progress">
    {steps.map((label, i) => {
      const done = i < current;
      const now = i === current;
      return (
        <li
          key={label}
          className="relative flex flex-1 flex-col items-center text-center"
          aria-current={now ? 'step' : undefined}
        >
          {i > 0 && (
            <span
              aria-hidden="true"
              className={cx(
                'absolute right-1/2 top-3.5 h-0.5 w-full -translate-y-1/2',
                i <= current ? 'bg-moringa' : 'bg-moringa/15'
              )}
            />
          )}
          <span
            className={cx(
              'relative z-10 flex h-7 w-7 items-center justify-center rounded-full text-[12px] font-semibold',
              done && 'bg-moringa text-fufu',
              now && 'bg-yellow text-char ring-4 ring-yellow/30',
              !done && !now && 'border border-moringa/20 bg-white text-moringa-muted'
            )}
          >
            {done ? <Check className="h-3.5 w-3.5" aria-hidden="true" /> : i + 1}
          </span>
          <span
            className={cx(
              'mt-2 px-1 text-[11px] leading-tight sm:text-xs',
              now ? 'font-semibold text-moringa' : 'text-moringa-muted'
            )}
          >
            {label}
            {done && <span className="sr-only"> (done)</span>}
          </span>
        </li>
      );
    })}
  </ol>
);

/** A white card, optionally a numbered form section that ticks when complete. */
export const Section = ({ number, title, hint, done, error, children, className }) => (
  <section
    className={cx(
      'rounded-xl border bg-surface p-5 shadow-[0_1px_2px_rgba(15,61,46,0.06)] sm:p-6',
      error ? 'border-red-300' : 'border-surface-border',
      className
    )}
  >
    {(title || number) && (
      <div className="mb-4 flex items-start gap-3">
        {number != null && (
          <span
            className={cx(
              'flex h-6 w-6 shrink-0 items-center justify-center rounded-full text-[12px] font-semibold',
              done ? 'bg-moringa text-fufu' : 'bg-mint text-moringa'
            )}
            aria-hidden="true"
          >
            {done ? <Check className="h-3.5 w-3.5" /> : number}
          </span>
        )}
        <div className="min-w-0">
          <h2 className="text-[15px] font-semibold text-moringa">
            {title}
            {done && <span className="sr-only"> (done)</span>}
          </h2>
          {hint && <p className="mt-0.5 text-xs leading-relaxed text-moringa-muted">{hint}</p>}
          {error && (
            <p role="alert" className="mt-1 text-xs font-medium text-red-700">
              {error}
            </p>
          )}
        </div>
      </div>
    )}
    {children}
  </section>
);

/** Coloured note: info (mint), warn (yellow), error (red). */
export const Note = ({ tone = 'info', icon: Icon, title, children, className }) => {
  const tones = {
    info: 'border-moringa/15 bg-mint/50 text-moringa',
    warn: 'border-yellow/60 bg-yellow/15 text-char',
    error: 'border-red-200 bg-red-50 text-red-900',
  }[tone];
  return (
    <div
      role={tone === 'error' ? 'alert' : undefined}
      className={cx(
        'flex gap-3 rounded-xl border px-4 py-3 text-xs leading-relaxed',
        tones,
        className
      )}
    >
      {Icon && <Icon className="mt-0.5 h-4 w-4 shrink-0" aria-hidden="true" />}
      <div className="min-w-0">
        {title && <p className="mb-0.5 text-[13px] font-semibold">{title}</p>}
        {children}
      </div>
    </div>
  );
};
