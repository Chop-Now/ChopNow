import React from 'react';
import { HelpCircle, Leaf } from 'lucide-react';
import { useImpactMethod } from '../sections';
import { Reveal, RevealGroup, revealIndex } from '../motion';
import {
  Btn,
  Card,
  Container,
  Display,
  Eyebrow,
  IconTile,
  Lead,
  Section,
  SectionHead,
} from '../ui';

const RULES = [
  {
    title: '1. Meals rescued',
    text: 'One per item in a completed order. Refunded orders are not counted.',
  },
  {
    title: '2. Food rescued (kg)',
    text: "Quantity times the item's weight: the unit the shop sells by, a weight in the listing title, or a typical weight for the category.",
  },
  {
    title: '3. CO2e and water',
    text: 'Kilograms rescued times a factor for each food category.',
  },
];

const ImpactSection = () => {
  const { method } = useImpactMethod();

  return (
    <div id="impact">
      <section className="bg-moringa text-fufu">
        <Container className="grid items-center gap-12 py-16 sm:py-20 lg:grid-cols-2 lg:gap-16 lg:py-28">
          <Reveal>
            <Eyebrow tone="dark">Our impact</Eyebrow>
            <Display as="h2" size="h2" tone="dark" className="mt-4">
              Every bag is food that did not go to waste.
            </Display>
            <Lead tone="dark" className="mt-5 max-w-xl">
              We count meals rescued, kilograms of food saved and the CO2e that saves, every time an
              order is collected. Here is how we count it, and what we do not.
            </Lead>
          </Reveal>
          <RevealGroup as="dl" className="grid grid-cols-2 gap-4">
            {[
              ['1 meal', 'Counted for each item collected'],
              ['Kg', 'Food weight is worked out from each listing'],
              ['Collected', 'Only collected orders add to your impact'],
              ['Open', 'Our method and sources are public'],
            ].map(([big, label], i) => (
              <div
                key={big + label}
                style={revealIndex(i)}
                className="reveal-child flex flex-col rounded-3xl border border-fufu/10 bg-moringa-soft p-5 transition-[translate,border-color] duration-300 hover:-translate-y-1.5 hover:border-yellow/50 sm:p-6"
              >
                <dt className="mt-2 block text-[15px] leading-snug text-fufu/85">{label}</dt>
                <dd className="order-first font-display text-[clamp(1.75rem,3.4vw,2.5rem)] uppercase leading-none text-yellow">
                  {big}
                </dd>
              </div>
            ))}
          </RevealGroup>
        </Container>
      </section>

      <Section tone="white">
        <Container>
          <SectionHead
            eyebrow="Methodology"
            title="How we calculate impact."
            intro="Impact is worked out when each order is collected, using three simple rules. The figures are estimates, not measurements."
          />
          <ol className="mt-10 grid gap-5 md:grid-cols-3 lg:mt-14 lg:gap-6">
            {RULES.map((r, i) => (
              <Reveal as="li" key={r.title} delay={i * 110}>
                <Card lift className="h-full">
                  <h3 className="font-display text-[1.5rem] uppercase leading-none text-moringa">
                    {r.title}
                  </h3>
                  <p className="mt-3 text-base leading-relaxed text-moringa-muted">{r.text}</p>
                </Card>
              </Reveal>
            ))}
          </ol>
        </Container>
      </Section>

      <Section tone="fufu">
        <Container>
          <SectionHead eyebrow="Your part" title="What counts, and what does not." />
          <div className="mt-10 grid gap-5 md:grid-cols-2 lg:gap-6">
            <Reveal>
              <Card lift className="h-full">
                <IconTile icon={HelpCircle} tone="fufu" />
                <h3 className="mt-5 font-display text-[1.5rem] uppercase leading-none text-moringa">
                  What we do not count
                </h3>
                <p className="mt-3 text-base leading-relaxed text-moringa-muted">
                  Refunded orders, and methane from landfill. The figures sit on the cautious side,
                  so we would rather under-count than over-claim.
                </p>
              </Card>
            </Reveal>
            <Reveal delay={120}>
              <Card lift className="h-full">
                <IconTile icon={Leaf} tone="fufu" />
                <h3 className="mt-5 font-display text-[1.5rem] uppercase leading-none text-moringa">
                  Your own impact
                </h3>
                <p className="mt-3 text-base leading-relaxed text-moringa-muted">
                  Every customer and shop sees their own totals and badges, updated when each order
                  is collected.
                </p>
                <Btn to="/my-impact" variant="outline-dark" className="mt-5" arrow>
                  See my impact
                </Btn>
              </Card>
            </Reveal>
          </div>

          {method?.sources?.length > 0 && (
            <Reveal className="mt-14">
              <Display as="h3" size="h3">
                Sources
              </Display>
              <Lead className="mt-3 max-w-3xl text-base sm:text-base">
                Our figures follow published research. The sources are listed here.
              </Lead>
              <ul className="mt-5 max-w-3xl space-y-2 text-base text-moringa-muted">
                {method.sources.map((s) => (
                  <li key={s.name}>
                    {s.name}: <em>{s.use}</em>
                  </li>
                ))}
              </ul>
            </Reveal>
          )}
        </Container>
      </Section>
    </div>
  );
};

export default ImpactSection;
