import React from 'react';
import { Link } from 'react-router-dom';
import { ArrowRight } from 'lucide-react';
import Header from './Header';
import Footer from './Footer';

/** 404: Moringa page, Now Yellow "404" in Anton, two ways out; site header and footer. */
const NotFound = () => (
  <>
    <Header />
    {/* pt clears the absolutely positioned header */}
    <div className="flex min-h-dvh flex-col items-center justify-center bg-moringa px-6 pb-24 pt-32 text-center">
      <p
        aria-hidden="true"
        className="font-display leading-none text-yellow"
        style={{ fontSize: 'clamp(7rem, 22vw, 16rem)' }}
      >
        404
      </p>
      <h1
        className="mt-2 font-display uppercase leading-none text-fufu"
        style={{ fontSize: 'clamp(2rem, 6vw, 5rem)' }}
      >
        We could not find that page.
      </h1>
      <p className="mx-auto mt-6 max-w-lg text-base leading-relaxed text-fufu/85 md:text-lg">
        The page may have moved or no longer exists. Try one of these instead.
      </p>
      <div className="mt-8 flex w-full flex-col items-center gap-3 sm:w-auto sm:flex-row">
        <Link
          to="/"
          className="flex h-14 w-full items-center justify-center gap-3 rounded-xl bg-yellow px-8 text-base font-semibold text-char transition hover:bg-yellow-dark active:scale-95 sm:w-auto md:text-lg"
        >
          Back to home
          <ArrowRight size={20} aria-hidden="true" />
        </Link>
        <Link
          to="/#faqs"
          className="flex h-14 w-full items-center justify-center rounded-xl border border-fufu/50 px-8 text-base font-semibold text-fufu transition hover:bg-fufu/10 active:scale-95 sm:w-auto md:text-lg"
        >
          Help centre
        </Link>
      </div>
    </div>
    <Footer />
  </>
);

export default NotFound;
