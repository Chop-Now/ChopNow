import React from 'react';
import { Clock, MapPin, Store, Wallet } from 'lucide-react';
import SiteLayout from '../site/SiteLayout';
import Seo from '../site/Seo';
import { PageHero } from '../site/sections';
import { NewsletterForm } from '../site/SiteFooter';
import { MARKETPLACE_PATH } from '../site/config';
import { Btn, Card, Container, Eyebrow, IconTile, Section, SectionHead, SoonTag } from '../site/ui';

const PLANS = [
  {
    icon: Clock,
    title: 'Ride when you want',
    text: 'Go online when it suits you. No fixed shifts.',
  },
  {
    icon: Wallet,
    title: 'Get paid to Mobile Money',
    text: 'Request payouts of what you earn to your MoMo number.',
  },
  {
    icon: MapPin,
    title: 'Short city trips',
    text: 'Deliveries between Kigali shops and the people who ordered from them.',
  },
];

/** A drawn map: shop pin, dotted route, home pin. Illustration only. */
const RouteArt = () => (
  <div
    aria-hidden="true"
    className="relative mx-auto aspect-[7/5] w-full max-w-[560px] overflow-hidden rounded-[1.75rem] bg-fufu-dim lg:ml-auto"
  >
    <span className="absolute -left-[4%] top-[62%] h-4 w-[110%] -rotate-[10deg] bg-surface" />
    <span className="absolute left-[24%] -top-[10%] h-[130%] w-4 rotate-[12deg] bg-surface" />
    <span className="absolute left-[74%] -top-[10%] h-[130%] w-3.5 rotate-[3deg] bg-surface" />
    <svg viewBox="0 0 560 400" className="absolute inset-0 h-full w-full">
      <path
        d="M120 250 H430 Q470 250 470 290 V330"
        fill="none"
        stroke="#0F3D2E"
        strokeWidth="5"
        strokeDasharray="12 10"
        strokeLinecap="round"
        transform="translate(0 -110) scale(1)"
      />
    </svg>
    <span className="absolute left-[16%] top-[56%] flex h-11 w-11 items-center justify-center rounded-full bg-moringa text-yellow">
      <Store className="h-5 w-5" />
    </span>
    <span className="absolute left-[78%] top-[18%] flex h-11 w-11 items-center justify-center rounded-full border-2 border-moringa bg-yellow text-moringa">
      <MapPin className="h-5 w-5" />
    </span>
    <span className="absolute bottom-4 right-4 rounded-xl bg-surface px-4 py-2 text-sm font-bold text-moringa shadow">
      Coming soon
    </span>
  </div>
);

const Riders = () => (
  <SiteLayout>
    <Seo path="/riders" crumb="Riders" />
    <PageHero
      eyebrow="For riders"
      title="Deliver and earn."
      intro="Rider deliveries are coming soon. Pick up rescued food from local shops and deliver it across Kigali, on your own schedule. Leave your email and we will tell you the day riders can apply."
      actions={
        <div className="w-full max-w-md">
          <NewsletterForm tone="dark" />
        </div>
      }
      aside={<RouteArt />}
    />

    <Section tone="white">
      <Container>
        <div className="flex flex-wrap items-center gap-3">
          <Eyebrow>What we are planning</Eyebrow>
          <SoonTag tone="outline" />
        </div>
        <SectionHead title="Good work, flexible hours." className="mt-4" />
        <ul className="mt-10 grid gap-5 md:grid-cols-3 lg:mt-14 lg:gap-6">
          {PLANS.map((p) => (
            <li key={p.title}>
              <Card className="h-full">
                <IconTile icon={p.icon} />
                <h3 className="mt-5 font-display text-[1.5rem] uppercase leading-none text-moringa">
                  {p.title}
                </h3>
                <p className="mt-3 text-base leading-relaxed text-moringa-muted">{p.text}</p>
              </Card>
            </li>
          ))}
        </ul>
        <p className="mt-8 max-w-2xl text-[15px] text-moringa-muted">
          Nothing here is open yet, and details can change before launch. Until then, you can still
          rescue food as a customer, or sell your own surplus as a business.
        </p>
        <div className="mt-6 flex flex-col gap-3 sm:flex-row">
          <Btn to={MARKETPLACE_PATH} variant="moringa" size="lg" arrow>
            Find food near you
          </Btn>
          <Btn to="/for-businesses" variant="outline-dark" size="lg">
            Sell your surplus
          </Btn>
        </div>
      </Container>
    </Section>
  </SiteLayout>
);

export default Riders;
