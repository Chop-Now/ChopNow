import React, { useEffect, useState } from 'react';
import { analyticsService } from '../services';
import { MARKETPLACE_PATH } from './config';
import { AppPickupScreen, AppWelcomeScreen, PhoneFrame, StoreBadges } from './PhoneMockup';
import { Reveal } from './motion';
import { Btn, Container, Display, Eyebrow, HeroArc, Lead, cx } from './ui';

/** The dark opening band every inner page starts with: eyebrow, big headline, intro, actions. */
export const PageHero = ({ eyebrow, title, intro, actions, aside, size = 'h1', className }) => (
  <section className={cx('relative overflow-hidden bg-moringa', className)}>
    <HeroArc />
    <Container className="relative py-14 sm:py-20 lg:py-24">
      <div
        className={cx(
          'grid items-center gap-12',
          aside && 'lg:grid-cols-[1.05fr_0.95fr] lg:gap-16'
        )}
      >
        <div>
          <Eyebrow tone="dark">{eyebrow}</Eyebrow>
          <Display as="h1" size={size} tone="dark" className="mt-5">
            {title}
          </Display>
          {intro && (
            <Lead tone="dark" className="mt-6 max-w-xl">
              {intro}
            </Lead>
          )}
          {actions && (
            <div className="mt-8 flex flex-col gap-3 sm:flex-row sm:flex-wrap">{actions}</div>
          )}
        </div>
        {aside}
      </div>
    </Container>
  </section>
);

/** Yellow band that sends people into the marketplace, with the app shown beside it. */
export const GetStartedBand = () => (
  <section id="get-the-app" className="overflow-hidden bg-yellow">
    <Container className="grid items-center gap-14 py-16 sm:py-20 lg:grid-cols-[1.05fr_0.95fr] lg:py-24">
      <Reveal>
        <Eyebrow tone="yellow">Get the app</Eyebrow>
        <Display as="h2" size="h2" tone="yellow" className="mt-4">
          Good food is waiting near you.
        </Display>
        <Lead tone="yellow" className="mt-5 max-w-xl">
          Find surplus food from shops near you, pay with MTN MoMo or Airtel Money and collect it
          with a pickup code. Use the website now, or get the app.
        </Lead>
        <div className="mt-8 flex flex-col gap-6">
          <div>
            <Btn to={MARKETPLACE_PATH} variant="moringa" size="lg" arrow>
              Find food near you
            </Btn>
          </div>
          <div>
            <p className="mb-3 font-mono text-[12px] uppercase tracking-[0.18em] text-moringa">
              The mobile app
            </p>
            <StoreBadges />
          </div>
        </div>
      </Reveal>
      <div className="relative mx-auto flex w-full max-w-[34rem] items-start justify-center gap-4 sm:gap-6 lg:justify-end">
        <Reveal variant="scale" delay={120} className="shrink-0">
          <PhoneFrame className="float-slow mx-0 shrink-0 [--fd:7s] [--float:-12px]">
            <AppWelcomeScreen />
          </PhoneFrame>
        </Reveal>
        <Reveal variant="scale" delay={260} className="mt-12 hidden shrink-0 sm:block">
          <PhoneFrame className="float-slow mx-0 shrink-0 [--fd:8s] [--fdelay:-3s] [--float:10px]">
            <AppPickupScreen />
          </PhoneFrame>
        </Reveal>
      </div>
    </Container>
  </section>
);

// The factor table the server publishes (GET /api/analytics/impact/methodology). Used by the Impact page and
// by the Home page's numbers, so the website can never quote a factor the platform does not use.
export const useImpactMethod = () => {
  const [state, setState] = useState({ method: null, failed: false });
  useEffect(() => {
    let alive = true;
    analyticsService
      .getImpactMethodology()
      .then((method) => alive && setState({ method, failed: false }))
      .catch(() => alive && setState({ method: null, failed: true }));
    return () => {
      alive = false;
    };
  }, []);
  return state;
};
