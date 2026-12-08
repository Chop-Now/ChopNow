import React from 'react';
import { Leaf, MapPin, ShieldCheck, Tag } from 'lucide-react';
import spreadPhoto from '../../assets/site/african-spread.jpg';
import egusiPhoto from '../../assets/site/egusi-soup.jpg';
import jollofFishPhoto from '../../assets/site/jollof-fish.jpg';
import { company } from '../../config/company';
import { Btn, Card, Container, Display, Eyebrow, IconTile, Section, SectionHead } from '../ui';
import { MARKETPLACE_PATH } from '../config';
import { Reveal } from '../motion';

const VALUES = [
  { icon: Leaf, title: 'Waste less', text: 'Every bag rescued counts.' },
  {
    icon: Tag,
    title: 'Fair for everyone',
    text: 'Good prices for customers, real income for shops.',
  },
  {
    icon: ShieldCheck,
    title: 'Honest numbers',
    text: 'We would rather under-count our impact than over-claim it.',
  },
  {
    icon: MapPin,
    title: 'Built for Kigali',
    text: 'Mobile Money first, local shops, local people.',
  },
];

const AboutSection = () => (
  <div id="about">
    <Section tone="white">
      <Container className="grid items-center gap-12 lg:grid-cols-[1fr_1fr] lg:gap-16">
        <Reveal>
          <Eyebrow>About ChopNow</Eyebrow>
          <Display as="h2" size="h2" className="mt-4">
            Good food deserves to be eaten.
          </Display>
          <div className="mt-6 space-y-5 text-[1.0625rem] leading-relaxed sm:text-[1.1875rem]">
            <p className="font-medium text-moringa">
              We are a Kigali food-rescue startup. Every evening, good food goes unsold: bread baked
              that morning, meals cooked for a lunch rush that never came, fruit that is perfectly
              fine but not perfect looking.
            </p>
            <p className="text-moringa-muted">
              ChopNow connects that food with people nearby who want a good meal at a fair price.
              Shops earn from what would have been thrown away, customers save money, and less food
              ends up in landfill.
            </p>
          </div>
        </Reveal>
        <Reveal
          variant="scale"
          delay={150}
          className="relative mx-auto h-[320px] w-full max-w-[520px] sm:h-[400px]"
          aria-hidden="true"
        >
          <img
            src={jollofFishPhoto}
            alt=""
            width="600"
            height="520"
            loading="lazy"
            className="absolute left-0 top-[8%] aspect-[6/5] w-[50%] -rotate-[4deg] rounded-[1.5rem] object-cover"
          />
          <img
            src={egusiPhoto}
            alt=""
            width="600"
            height="640"
            loading="lazy"
            className="absolute right-0 top-0 aspect-[15/16] w-[52%] rotate-[3deg] rounded-[1.5rem] object-cover"
          />
          <img
            src={spreadPhoto}
            alt=""
            width="720"
            height="560"
            loading="lazy"
            className="absolute bottom-0 left-[16%] aspect-[9/7] w-[58%] -rotate-[1.5deg] rounded-[1.5rem] border-[5px] border-surface object-cover"
          />
        </Reveal>
      </Container>
    </Section>

    <Section tone="fufu">
      <Container>
        <SectionHead eyebrow="What we believe" title="Our values." />
        <ul className="mt-10 grid gap-5 sm:grid-cols-2 lg:mt-14 lg:grid-cols-4 lg:gap-6">
          {VALUES.map((v, i) => (
            <Reveal as="li" key={v.title} delay={i * 90}>
              <Card lift className="h-full">
                <IconTile icon={v.icon} />
                <h3 className="mt-5 font-display text-[1.5rem] uppercase leading-none text-moringa">
                  {v.title}
                </h3>
                <p className="mt-3 text-base leading-relaxed text-moringa-muted">{v.text}</p>
              </Card>
            </Reveal>
          ))}
        </ul>
        <Reveal className="mt-12 flex flex-col gap-6 rounded-[2rem] bg-moringa p-7 sm:flex-row sm:items-center sm:justify-between sm:p-10">
          <address className="not-italic">
            <p className="font-mono text-[12px] uppercase tracking-[0.18em] text-yellow">
              Where we are
            </p>
            <p className="mt-3 text-lg font-semibold text-fufu">{company.legalName}</p>
            <p className="mt-1 max-w-xl text-base leading-relaxed text-fufu/80">
              {company.address}
            </p>
          </address>
          <div className="flex flex-col gap-3 sm:flex-row">
            <Btn to={MARKETPLACE_PATH} variant="yellow" size="lg" arrow>
              Find food near you
            </Btn>
            <Btn to="/contact-us" variant="outline-light" size="lg">
              Contact us
            </Btn>
          </div>
        </Reveal>
      </Container>
    </Section>
  </div>
);

export default AboutSection;
