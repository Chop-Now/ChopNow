import React, { useState } from 'react';
import { Link } from 'react-router-dom';
import { motion } from 'motion/react';
import { ChevronDown } from 'lucide-react';
import SegmentedToggle from './ui/SegmentedToggle';

// The site's only FAQ (the old /faq page redirects here). Answers describe how
// ChopNow works today. Payout minimum, hold and frequency, and the platform
// fee, are admin settings (PlatformSettings), so no figures for them here:
// they would go stale the moment an admin changes them.
const faqs = {
  orders: [
    {
      q: 'What is in a surplus bag?',
      a: 'Good food a shop could not sell today. Each listing says what is inside, the price and when to collect it. Some shops pack a mix of items, others list specific items you can choose.',
    },
    {
      q: 'How much can I save?',
      a: 'Shops sell their surplus at a discount, often 50 to 70% off the usual price. Every listing shows the original price next to yours.',
    },
    {
      q: 'Is the food safe to eat?',
      a: 'Yes. It comes from businesses our team has verified, and it is good food that is near its best-before date or left over at the end of the day.',
    },
    {
      q: 'Can I cancel an order?',
      a: 'Yes, from My Orders, until the shop starts preparing it. Anything you already paid is refunded.',
    },
    {
      q: 'What if my food is not as described?',
      a: 'Open the order in My Orders and use "Report a problem". Our team looks into it and refunds you if the problem is upheld.',
    },
    {
      q: 'How does ChopNow reduce food waste?',
      a: 'Every order is food a shop would otherwise have thrown away. My Impact shows how much food and CO2e your orders have saved.',
    },
  ],
  payments: [
    {
      q: 'Can I pay with MTN Mobile Money?',
      a: 'Yes. Enter your MTN number at checkout and approve the prompt on your phone. Airtel Money works the same way.',
    },
    {
      q: 'What if my payment fails?',
      a: 'If the payment does not go through, the order is not placed and nothing is taken from your account. You can try again from checkout.',
    },
    {
      q: 'How do refunds work?',
      a: 'Refunds go back to the mobile money number you paid with. You get a notice in the app and by email when your refund has been sent.',
    },
  ],
  pickup: [
    {
      q: 'How does pickup work?',
      a: "After you pay, your order shows a pickup code and QR code in My Orders, with the shop's address. Go there during the pickup window and show the code.",
    },
    {
      q: 'Is delivery available everywhere in Kigali?',
      a: 'Delivery depends on the shop. If a shop offers it, you can choose delivery at checkout and see the fee before you pay. Otherwise you collect from the shop.',
    },
    {
      q: 'What if I miss my pickup window?',
      a: 'If you know you cannot make it, cancel from My Orders before the shop starts preparing your food and you are refunded. If something else went wrong, use "Report a problem" on the order.',
    },
  ],
  vendorsRiders: [
    {
      q: 'How do I sell surplus food?',
      a: 'Sign up as a business and submit your business details for verification. Our team reviews them, usually within 48 to 72 hours, and once you are approved you can start listing.',
    },
    {
      q: 'What types of businesses can join?',
      a: 'Restaurants, cafes, bakeries, grocery shops, caterers and any other food business with good food left over.',
    },
    {
      q: 'What can I list?',
      a: 'Good food you could not sell: meals, bakery items, fruit and vegetables, dairy, drinks and groceries. It must be safe to eat when the customer collects it.',
    },
    {
      q: 'How do I set my prices?',
      a: 'You set your own prices. Most shops price surplus at 50 to 70% off the usual price, which is enough to sell it quickly.',
    },
    {
      q: 'How do pickups work at my shop?',
      a: 'The customer shows a QR code or pickup code. Scan it or enter the code to confirm the pickup, or send the order out with a courier if it is a delivery.',
    },
    {
      q: 'How do customers pay?',
      a: 'With MTN Mobile Money or Airtel Money in the app, or in person when they collect. There is no card payment.',
    },
    {
      q: 'When do I get paid?',
      a: 'Your earnings build up in your ChopNow balance as orders are completed. After a short hold, you can request a payout to your mobile money number. Your payout page shows the current minimum and when you can next request one.',
    },
    {
      q: 'Do I need special equipment?',
      a: 'No. You run everything from the ChopNow app on your phone or computer: listings, orders, pickups and payouts.',
    },
    {
      q: 'How do I become a rider?',
      a: 'Create an account, then choose "Become a rider" in your profile and submit your details. Once you are approved, you can start taking deliveries.',
    },
    {
      q: 'What vehicle do I need?',
      a: 'A bicycle, motorcycle or car. Motorcycles and cars need a licence plate; bicycles do not.',
    },
    {
      q: 'When can I work?',
      a: 'Whenever it suits you. Go online in the app when you are ready for deliveries and offline when you are done. There are no fixed shifts.',
    },
    {
      q: 'How do I get paid?',
      a: 'What you earn from deliveries goes into your ChopNow balance, and you request payouts to your MoMo number.',
    },
    {
      q: 'Where will I deliver?',
      a: 'Short trips between local shops and customers across Kigali neighbourhoods.',
    },
  ],
};

