import React from 'react';
import { Link } from 'react-router-dom';
import { assets } from '../assets/assets';
import { Instagram, Linkedin, Twitter } from 'lucide-react';
import { useIsAppMode } from '../utils/appMode';
import { useAppContext } from '../context/AppContext';
import { company } from '../config/company';
// eslint-disable-next-line no-unused-vars
import { motion } from 'motion/react';

const socialLinks = [
  {
    label: 'Instagram',
    href: 'https://www.instagram.com/chopnowapp',
    Icon: Instagram,
  },
  { label: 'X', href: 'https://x.com/chopnowapp', Icon: Twitter },
  {
    label: 'LinkedIn',
    href: 'https://www.linkedin.com/company/chop-now/',
    Icon: Linkedin,
  },
];

const Footer = () => {
  // Signed-in users are in the app: no marketing footer. Admins are the
  // exception: they browse the public site as visitors see it (see HomeRoute).
  const isApp = useIsAppMode();
  const { activeRole, user } = useAppContext();
  const isAdmin = (activeRole || user?.activeRole || user?.role) === 'admin';
  const linkSections = [
    {
      title: 'Quick Links',
      links: ['For Vendors', 'Contact Us', 'FAQs', 'Privacy Policy'],
    },
    {
      // 'Delivery Information' and 'Return & Refund Policy' used to be listed
      // here too, but neither has a real page - no route, no content, ever -
      // so they rendered as dead `href="#"` links that looked clickable and
      // did nothing. Removed rather than inventing policy content on the
      // business's behalf; add them back once those pages actually exist.
      title: 'Need Help?',
      links: ['How we calculate impact', 'Terms & Conditions'],
    },
  ];
  if (isApp && !isAdmin) return null;

  return (
    <div className="px-6 md:px-16 lg:px-24 xl:px-32">
      <div className="flex flex-col md:flex-row items-start justify-between gap-10 py-10 text-moringa-muted">
        <motion.div
          initial={{ x: -50, opacity: 0 }}
          whileInView={{ x: 0, opacity: 1 }}
          viewport={{ once: true }}
          transition={{ duration: 0.6, ease: 'easeOut' }}
        >
          <img className="h-9 md:h-10" src={assets.wordmarklogo} alt="ChopNow" />
          <p className="max-w-[410px] mt-6">
            Fueling Africa's food security by rescuing meals, fighting waste, and empowering
            communities.
          </p>
        </motion.div>
        <div className="flex flex-wrap justify-between w-full md:w-[60%] gap-8">
          {linkSections.map((section, index) => (
            <motion.div
              key={index}
              initial={{ y: 30, opacity: 0 }}
              whileInView={{ y: 0, opacity: 1 }}
              viewport={{ once: true }}
              transition={{ duration: 0.5, delay: 0.2 + index * 0.1 }}
            >
              <h2 className="font-semibold text-base text-moringa md:mb-5 mb-2">{section.title}</h2>
              <ul className="text-sm space-y-1">
                {section.links.map((link, i) => (
                  <li key={i}>
                    {link === 'For Vendors' ? (
                      <Link
                        to="/vendors"
                        className="inline-flex min-h-11 items-center hover:underline transition"
                      >
                        {link}
                      </Link>
                    ) : link === 'FAQs' ? (
                      <Link
                        to="/faq"
                        className="inline-flex min-h-11 items-center hover:underline transition"
                      >
                        {link}
                      </Link>
                    ) : link === 'Contact Us' ? (
                      <Link
                        to="/contact-us"
                        className="inline-flex min-h-11 items-center hover:underline transition"
                      >
                        {link}
                      </Link>
                    ) : link === 'Privacy Policy' ? (
                      <Link
                        to="/privacy-policy"
                        className="inline-flex min-h-11 items-center hover:underline transition"
                      >
                        {link}
                      </Link>
                    ) : link === 'How we calculate impact' ? (
                      <Link
                        to="/how-we-calculate-impact"
                        className="inline-flex min-h-11 items-center hover:underline transition"
                      >
                        {link}
                      </Link>
                    ) : link === 'Terms & Conditions' ? (
                      <Link
                        to="/terms-of-service"
                        className="inline-flex min-h-11 items-center hover:underline transition"
                      >
                        {link}
                      </Link>
                    ) : (
                      <a
                        href="#"
                        className="inline-flex min-h-11 items-center hover:underline transition"
                      >
                        {link}
                      </a>
                    )}
                  </li>
                ))}
              </ul>
            </motion.div>
          ))}
          <motion.div
            className="max-w-xs text-center md:text-left w-full mx-auto md:mx-0"
            initial={{ x: 50, opacity: 0 }}
            whileInView={{ x: 0, opacity: 1 }}
            viewport={{ once: true }}
            transition={{ duration: 0.6, delay: 0.3 }}
          >
            <h3 className="font-semibold text-base text-moringa md:mb-5 mb-2">Get in touch</h3>
            <address className="text-sm mb-4 not-italic space-y-1">
              <p className="font-semibold text-moringa">{company.legalName}</p>
              <p>{company.address}</p>
            </address>
            <a
              href={`mailto:${company.email}`}
              className="inline-flex min-h-11 items-center rounded-full bg-moringa px-6 text-xs font-semibold text-fufu transition-all hover:bg-moringa-dark active:scale-95"
            >
              {company.email}
            </a>
          </motion.div>
        </div>
      </div>

      {/* Payment Methods Section */}
      <motion.div
        className="flex flex-col items-center pb-8 border-b border-moringa/15"
        initial={{ opacity: 0, y: 20 }}
        whileInView={{ opacity: 1, y: 0 }}
        viewport={{ once: true }}
        transition={{ duration: 0.5 }}
      >
        <p className="text-moringa-muted font-medium mb-4">We accept</p>
        <div className="flex items-center gap-4 flex-wrap justify-center">
          {/* MTN Momo */}
          <div className="w-16 h-16 rounded-full bg-surface border-2 border-surface-border flex items-center justify-center p-2 hover:border-moringa transition-colors">
            <img
              loading="lazy"
              decoding="async"
              src={assets.momo}
              alt="MTN Mobile Money"
              className="w-full h-full object-contain"
            />
          </div>

          {/* Airtel Money */}
          <div className="w-16 h-16 rounded-full bg-surface border-2 border-surface-border flex items-center justify-center p-2 hover:border-moringa transition-colors">
            <img
              loading="lazy"
              decoding="async"
              src={assets.airtel_money}
              alt="Airtel Money"
              className="w-full h-full object-contain"
            />
          </div>
        </div>
      </motion.div>

      <div className="py-4 flex flex-col sm:flex-row items-center justify-between gap-4">
        <motion.p
          className="text-sm md:text-base text-moringa-muted"
          initial={{ opacity: 0 }}
          whileInView={{ opacity: 1 }}
          viewport={{ once: true }}
          transition={{ duration: 0.6, delay: 0.2 }}
        >
          Copyright 2026 ©{' '}
          <Link to="/" className="hover:underline">
            {company.legalName}
          </Link>
          , {company.country}. All rights reserved.
        </motion.p>
        <motion.div
          className="flex items-center gap-4"
          initial={{ opacity: 0 }}
          whileInView={{ opacity: 1 }}
          viewport={{ once: true }}
          transition={{ duration: 0.6, delay: 0.3 }}
        >
          {socialLinks.map(({ label, href, Icon }) => (
            <a
              key={label}
              href={href}
              target="_blank"
              rel="noopener noreferrer"
              aria-label={`ChopNow on ${label}`}
              className="text-moringa-muted hover:text-moringa transition"
            >
              <Icon size={20} />
            </a>
          ))}
        </motion.div>
      </div>
    </div>
  );
};

export default Footer;
