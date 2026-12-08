import React, { useId, useState } from 'react';
import { Link } from 'react-router-dom';
import { ArrowRight, Check, Minus, Plus } from 'lucide-react';
import { Reveal } from './motion';

/* Building blocks for the public website, taken from the website design pack:
   Anton headlines, JetBrains Mono eyebrows, Inter body, 12px-radius buttons, 24px-radius cards. */

export const cx = (...parts) => parts.filter(Boolean).join(' ');

export const Container = ({ className, children, as: Tag = 'div', ...rest }) => (
  <Tag className={cx('mx-auto w-full max-w-[1280px] px-5 sm:px-8 lg:px-10', className)} {...rest}>
    {children}
  </Tag>
);

/** The mono label above a headline. `tone` is the ground it sits on. */
export const Eyebrow = ({ tone = 'light', className, children }) => (
  <p
    className={cx(
      'font-mono text-[12px] font-medium uppercase leading-none tracking-[0.2em] sm:text-[13px]',
      tone === 'dark' && 'text-yellow',
      tone === 'light' && 'text-pepper-deep',
      tone === 'yellow' && 'text-moringa',
      className
    )}
  >
    {children}
  </p>
);

const DISPLAY_SIZES = {
  hero: 'text-[clamp(3rem,8.4vw,6.5rem)] leading-[0.96]',
  h1: 'text-[clamp(2.75rem,6.4vw,5.25rem)] leading-[0.98]',
  h2: 'text-[clamp(2.25rem,4.6vw,4rem)] leading-[1]',
  h3: 'text-[1.75rem] leading-[1.05] sm:text-[2rem]',
  h4: 'text-[1.5rem] leading-[1.1]',
};

/** Anton, uppercase. `size` sets the look, `as` the heading level, so the two never get mixed up. */
export const Display = ({ as: Tag = 'h2', size = 'h2', tone = 'light', className, children }) => (
  <Tag
    className={cx(
      'font-display font-normal uppercase tracking-[0.003em] text-balance',
      DISPLAY_SIZES[size],
      tone === 'light' && 'text-moringa',
      tone === 'dark' && 'text-fufu',
      tone === 'yellow' && 'text-moringa',
      className
    )}
  >
    {children}
  </Tag>
);

export const Lead = ({ tone = 'light', className, children }) => (
  <p
    className={cx(
      'text-pretty text-[1.0625rem] leading-[1.65] sm:text-[1.1875rem]',
      tone === 'light' && 'text-moringa-muted',
      tone === 'dark' && 'text-fufu/85',
      tone === 'yellow' && 'text-moringa',
      className
    )}
  >
    {children}
  </p>
);

const BTN_BASE =
  'group inline-flex items-center justify-center gap-2 rounded-xl text-center font-semibold leading-none transition-[background-color,color,border-color,translate,box-shadow] duration-200 select-none focus-visible:outline-2 focus-visible:outline-offset-[3px] [&:not(:disabled):hover]:-translate-y-0.5 [&:not(:disabled):hover]:shadow-[0_12px_24px_-14px_rgba(0,0,0,0.55)] [&:not(:disabled):active]:translate-y-0 disabled:cursor-not-allowed disabled:opacity-60';
const BTN_SIZES = {
  sm: 'min-h-11 px-5 text-[15px]',
  md: 'min-h-12 px-6 text-[15px]',
  lg: 'min-h-14 px-7 text-base',
};
const BTN_VARIANTS = {
  // On a Moringa panel: Now Yellow with Moringa text (7.7:1).
  yellow: 'bg-yellow text-moringa hover:bg-yellow-dark focus-visible:outline-yellow',
  // On light grounds: Moringa with Fufu text.
  moringa: 'bg-moringa text-fufu hover:bg-moringa-dark focus-visible:outline-moringa',
  // Outlined, for a second action beside a primary.
  'outline-light': 'border border-fufu/35 text-fufu hover:bg-fufu/10 focus-visible:outline-yellow',
  'outline-dark':
    'border-[1.5px] border-moringa text-moringa hover:bg-moringa hover:text-fufu focus-visible:outline-moringa',
};

