import React, { useMemo, useState } from 'react';
import { Link } from 'react-router-dom';
import { Search } from 'lucide-react';
import { Reveal } from '../site/motion';
import { Btn, AccordionItem, Container, Display, Eyebrow, Pill, Section, cx } from '../site/ui';

// The buyer questions below are also shown in the mobile app: tool/gen_legal_content.py reads this array
// (Mobile/test/legal_content_test.dart fails if the two drift apart). Keep the shape: { question, answer }.
const buyerFAQs = [
  {
    question: 'How does ChopNow help me save money on food?',
    answer:
      'ChopNow connects you with restaurants, bakeries, and shops selling surplus food at discounted prices—often up to 50-70% off. You get quality meals while helping reduce food waste.',
  },
  {
    question: 'Is the food on ChopNow safe to eat?',
    answer:
      'Yes! All food items meet safety standards and are from verified businesses. Items are perfectly good to eat but may be nearing their "best before" date or are end-of-day surplus.',
  },
  {
    question: 'How do I pick up my order?',
    answer:
      "After you pay, your order shows a pickup code and QR code in My Orders, with the business's address. Head there during the pickup window, show the code to the vendor, and collect your food. You can also choose delivery where a vendor offers it.",
  },
  {
    question: "Can I choose what's in my order?",
    answer:
      'Most orders are "surprise bags" where businesses pack a variety of items. This helps them manage surplus efficiently. However, some vendors list specific items you can select.',
  },
  {
    question: "What if I can't make it to pick up my order?",
    answer:
      'You can cancel an order yourself from My Orders until the vendor starts preparing it, and anything you already paid is refunded. If a vendor cannot fulfil your order they can cancel it and you are refunded in full. If something is wrong with an order you collected, use "Report a problem" on the order and our team will look into it.',
  },
  {
    question: 'How does ChopNow contribute to reducing food waste?',
    answer:
      "Every order you place rescues food from going to waste. You're directly helping reduce environmental impact while supporting local businesses and making nutritious food more accessible.",
  },
];

// Which group each buyer question sits under. Anything not listed is an "Orders" question.
const BUYER_GROUP = {
  'How do I pick up my order?': 'Pickup',
  "What if I can't make it to pick up my order?": 'Pickup',
};

// Website-only questions, written for how ChopNow works today.
const MORE_FAQS = [
  {
    group: 'Payments',
    question: 'Can I pay with MTN Mobile Money or Airtel Money?',
    answer:
      'Yes. Enter your MTN or Airtel Money number at checkout and approve the payment prompt on your phone. MTN numbers start with 078 or 079, and Airtel numbers with 072 or 073. You never type your PIN into ChopNow.',
  },
  {
    group: 'Payments',
    question: 'What if my payment fails?',
    answer:
      'If you decline the prompt or it times out, no money is taken and you can try again from your order. If you approved the payment but the order has not updated, give it a few minutes: it updates on its own. If it still has not, contact us with your order number.',
  },
  {
    group: 'Payments',
    question: 'How do refunds work?',
    answer:
      'If an order is cancelled, or a problem you report is upheld, the money you paid is returned to your Mobile Money account as your payment provider allows. Your order page shows the status.',
  },
  {
    group: 'Pickup',
    question: 'What if I miss my pickup window?',
    answer:
      'Each shop sets its own pickup window, shown on the deal. Contact the shop from your order page as soon as you can; whether your food can be held is up to the shop.',
  },
  {
    group: 'Delivery',
    question: 'Is delivery available?',
    answer:
      'Not yet. Delivery by a courier is coming soon, and we will announce it on the website and in the app. For now you reserve online and collect from the shop.',
  },
  {
    group: 'Vendors',
    question: 'How do I sell surplus food on ChopNow?',
    answer:
      'Register your business on the For businesses page, send one business document and your shop location, and we will review it. Once approved you can list your surplus with a photo, a price, a quantity and a pickup window.',
  },
  {
    group: 'Vendors',
    question: 'What does it cost to sell?',
    answer:
      'It is free to join and list. ChopNow keeps a percentage of the food price on each completed order, which is shown on the For businesses page. You set your own prices.',
  },
  {
    group: 'Vendors',
    question: 'How do I get paid?',
    answer:
      'Your earnings build up in your ChopNow balance as orders are completed. You request a payout to your MTN Mobile Money or Airtel Money number, or to a bank account, from your dashboard.',
  },
  {
    group: 'Riders',
    question: 'How do I become a rider?',
    answer:
      'Rider deliveries are coming soon. Subscribe to the newsletter on the Riders page and we will tell you the day riders can apply.',
  },
];

