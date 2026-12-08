import React, { useEffect } from 'react';
import { useLocation } from 'react-router-dom';
import toast from 'react-hot-toast';
import { MapPin, Tag, Wallet } from 'lucide-react';
import jollofPlatedPhoto from '../assets/site/jollof-plated.jpg';
import jollofChickenPhoto from '../assets/site/jollof-chicken.jpg';
import fufuSoupPhoto from '../assets/site/fufu-soup.jpg';
import puffPuffPhoto from '../assets/site/puff-puff.jpg';
import jollofSkewersPhoto from '../assets/site/jollof-skewers.jpg';
import SiteLayout from '../site/SiteLayout';
import Seo from '../site/Seo';
import LiveDeals from '../site/LiveDeals';
import { GetStartedBand } from '../site/sections';
import { BUSINESS_SIGNUP_PATH, MARKETPLACE_PATH } from '../site/config';
import HowItWorksSection from '../site/home/HowItWorksSection';
import MarqueeBand from '../site/home/MarqueeBand';
import { Reveal } from '../site/motion';
import ImpactSection from '../site/home/ImpactSection';
import AboutSection from '../site/home/AboutSection';
import FaqSection, { ALL_FAQS } from './FAQ';
import { company } from '../config/company';
import { SITE_URL } from '../site/seoData';
import {
  Btn,
  Container,
  Display,
  Eyebrow,
  HeroArc,
  Lead,
  Section,
  SectionHead,
  SoonTag,
} from '../site/ui';

const Hero = () => (
  <section className="relative overflow-hidden bg-moringa">
    <HeroArc />
    <Container className="relative grid items-center gap-12 py-12 sm:py-16 lg:grid-cols-[1.08fr_0.92fr] lg:gap-8 lg:py-24">
      <div>
        <Eyebrow tone="dark" className="rise">
          Good food. Less waste.
        </Eyebrow>
        <Display as="h1" size="hero" tone="dark" className="rise mt-5 [--d:90ms]">
          Rescue good food at great prices.
        </Display>
        <Lead tone="dark" className="rise mt-6 max-w-[34rem] [--d:220ms]">
          Bakeries, restaurants and grocers in Kigali sell their surplus food at up to 70% off. You
          reserve it online and pick it up.
        </Lead>
        <div className="rise mt-8 flex flex-col gap-3 [--d:340ms] sm:flex-row">
          <Btn to={MARKETPLACE_PATH} variant="yellow" size="lg" arrow>
            Find food near you
          </Btn>
          <Btn to="/for-businesses" variant="outline-light" size="lg">
            Sell your surplus
          </Btn>
        </div>
        <ul className="rise mt-9 flex flex-wrap gap-x-6 gap-y-3 text-[15px] font-medium text-fufu [--d:460ms]">
          {[
            [Tag, 'Up to 70% off'],
            [Wallet, 'MoMo and Airtel Money'],
            [MapPin, 'Pickup near you'],
          ].map(([Icon, label]) => (
            <li key={label} className="flex items-center gap-2">
              <Icon className="h-5 w-5 text-yellow" strokeWidth={1.85} aria-hidden="true" />
              {label}
            </li>
          ))}
        </ul>
      </div>

      {/* Photo collage */}
      <div
        className="relative mx-auto h-[360px] w-full max-w-[520px] sm:h-[460px] lg:h-[520px]"
        aria-hidden="true"
      >
        <img
          src={jollofPlatedPhoto}
          alt=""
          width="600"
          height="750"
          className="collage-card absolute left-0 top-[14%] aspect-[4/5] w-[46%] -rotate-[5deg] rounded-[1.6rem] object-cover shadow-[0_24px_44px_-22px_rgba(0,0,0,0.6)] [--d:200ms] [--fd:7.5s] [--float:-9px] [--fx:-40px] [--fy:30px]"
        />
        <img
          src={jollofChickenPhoto}
          alt=""
          width="600"
          height="750"
          fetchPriority="high"
          className="collage-card absolute right-0 top-0 aspect-[4/5] w-[52%] rotate-[3deg] rounded-[1.6rem] object-cover shadow-[0_24px_44px_-22px_rgba(0,0,0,0.6)] [--d:80ms] [--fd:8.5s] [--float:11px] [--fx:40px] [--fy:-10px]"
        />
        <img
          src={fufuSoupPhoto}
          alt=""
          width="750"
          height="600"
          className="collage-card absolute bottom-0 left-[20%] aspect-[5/4] w-[56%] -rotate-[2deg] rounded-[1.6rem] border-[5px] border-moringa object-cover shadow-[0_24px_44px_-22px_rgba(0,0,0,0.6)] [--d:340ms] [--fd:6.5s] [--float:-12px] [--fy:60px]"
        />
        <span className="badge-pop absolute bottom-[10%] right-[2%] rotate-[4deg] rounded-full bg-pepper px-4 py-2 font-mono text-[12px] font-medium uppercase tracking-[0.14em] text-char shadow-lg [--d:900ms]">
          Up to 70% off
        </span>
      </div>
    </Container>
  </section>
);