/**
 * One button for the whole website. Renders a router Link (`to`), a plain link (`href`) or a
 * <button>, and takes an optional trailing arrow.
 */
export const Btn = ({
  to,
  href,
  variant = 'moringa',
  size = 'md',
  arrow = false,
  className,
  children,
  ...rest
}) => {
  const classes = cx(BTN_BASE, BTN_SIZES[size], BTN_VARIANTS[variant], className);
  const content = (
    <>
      {children}
      {arrow && (
        <ArrowRight
          className="h-[18px] w-[18px] shrink-0 transition-transform duration-200 group-hover:translate-x-1"
          strokeWidth={2.25}
          aria-hidden="true"
        />
      )}
    </>
  );
  if (to) {
    return (
      <Link to={to} className={classes} {...rest}>
        {content}
      </Link>
    );
  }
  if (href) {
    return (
      <a href={href} className={classes} {...rest}>
        {content}
      </a>
    );
  }
  return (
    <button type="button" className={classes} {...rest}>
      {content}
    </button>
  );
};

/** The thin circle that sits behind the top right of every dark hero. */
export const HeroArc = ({ tone = 'dark' }) => (
  <span
    aria-hidden="true"
    className={cx(
      'arc-breathe pointer-events-none absolute -right-[18%] -top-[8%] hidden aspect-square w-[min(44vw,620px)] rounded-full border sm:block',
      tone === 'dark' ? 'border-fufu/[0.09]' : 'border-moringa/10'
    )}
  />
);

/** A section band. `tone`: white ground, fufu band, moringa or yellow panel. */
export const Section = ({ tone = 'white', className, children, ...rest }) => (
  <section
    className={cx(
      'py-16 sm:py-20 lg:py-28',
      tone === 'white' && 'bg-surface',
      tone === 'scaffold' && 'bg-scaffold',
      tone === 'fufu' && 'bg-fufu',
      tone === 'moringa' && 'bg-moringa text-fufu',
      tone === 'yellow' && 'bg-yellow text-moringa',
      className
    )}
    {...rest}
  >
    {children}
  </section>
);

/** Eyebrow, headline and optional intro, the way every section opens. */
export const SectionHead = ({ eyebrow, title, intro, tone = 'light', as = 'h2', className }) => (
  <Reveal className={cx('max-w-3xl', className)}>
    {eyebrow && <Eyebrow tone={tone === 'dark' ? 'dark' : 'light'}>{eyebrow}</Eyebrow>}
    <Display as={as} size="h2" tone={tone} className={eyebrow ? 'mt-4' : undefined}>
      {title}
    </Display>
    {intro && (
      <Lead tone={tone === 'dark' ? 'dark' : 'light'} className="mt-5 max-w-2xl">
        {intro}
      </Lead>
    )}
  </Reveal>
);

/** White rounded card with the warm hairline from the design. */
export const Card = ({ as: Tag = 'div', lift = false, className, children, ...rest }) => (
  <Tag
    className={cx(
      'rounded-3xl border border-fufu-border bg-surface p-6 sm:p-7',
      lift &&
        'transition-[translate,box-shadow,border-color] duration-300 hover:-translate-y-1.5 hover:border-moringa/25 hover:shadow-[0_24px_44px_-26px_rgba(15,61,46,0.4)]',
      className
    )}
    {...rest}
  >
    {children}
  </Tag>
);

