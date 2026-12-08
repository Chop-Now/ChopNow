import React from 'react';
import { Helmet } from 'react-helmet-async';
import SiteLayout from '../site/SiteLayout';
import { Btn, Container } from '../site/ui';

/** 404: the design's centred Anton "404", kept out of search results. */
const NotFound = () => (
  <SiteLayout>
    <Helmet>
      <title>Page not found | ChopNow</title>
      <meta name="robots" content="noindex, nofollow" />
    </Helmet>
    <section className="bg-moringa">
      <Container className="flex flex-col items-center py-20 text-center sm:py-28 lg:py-32">
        <p
          aria-hidden="true"
          className="font-display text-[clamp(7rem,24vw,13rem)] leading-[0.85] text-yellow"
        >
          404
        </p>
        <h1 className="mt-4 font-display text-[clamp(2rem,5.4vw,4rem)] uppercase leading-none text-fufu text-balance">
          We could not find that page.
        </h1>
        <p className="mx-auto mt-6 max-w-md text-[1.0625rem] leading-relaxed text-fufu/85 sm:text-lg">
          The page may have moved or no longer exists. Try one of these instead.
        </p>
        <div className="mt-8 flex flex-col gap-3 sm:flex-row">
          <Btn to="/" variant="yellow" size="lg" arrow>
            Back to home
          </Btn>
          <Btn to="/#faq" variant="outline-light" size="lg">
            Help centre
          </Btn>
        </div>
      </Container>
    </section>
  </SiteLayout>
);

export default NotFound;
