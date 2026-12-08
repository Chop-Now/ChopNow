import React from 'react';
import spreadPhoto from '../../assets/site/african-spread.jpg';
import egusiPhoto from '../../assets/site/egusi-soup.jpg';
import jollofFishPhoto from '../../assets/site/jollof-fish.jpg';
import { Container, Display, Eyebrow, Section } from '../ui';
import { Reveal } from '../motion';

const AboutSection = () => (
  <div id="about">
    <Section tone="white">
      <Container className="grid items-center gap-12 lg:grid-cols-[1fr_1fr] lg:gap-16">
        <Reveal>
          <Eyebrow>About ChopNow</Eyebrow>
          <Display as="h2" size="h2" className="mt-4">
            A marketplace for surplus food.
          </Display>
          <div className="mt-6 space-y-5 text-[1.0625rem] leading-relaxed sm:text-[1.1875rem]">
            <p className="font-medium text-moringa">
              ChopNow connects bakeries, restaurants and grocers in Kigali with customers who want
              good food at a lower price.
            </p>
            <p className="text-moringa-muted">
              Shops list their surplus at a reduced price. Customers reserve it online, pay with
              Mobile Money and collect it from the shop. Shops recover income, customers save money,
              and less food goes to waste.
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
  </div>
);

export default AboutSection;
