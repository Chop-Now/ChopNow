import React from 'react';
import { Link } from 'react-router-dom';
import BrandLogo from './BrandLogo';
import jollofFishPhoto from '../../assets/site/jollof-fish.jpg';
import jollofChickenPhoto from '../../assets/site/jollof-chicken.jpg';

/* Shared look for every sign-in / sign-up / recovery screen: a Moringa brand panel on the left
   (desktop only) and the form on the scaffold ground on the right. Behaviour stays in each page. */

/** Class names the auth forms share, so every field and button looks the same. */
export const authField =
  'flex h-12 w-full items-center gap-3 overflow-hidden rounded-xl border border-surface-border bg-white px-4 transition-colors focus-within:border-moringa focus-within:ring-2 focus-within:ring-moringa/20';
export const authInput =
  'h-full w-full bg-transparent text-sm text-char outline-none placeholder:text-gray-500';
export const authPrimaryBtn =
  'inline-flex min-h-12 w-full items-center justify-center rounded-xl bg-moringa px-6 text-[15px] font-semibold text-fufu transition-colors hover:bg-moringa-dark focus-visible:outline-2 focus-visible:outline-offset-[3px] focus-visible:outline-moringa active:translate-y-px disabled:cursor-not-allowed disabled:opacity-60';
export const authSecondaryBtn =
  'inline-flex min-h-12 w-full items-center justify-center gap-3 rounded-xl border border-surface-border bg-white px-5 text-[15px] font-semibold text-moringa transition-colors hover:border-moringa focus-visible:outline-2 focus-visible:outline-offset-[3px] focus-visible:outline-moringa active:translate-y-px';
export const authLink = 'font-semibold text-moringa underline-offset-4 hover:underline';

/** The brand panel: logo, headline, and two tilted photos with the discount tag. */
const BrandPanel = () => (
  <aside className="relative hidden h-screen w-1/2 overflow-hidden bg-moringa md:fixed md:left-0 md:top-0 md:flex md:flex-col md:justify-between md:px-12 md:py-10 lg:px-16">
    <span
      aria-hidden="true"
      className="pointer-events-none absolute -right-[20%] -top-[10%] aspect-square w-[70%] rounded-full border border-fufu/[0.09]"
    />
    <Link to="/" aria-label="ChopNow home" className="relative z-10 inline-flex w-fit">
      <BrandLogo onDark height={34} />
    </Link>

    <div className="relative z-10 mx-auto w-full max-w-md">
      <div className="relative h-[250px] lg:h-[290px]">
        <img
          src={jollofFishPhoto}
          alt=""
          className="absolute left-0 top-0 h-[190px] w-[62%] -rotate-[3deg] rounded-2xl object-cover shadow-xl lg:h-[220px]"
        />
        <img
          src={jollofChickenPhoto}
          alt=""
          className="absolute right-0 top-[50px] h-[190px] w-[46%] rotate-[3deg] rounded-2xl border-4 border-moringa object-cover shadow-xl lg:top-[56px] lg:h-[220px]"
        />
        <span className="absolute bottom-0 left-4 -rotate-[4deg] rounded-lg bg-pepper px-3.5 py-2 font-mono text-[12px] font-bold uppercase tracking-[0.14em] text-char">
          Up to 70% off
        </span>
      </div>
    </div>

    <div className="relative z-10 max-w-md">
      <p className="font-display text-[clamp(2.5rem,4.2vw,3.75rem)] uppercase leading-[0.98] text-fufu">
        Good food, not waste.
      </p>
      <p className="mt-4 text-[1.0625rem] leading-relaxed text-fufu/85">
        Rescue surplus food from shops and restaurants in Kigali at a fraction of the price.
      </p>
    </div>
  </aside>
);

/**
 * Wraps an auth page. `wide` gives long forms (sign up) more room; `top` aligns the form to the
 * top instead of centring it, for pages that grow while the person fills them in.
 */
const AuthShell = ({ children, wide = false, top = false }) => (
  <div className="min-h-dvh w-full bg-scaffold">
    <BrandPanel />
    <main
      className={`flex min-h-dvh w-full flex-col items-center px-4 py-8 sm:px-6 md:ml-[50%] md:w-1/2 ${
        top ? 'justify-start' : 'justify-center'
      }`}
    >
      <Link to="/" aria-label="ChopNow home" className="mb-8 md:hidden">
        <BrandLogo height={34} />
      </Link>
      <div
        className={`w-full rounded-3xl border border-surface-border bg-white p-5 shadow-[0_8px_30px_rgba(15,61,46,0.06)] sm:p-8 md:p-10 ${
          wide ? 'max-w-2xl' : 'max-w-lg'
        }`}
      >
        {children}
      </div>
    </main>
  </div>
);

export default AuthShell;