/** Yellow rounded square holding a line icon (Moringa on Yellow, 7.7:1). */
export const IconTile = ({ icon: Icon, tone = 'yellow', size = 'md', className }) => (
  <span
    aria-hidden="true"
    className={cx(
      'inline-flex shrink-0 items-center justify-center',
      size === 'md'
        ? 'h-12 w-12 rounded-[14px] sm:h-14 sm:w-14 sm:rounded-2xl'
        : 'h-12 w-12 rounded-[14px]',
      tone === 'yellow' && 'bg-yellow text-moringa',
      tone === 'moringa' && 'bg-moringa text-yellow',
      tone === 'fufu' && 'bg-fufu text-moringa',
      className
    )}
  >
    <Icon className="h-6 w-6" strokeWidth={1.85} />
  </span>
);

/** A small rounded label, used for categories and neighbourhoods. */
export const Pill = ({ children, active = false, as: Tag = 'span', className, ...rest }) => (
  <Tag
    className={cx(
      'inline-flex min-h-10 items-center rounded-full border px-4 text-[15px] font-medium transition-colors',
      active ? 'border-moringa bg-moringa text-fufu' : 'border-fufu-border bg-surface text-moringa',
      Tag === 'button' && !active && 'hover:border-moringa',
      className
    )}
    {...rest}
  >
    {children}
  </Tag>
);

/** Ticked list used on Pickup / Delivery cards and the vendor checklist. */
export const CheckList = ({ items, tone = 'dark', className }) => (
  <ul className={cx('space-y-3', className)}>
    {items.map((item) => (
      <li key={item} className="flex items-start gap-3 text-base leading-snug">
        <Check
          className={cx(
            'mt-0.5 h-5 w-5 shrink-0',
            tone === 'dark' ? 'text-yellow' : 'text-moringa'
          )}
          strokeWidth={2.5}
          aria-hidden="true"
        />
        <span>{item}</span>
      </li>
    ))}
  </ul>
);

/** One question that opens and closes. Keyboard and screen-reader friendly. */
export const AccordionItem = ({ question, children, defaultOpen = false, tone = 'light' }) => {
  const [open, setOpen] = useState(defaultOpen);
  const id = useId();
  return (
    <div
      className={cx(
        'rounded-2xl border bg-surface transition-colors',
        open ? 'border-moringa/30' : 'border-fufu-border',
        tone === 'fufu' && 'bg-surface'
      )}
    >
      <h3>
        <button
          type="button"
          id={`${id}-q`}
          aria-expanded={open}
          aria-controls={`${id}-a`}
          onClick={() => setOpen((v) => !v)}
          className="flex w-full items-center justify-between gap-4 rounded-2xl px-5 py-4 text-left text-[1.0625rem] font-semibold leading-snug text-moringa focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-moringa sm:px-6 sm:py-5"
        >
          <span>{question}</span>
          {open ? (
            <Minus className="h-5 w-5 shrink-0" strokeWidth={2} aria-hidden="true" />
          ) : (
            <Plus className="h-5 w-5 shrink-0" strokeWidth={2} aria-hidden="true" />
          )}
        </button>
      </h3>
      <div
        id={`${id}-a`}
        role="region"
        aria-labelledby={`${id}-q`}
        className={cx(
          'grid transition-[grid-template-rows] duration-300 ease-out',
          open ? 'grid-rows-[1fr]' : 'grid-rows-[0fr]'
        )}
      >
        <div className="overflow-hidden">
          <div className="px-5 pb-5 text-base leading-relaxed text-moringa-muted sm:px-6 sm:pb-6">
            {children}
          </div>
        </div>
      </div>
    </div>
  );
};

/** "Coming soon" tag, used wherever a feature is announced but not switched on. */
export const SoonTag = ({ tone = 'light', className }) => (
  <span
    className={cx(
      'inline-flex items-center rounded-full px-3 py-1 font-mono text-xs font-medium uppercase tracking-[0.16em]',
      tone === 'light' && 'bg-moringa text-yellow',
      tone === 'dark' && 'bg-yellow text-moringa',
      tone === 'outline' && 'border border-moringa/40 text-moringa',
      className
    )}
  >
    Coming soon
  </span>
);