const categories = [
  { key: 'orders', label: 'Orders' },
  { key: 'payments', label: 'Payments' },
  { key: 'pickup', label: 'Pickup and delivery' },
  { key: 'vendorsRiders', label: 'Vendors and riders' },
];

const FaqItem = ({ id, index, q, a, open, onToggle }) => (
  <motion.li
    className="rounded-xl border border-moringa/15 bg-surface"
    initial={{ y: 12, opacity: 0 }}
    animate={{ y: 0, opacity: 1 }}
    transition={{ duration: 0.3, delay: Math.min(index, 6) * 0.03 }}
  >
    <h3>
      <button
        type="button"
        id={`${id}-q`}
        aria-expanded={open}
        aria-controls={`${id}-a`}
        onClick={onToggle}
        className="flex w-full cursor-pointer items-center justify-between gap-4 px-5 py-3.5 text-left text-sm text-char"
      >
        {q}
        <ChevronDown
          size={18}
          aria-hidden="true"
          className={`shrink-0 text-char transition-transform duration-300 ${open ? 'rotate-180' : ''}`}
        />
      </button>
    </h3>
    {/* grid-rows 0fr -> 1fr animates the answer open to its natural height */}
    <div
      id={`${id}-a`}
      role="region"
      aria-labelledby={`${id}-q`}
      className={`grid transition-[grid-template-rows] duration-300 ease-out ${
        open ? 'grid-rows-[1fr]' : 'grid-rows-[0fr]'
      }`}
    >
      <div className="overflow-hidden" inert={!open}>
        <p className="px-5 pb-4 text-[13px] leading-relaxed text-moringa-muted">{a}</p>
      </div>
    </div>
  </motion.li>
);

const HomeFaq = () => {
  const [category, setCategory] = useState('orders');
  const [openId, setOpenId] = useState(null);

  const choose = (key) => {
    setCategory(key);
    setOpenId(null);
  };

  return (
    <section id="faqs" className="bg-surface px-5 py-16 md:py-20" aria-labelledby="faqs-title">
      <div className="mx-auto max-w-3xl">
        <motion.h2
          id="faqs-title"
          className="text-center text-3xl font-bold text-moringa md:text-4xl"
          initial={{ y: -20, opacity: 0 }}
          whileInView={{ y: 0, opacity: 1 }}
          viewport={{ once: true }}
          transition={{ duration: 0.6, ease: 'easeOut' }}
        >
          FAQs
        </motion.h2>

        <div className="mt-6 flex justify-center">
          <SegmentedToggle
            size="sm"
            options={categories}
            value={category}
            onChange={choose}
            layoutId="faqAudiencePill"
            label="Question topics"
          />
        </div>

        <ul key={category} className="mt-8 space-y-3">
          {faqs[category].map((item, i) => {
            const id = `faq-${category}-${i}`;
            return (
              <FaqItem
                key={id}
                id={id}
                index={i}
                q={item.q}
                a={item.a}
                open={openId === id}
                onToggle={() => setOpenId(openId === id ? null : id)}
              />
            );
          })}
        </ul>

        <div className="mt-10 flex justify-center">
          <Link
            to="/login"
            className="inline-flex h-14 items-center justify-center rounded-xl bg-moringa px-10 text-lg font-semibold text-fufu transition hover:bg-moringa-dark active:scale-95"
          >
            Get started
          </Link>
        </div>
      </div>
    </section>
  );
};

export default HomeFaq;
