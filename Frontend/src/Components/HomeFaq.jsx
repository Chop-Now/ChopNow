import React, { useState } from 'react';
import { Link } from 'react-router-dom';
import { motion } from 'motion/react';
import { ChevronDown } from 'lucide-react';

// Answers describe how ChopNow works today. Payout minimum, hold and
// frequency, and the platform fee, are admin settings (PlatformSettings), so
// no figures here: they would go stale the moment an admin changes them.
const groups = [
  {
    title: 'Orders',
    items: [
      {
        q: 'What is in a surplus bag?',
        a: 'Good food a shop could not sell today. Each listing says what is inside, the price and when to collect it.',
      },
      {
        q: 'Can I cancel an order?',
        a: 'Yes, from My Orders, until the shop starts preparing it. Anything you already paid is refunded.',
      },
      {
        q: 'What if my food is not as described?',
        a: 'Open the order in My Orders and use "Report a problem". Our team looks into it and refunds you if the problem is upheld.',
      },
    ],
  },
  {
    title: 'Payments',
    items: [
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
  },
  {
    title: 'Pickup and delivery',
    items: [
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
  },
  {
    title: 'Businesses and riders',
    items: [
      {
        q: 'How do I sell surplus food?',
        a: 'Sign up as a business and submit your business details for verification. Our team reviews them, and once you are approved you can start listing.',
      },
      {
        q: 'What can I list?',
        a: 'Good food you could not sell: meals, bakery items, fruit and vegetables, dairy, drinks and groceries. It must be safe to eat when the customer collects it.',
      },
      {
        q: 'How do pickups work at my shop?',
        a: 'The customer shows a QR code or pickup code. Scan it or enter the code to confirm the pickup, or send the order out with a courier if it is a delivery.',
      },
      {
        q: 'When do I get paid?',
        a: 'Your earnings build up in your ChopNow balance as orders are completed. After a short hold, you can request a payout to your mobile money number. Your payout page shows the current minimum and when you can next request one.',
      },
      {
        q: 'How do I become a rider?',
        a: 'Create an account, then choose "Become a rider" in your profile and submit your details. Once you are approved, you can start taking deliveries.',
      },
    ],
  },
];

const FaqItem = ({ id, q, a, open, onToggle }) => (
  <li className="rounded-xl border border-moringa/15 bg-surface">
    <h4>
      <button
        type="button"
        id={`${id}-q`}
        aria-expanded={open}
        aria-controls={`${id}-a`}
        onClick={onToggle}
        className="flex w-full cursor-pointer items-center justify-between gap-4 px-5 py-4 text-left text-sm text-char md:text-base"
      >
        {q}
        <ChevronDown
          size={20}
          aria-hidden="true"
          className={`shrink-0 text-char transition-transform duration-300 ${open ? 'rotate-180' : ''}`}
        />
      </button>
    </h4>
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
        <p className="px-5 pb-4 text-sm leading-relaxed text-moringa-muted">{a}</p>
      </div>
    </div>
  </li>
);

const HomeFaq = () => {
  const [openId, setOpenId] = useState(null);

  return (
    <section id="faqs" className="bg-surface px-5 py-16 md:py-20" aria-labelledby="faqs-title">
      <div className="mx-auto max-w-4xl">
        <motion.h2
          id="faqs-title"
          className="text-center text-3xl font-bold text-moringa md:text-5xl"
          initial={{ y: -20, opacity: 0 }}
          whileInView={{ y: 0, opacity: 1 }}
          viewport={{ once: true }}
          transition={{ duration: 0.6, ease: 'easeOut' }}
        >
          FAQs
        </motion.h2>

        <div className="mt-10 space-y-8">
          {groups.map((group, gi) => (
            <div key={group.title}>
              <h3 className="mb-3 font-display text-xl uppercase text-moringa">{group.title}</h3>
              <ul className="space-y-3">
                {group.items.map((item, ii) => {
                  const id = `faq-${gi}-${ii}`;
                  return (
                    <FaqItem
                      key={id}
                      id={id}
                      q={item.q}
                      a={item.a}
                      open={openId === id}
                      onToggle={() => setOpenId(openId === id ? null : id)}
                    />
                  );
                })}
              </ul>
            </div>
          ))}
        </div>

        <div className="mt-10 flex flex-col items-center gap-3">
          <Link
            to="/login"
            className="inline-flex h-12 items-center justify-center rounded-lg bg-moringa px-8 text-base font-semibold text-fufu transition hover:bg-moringa-dark active:scale-95"
          >
            Get started
          </Link>
          <Link to="/faq" className="text-sm font-semibold text-moringa underline">
            See all FAQs
          </Link>
        </div>
      </div>
    </section>
  );
};

export default HomeFaq;
