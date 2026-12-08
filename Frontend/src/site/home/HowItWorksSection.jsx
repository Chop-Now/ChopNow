import React from 'react';
import { Leaf, QrCode, Search, Store, Tag, Truck, Wallet } from 'lucide-react';
import { Reveal, RevealGroup, revealIndex } from '../motion';
import {
  Card,
  CheckList,
  Container,
  Display,
  Eyebrow,
  IconTile,
  Lead,
  Section,
  SectionHead,
  SoonTag,
} from '../ui';

const STEPS = [
  {
    n: '01',
    icon: Search,
    title: 'Find surplus food',
    text: 'Open the marketplace and browse deals from bakeries, restaurants and grocers near you. Filter by category, distance and price.',
  },
  {
    n: '02',
    icon: Tag,
    title: 'Reserve your bag',
    text: 'Pick a deal and choose how many. Each listing shows what is inside and the pickup window.',
  },
  {
    n: '03',
    icon: Wallet,
    title: 'Pay your way',
    text: 'Pay with MTN Mobile Money (078, 079) or Airtel Money (072, 073). You approve the prompt on your own phone.',
  },
  {
    n: '04',
    icon: QrCode,
    title: 'Collect with your code',
    text: 'At the shop, show your 6-character pickup code or QR. The shop scans it and hands over your food.',
  },
  {
    n: '05',
    icon: Leaf,
    title: 'See your impact',
    text: 'Every collected order adds to your meals rescued, food saved and CO2e avoided.',
  },
];

const HowItWorksSection = () => (
  <>
    <Section id="how-it-works" tone="white">
      <Container>
        <SectionHead
          eyebrow="How it works"
          title="From their shelf to your table."
          intro="Rescuing food with ChopNow takes a few taps, from finding a deal to picking it up."
        />
        <ol className="mt-10 border-t border-fufu-border lg:mt-14">
          {STEPS.map((s) => (
            <Reveal
              as="li"
              key={s.n}
              className="group/step grid grid-cols-[auto_1fr] items-start gap-x-5 gap-y-3 border-b border-fufu-border py-7 sm:grid-cols-[6rem_auto_1fr] sm:items-center sm:gap-x-8 sm:py-8"
            >
              <span
                aria-hidden="true"
                className="font-display text-[2.75rem] leading-none text-transparent transition-colors duration-700 delay-300 [-webkit-text-stroke:1.5px_var(--color-moringa)] group-data-[in]/step:text-yellow sm:text-[3.5rem]"
              >
                {s.n}
              </span>
              <IconTile
                icon={s.icon}
                tone="moringa"
                className="max-sm:hidden scale-50 transition-[scale] duration-700 delay-200 ease-[cubic-bezier(0.34,1.56,0.64,1)] group-data-[in]/step:scale-100"
              />
              <div>
                <h3 className="font-display text-[1.5rem] uppercase leading-none text-moringa sm:text-[1.875rem]">
                  {s.title}
                </h3>
                <p className="mt-2 max-w-3xl text-base leading-relaxed text-moringa-muted">
                  {s.text}
                </p>
              </div>
            </Reveal>
          ))}
        </ol>
        <p className="mt-6 max-w-2xl text-[15px] text-moringa-muted">
          You never type a PIN into ChopNow. Your Mobile Money provider asks for it on your phone.
        </p>
      </Container>
    </Section>

    <Section tone="fufu">
      <Container>
        <div className="grid gap-5 md:grid-cols-2 lg:gap-6">
          <Reveal as="article" className="rounded-[2rem] bg-moringa p-7 text-fufu sm:p-9">
            <IconTile icon={Store} />
            <h3 className="mt-6 font-display text-[2rem] uppercase leading-none text-fufu">
              Pickup today
            </h3>
            <CheckList
              className="mt-6"
              tone="dark"
              items={[
                'Free, no extra fee',
                'Collect in the pickup window shown on the deal',
                'Show your code at the counter',
              ]}
            />
          </Reveal>
          <Reveal
            as="article"
            delay={120}
            className="rounded-[2rem] bg-yellow p-7 text-moringa sm:p-9"
          >
            <div className="flex items-start justify-between gap-4">
              <IconTile icon={Truck} tone="moringa" />
              <SoonTag />
            </div>
            <h3 className="mt-6 font-display text-[2rem] uppercase leading-none text-moringa">
              Delivery soon
            </h3>
            <CheckList
              className="mt-6"
              tone="light"
              items={[
                'A courier will bring your order to your door',
                'The delivery price will be confirmed at checkout',
                'We will announce it here when it opens',
              ]}
            />
          </Reveal>
        </div>

        <Card className="mt-5 grid grid-cols-1 items-center gap-8 p-7 sm:p-10 lg:mt-6 lg:grid-cols-[1.4fr_1fr]">
          <div className="min-w-0">
            <Eyebrow>Your pickup code</Eyebrow>
            <Display as="h3" size="h2" className="mt-4">
              One code, no paper.
            </Display>
            <Lead className="mt-4 max-w-xl">
              After you pay, your order gets a 6-character code and a QR. Show either at the shop.
              The shop confirms the handover in their app and your impact updates.
            </Lead>
          </div>
          <div
            className="min-w-0 rounded-3xl bg-fufu-dim p-4 text-center sm:p-8"
            aria-label="Example pickup code 7B3E9A"
          >
            <RevealGroup className="flex justify-center gap-1.5 sm:gap-2" aria-hidden="true">
              {'7B3E9A'.split('').map((c, i) => (
                <span
                  key={i}
                  style={revealIndex(i)}
                  className="reveal-child flex h-14 min-w-0 max-w-11 flex-1 items-center justify-center rounded-xl border-[1.5px] border-moringa bg-surface font-display text-[1.875rem] leading-none text-moringa sm:h-16 sm:max-w-12"
                >
                  {c}
                </span>
              ))}
            </RevealGroup>
            <p className="mt-4 text-sm text-moringa-muted">Example code</p>
          </div>
        </Card>
      </Container>
    </Section>
  </>
);

export default HowItWorksSection;
