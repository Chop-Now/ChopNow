import React from 'react';
import { Camera, Leaf, MapPin, QrCode, ReceiptText, Wallet } from 'lucide-react';
import spreadPhoto from '../assets/site/african-spread.jpg';
import SiteLayout from '../site/SiteLayout';
import Seo from '../site/Seo';
import { PageHero } from '../site/sections';
import { usePlatformSettings } from '../context/PlatformSettingsContext';
import { BUSINESS_SIGNUP_PATH, CONTACT_EMAIL } from '../site/config';
import {
  AccordionItem,
  Btn,
  Card,
  CheckList,
  Container,
  Display,
  Eyebrow,
  IconTile,
  Lead,
  Pill,
  Section,
  SectionHead,
  cx,
} from '../site/ui';

const BENEFITS = [
  {
    icon: MapPin,
    title: 'Reach nearby customers',
    text: 'People close to your shop see your deals the moment you post them.',
  },
  {
    icon: Wallet,
    title: 'Get paid by Mobile Money',
    text: 'Request payouts to MTN MoMo or Airtel Money, or to a bank account.',
  },
  {
    icon: Leaf,
    title: 'Track your impact',
    text: 'See the meals and kilograms rescued from your shop every month.',
  },
];

const HOW = [
  {
    n: '01',
    icon: Camera,
    title: 'List your surplus',
    text: 'Snap a photo, set a rescue price, the quantity and the pickup window. It takes about a minute.',
  },
  {
    n: '02',
    icon: ReceiptText,
    title: 'Customers order and pay',
    text: 'They pay online with MTN MoMo or Airtel Money. You are told about every order.',
  },
  {
    n: '03',
    icon: QrCode,
    title: 'Hand over and get paid',
    text: "Scan the customer's code to confirm pickup. Your earnings are added to your balance.",
  },
];

const WHO = [
  'Bakeries',
  'Restaurants',
  'Supermarkets',
  'Local farmers',
  'Cafes and juice bars',
  'Hotels',
];