const Deals = () => (
  <Section tone="fufu">
    <Container>
      <SectionHead
        eyebrow={
          <span className="inline-flex items-center gap-2.5">
            <span className="relative flex h-2.5 w-2.5" aria-hidden="true">
              <span className="absolute inline-flex h-full w-full animate-ping rounded-full bg-pepper opacity-60" />
              <span className="relative inline-flex h-2.5 w-2.5 rounded-full bg-pepper" />
            </span>
            Ending soon
          </span>
        }
        title="Deals near you right now."
        intro="Live listings from shops across Kigali. They change every day."
      />
      <div className="mt-10">
        <LiveDeals />
      </div>
    </Container>
  </Section>
);

const Partners = () => (
  <Section tone="white">
    <Container className="grid gap-6 lg:grid-cols-2">
      <Reveal
        as="article"
        className="group flex flex-col overflow-hidden rounded-[2rem] bg-moringa"
      >
        <img
          src={puffPuffPhoto}
          alt="Golden puff-puff in a wax-print basket, the kind of snack a bakery or kitchen lists on ChopNow"
          width="900"
          height="560"
          loading="lazy"
          className="aspect-[16/9] w-full object-cover transition-transform duration-700 ease-out group-hover:scale-[1.04]"
        />
        <div className="flex flex-1 flex-col items-start p-7 sm:p-9">
          <Eyebrow tone="dark">For businesses</Eyebrow>
          <Display as="h2" size="h2" tone="dark" className="mt-4">
            Turn surplus into sales.
          </Display>
          <Lead tone="dark" className="mt-4">
            List what did not sell, reach nearby customers and get paid by Mobile Money.
          </Lead>
          <Btn to={BUSINESS_SIGNUP_PATH} variant="yellow" size="lg" arrow className="mt-8">
            Register your business
          </Btn>
        </div>
      </Reveal>

      <Reveal
        as="article"
        delay={120}
        className="group flex flex-col overflow-hidden rounded-[2rem] bg-yellow"
      >
        <img
          src={jollofSkewersPhoto}
          alt="Jollof rice with grilled chicken skewers, a prepared meal from a restaurant"
          width="900"
          height="560"
          loading="lazy"
          className="aspect-[16/9] w-full object-cover transition-transform duration-700 ease-out group-hover:scale-[1.04]"
        />
        <div className="flex flex-1 flex-col items-start p-7 sm:p-9">
          <div className="flex flex-wrap items-center gap-3">
            <Eyebrow tone="yellow">For riders</Eyebrow>
            <SoonTag />
          </div>
          <Display as="h2" size="h2" tone="yellow" className="mt-4">
            Deliver and earn.
          </Display>
          <Lead tone="yellow" className="mt-4">
            Delivery with ChopNow riders is coming soon. We will tell you the day riders can apply.
          </Lead>
          <Btn to="/riders" variant="moringa" size="lg" arrow className="mt-8">
            Get notified
          </Btn>
        </div>
      </Reveal>
    </Container>
  </Section>
);

const Home = () => {
  const { hash } = useLocation();

  // Brevo's newsletter confirmation link lands on "/#subscribed".
  useEffect(() => {
    if (hash === '#subscribed') {
      toast.success("You're subscribed. Thanks for joining the ChopNow newsletter!");
    }
  }, [hash]);

  return (
    <SiteLayout>
      <Seo
        path="/"
        jsonLd={[
          {
            '@context': 'https://schema.org',
            '@type': 'Organization',
            name: 'ChopNow',
            legalName: company.legalName,
            url: `${SITE_URL}/`,
            address: { '@type': 'PostalAddress', addressLocality: 'Kigali', addressCountry: 'RW' },
          },
          {
            '@context': 'https://schema.org',
            '@type': 'FAQPage',
            mainEntity: ALL_FAQS.map((f) => ({
              '@type': 'Question',
              name: f.question,
              acceptedAnswer: { '@type': 'Answer', text: f.answer },
            })),
          },
        ]}
      />
      <Hero />
      <MarqueeBand />
      <HowItWorksSection />
      <Deals />
      <Partners />
      <ImpactSection />
      <AboutSection />
      <FaqSection />
      <GetStartedBand />
    </SiteLayout>
  );
};

export default Home;