const GROUPS = ['All', 'Orders', 'Payments', 'Pickup', 'Delivery', 'Vendors', 'Riders'];

export const ALL_FAQS = [
  ...buyerFAQs.map((f) => ({ ...f, group: BUYER_GROUP[f.question] || 'Orders' })),
  ...MORE_FAQS,
];

const FaqSection = () => {
  const [group, setGroup] = useState('All');
  const [query, setQuery] = useState('');

  const visible = useMemo(() => {
    const q = query.trim().toLowerCase();
    return ALL_FAQS.filter(
      (f) =>
        (group === 'All' || f.group === group) &&
        (!q || f.question.toLowerCase().includes(q) || f.answer.toLowerCase().includes(q))
    );
  }, [group, query]);

  // Shown in two groups of columns, by topic, when nothing is being searched.
  const grouped = GROUPS.slice(1)
    .map((g) => [g, visible.filter((f) => f.group === g)])
    .filter(([, items]) => items.length);

  return (
    <Section id="faq" tone="scaffold">
      <Container>
        <Reveal className="flex flex-col gap-8 lg:flex-row lg:items-end lg:justify-between">
          <div>
            <Eyebrow>Help centre</Eyebrow>
            <Display as="h2" size="h2" className="mt-4">
              Frequently asked questions.
            </Display>
            <p className="mt-4 max-w-xl text-lg text-moringa-muted">
              Answers about orders, payments, pickup, selling and more.
            </p>
          </div>
          <form role="search" onSubmit={(e) => e.preventDefault()} className="w-full max-w-md">
            <label htmlFor="faq-search" className="sr-only">
              Search questions
            </label>
            <div className="flex h-14 items-center gap-3 rounded-xl border border-surface-border bg-surface px-5 focus-within:border-moringa">
              <Search className="h-5 w-5 shrink-0 text-moringa" aria-hidden="true" />
              <input
                id="faq-search"
                type="search"
                value={query}
                onChange={(e) => setQuery(e.target.value)}
                placeholder="Search questions"
                autoComplete="off"
                className="h-full min-w-0 flex-1 bg-transparent text-base text-moringa outline-none placeholder:text-moringa-muted"
              />
            </div>
          </form>
        </Reveal>

        <Reveal
          delay={100}
          role="group"
          aria-label="Question topics"
          className="-mx-5 mt-8 flex gap-2 overflow-x-auto px-5 pb-1 sm:mx-0 sm:flex-wrap sm:overflow-visible sm:px-0"
        >
          {GROUPS.map((g) => (
            <Pill
              key={g}
              as="button"
              type="button"
              active={group === g}
              aria-pressed={group === g}
              onClick={() => setGroup(g)}
              className="shrink-0 font-semibold"
            >
              {g}
            </Pill>
          ))}
        </Reveal>

        {visible.length === 0 ? (
          <p className="mt-10 text-lg text-moringa-muted" role="status">
            No questions match that search. Try another word, or{' '}
            <Link
              to="/contact-us"
              className="font-semibold text-moringa underline underline-offset-2"
            >
              ask us directly
            </Link>
            .
          </p>
        ) : (
          <div className={cx('mt-10 grid gap-x-8 gap-y-12 lg:grid-cols-2')}>
            {grouped.map(([g, items], i) => (
              <Reveal key={g} delay={(i % 2) * 120}>
                <Display as="h3" size="h3">
                  {g}
                </Display>
                <div className="mt-5 space-y-3">
                  {items.map((f) => (
                    <AccordionItem key={f.question} question={f.question}>
                      {f.answer}
                    </AccordionItem>
                  ))}
                </div>
              </Reveal>
            ))}
          </div>
        )}

        <Reveal className="mt-14 flex flex-col items-start justify-between gap-6 rounded-[2rem] bg-moringa p-7 sm:flex-row sm:items-center sm:p-10">
          <div>
            <Display as="h3" size="h2" tone="dark">
              Still need help?
            </Display>
            <p className="mt-3 text-base text-fufu/85">Write to us and we will reply by email.</p>
          </div>
          <Btn to="/contact-us" variant="yellow" size="lg" arrow>
            Contact us
          </Btn>
        </Reveal>
      </Container>
    </Section>
  );
};

export default FaqSection;