const ForBusinesses = () => {
  const { settings } = usePlatformSettings();
  const fee = Number(settings.platformFeePercent ?? 10);
  const keep = Math.round((100 - fee) * 100) / 100;

  const faqs = [
    {
      q: 'How much does it cost to sell on ChopNow?',
      a: `It is free to join and list. ChopNow keeps ${fee}% of the food price on each completed order and you keep the other ${keep}%. You set your own prices.`,
    },
    {
      q: 'What can I list?',
      a: 'Good food you could not sell today: bread and pastries, cooked meals, fruit and vegetables, dairy, drinks and pantry items. Each listing has a photo, a price, a quantity and a pickup window.',
    },
    {
      q: 'How do pickups work at my shop?',
      a: 'The customer shows a 6-character pickup code or QR at your shop. You scan or enter it to confirm, hand over the food, and your earnings are added to your balance.',
    },
    {
      q: 'When do I get paid?',
      a: 'Earnings from a completed order are held for a short period, in case a refund is needed, and then become available. You request a payout to your MTN MoMo or Airtel Money number or to a bank account from your dashboard. The minimum and the hold period are shown there.',
    },
  ];

  return (
    <SiteLayout>
      <Seo path="/for-businesses" crumb="For businesses" />
      <PageHero
        eyebrow="For businesses"
        title="Sell your surplus food."
        intro="Turn what did not sell today into sales tonight. Reach nearby customers, cut waste and get paid by Mobile Money."
        actions={
          <>
            <Btn to={BUSINESS_SIGNUP_PATH} variant="yellow" size="lg" arrow>
              Register your business
            </Btn>
            <Btn to="/contact-us" variant="outline-light" size="lg">
              Talk to our team
            </Btn>
          </>
        }
        aside={
          <div className="relative mx-auto w-full max-w-[560px] lg:ml-auto">
            <img
              src={spreadPhoto}
              alt="A spread of African dishes, the kind of surplus food a restaurant can list on ChopNow"
              width="1000"
              height="720"
              fetchPriority="high"
              className="aspect-[7/5] w-full rounded-[1.75rem] object-cover"
            />
            <div className="absolute -bottom-5 left-3 flex items-center gap-3 rounded-2xl bg-surface px-4 py-3 shadow-xl sm:-left-6">
              <IconTile icon={Wallet} size="sm" />
              <div>
                <p className="text-[15px] font-bold leading-tight text-moringa">Payout sent</p>
                <p className="text-sm text-moringa-muted">To your MoMo number</p>
              </div>
            </div>
          </div>
        }
      />

      <Section tone="white">
        <Container>
          <SectionHead eyebrow="Why ChopNow" title="Less waste, more sales." />
          <ul className="mt-10 grid gap-5 md:grid-cols-3 lg:mt-14 lg:gap-6">
            {BENEFITS.map((b) => (
              <li key={b.title}>
                <Card className="h-full">
                  <IconTile icon={b.icon} />
                  <h3 className="mt-5 font-display text-[1.5rem] uppercase leading-none text-moringa">
                    {b.title}
                  </h3>
                  <p className="mt-3 text-base leading-relaxed text-moringa-muted">{b.text}</p>
                </Card>
              </li>
            ))}
          </ul>
        </Container>
      </Section>

      <Section tone="scaffold">
        <Container>
          <SectionHead eyebrow="How it works" title="List, sell, hand over." />
          <ol className="mt-10 grid gap-5 md:grid-cols-3 lg:mt-14 lg:gap-6">
            {HOW.map((s) => (
              <li key={s.n}>
                <Card className="relative h-full bg-fufu">
                  <span
                    aria-hidden="true"
                    className="absolute right-6 top-5 font-display text-[3rem] leading-none text-fufu-border"
                  >
                    {s.n}
                  </span>
                  <IconTile icon={s.icon} />
                  <h3 className="mt-5 font-display text-[1.5rem] uppercase leading-none text-moringa">
                    {s.title}
                  </h3>
                  <p className="mt-3 text-base leading-relaxed text-moringa-muted">{s.text}</p>
                </Card>
              </li>
            ))}
          </ol>
        </Container>
      </Section>

      <Section tone="fufu">
        <Container>
          <SectionHead eyebrow="Who can sell" title="Made for Kigali food businesses." />
          <div className="mt-8 flex flex-wrap gap-3">
            {WHO.map((w) => (
              <Pill key={w} className="min-h-11 font-semibold">
                {w}
              </Pill>
            ))}
          </div>
        </Container>
      </Section>

      <Section tone="white">
        <Container>
          <SectionHead eyebrow="Pricing" title="Clear rules, no surprises." />
          <div className="mt-10 grid gap-5 md:grid-cols-3 lg:gap-6">
            {[
              ['Free', 'To join and to list. You pay nothing until you make a sale.'],
              [`${fee}%`, `Is ChopNow's share of the food price. You keep the other ${keep}%.`],
              [
                'Your price',
                'You choose what to charge. Delivery fees never come out of your earnings.',
              ],
            ].map(([big, label]) => (
              <Card key={big} className="bg-fufu">
                <p className="font-display text-[2.25rem] uppercase leading-none text-moringa">
                  {big}
                </p>
                <p className="mt-3 text-base leading-snug text-moringa-muted">{label}</p>
              </Card>
            ))}
          </div>
        </Container>
      </Section>

      <Section tone="fufu">
        <Container>
          <div className="grid items-center gap-10 rounded-[2rem] bg-moringa p-7 sm:p-10 lg:grid-cols-[1.1fr_0.9fr] lg:gap-14 lg:p-14">
            <div>
              <Eyebrow tone="dark">Get started</Eyebrow>
              <Display as="h2" size="h2" tone="dark" className="mt-4">
                Register your business.
              </Display>
              <Lead tone="dark" className="mt-5">
                Create your business account in a few minutes. We check every shop before its
                listings go live, so customers can trust the food they buy.
              </Lead>
              <div className="mt-8 flex flex-col gap-3 sm:flex-row">
                <Btn to={BUSINESS_SIGNUP_PATH} variant="yellow" size="lg" arrow>
                  Register your business
                </Btn>
                <Btn to="/login" variant="outline-light" size="lg">
                  I already have an account
                </Btn>
              </div>
              <p className="mt-6 text-[15px] text-fufu/75">
                Questions? Email{' '}
                <a
                  href={`mailto:${CONTACT_EMAIL}`}
                  className="font-semibold text-yellow underline underline-offset-2"
                >
                  {CONTACT_EMAIL}
                </a>
                .
              </p>
            </div>
            <div className="rounded-3xl bg-moringa-soft p-6 sm:p-8">
              <p className="font-mono text-[12px] uppercase tracking-[0.18em] text-yellow">
                You will need
              </p>
              <CheckList
                className="mt-5 text-fufu"
                tone="dark"
                items={[
                  'One business document, such as a licence or registration',
                  'Your shop location in Rwanda',
                  'A Rwandan mobile number',
                  'A Mobile Money or bank account for payouts',
                ]}
              />
            </div>
          </div>
        </Container>
      </Section>

      <Section tone="white">
        <Container className="grid gap-10 lg:grid-cols-[0.8fr_1.2fr] lg:gap-16">
          <div>
            <Eyebrow>Vendor questions</Eyebrow>
            <Display as="h2" size="h2" className="mt-4">
              Before you sign up.
            </Display>
          </div>
          <div className={cx('space-y-3')}>
            {faqs.map((f, i) => (
              <AccordionItem key={f.q} question={f.q} defaultOpen={i === 0}>
                {f.a}
              </AccordionItem>
            ))}
          </div>
        </Container>
      </Section>
    </SiteLayout>
  );
};

export default ForBusinesses;
