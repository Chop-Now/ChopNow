import React, { useState } from 'react';
import {
  ArrowRight,
  CheckCircle2,
  ChevronDown,
  Clock,
  Mail,
  MapPin,
  Phone,
  User,
} from 'lucide-react';
import api from '../services/api';
import Header from '../Components/Header';
import Footer from '../Components/Footer';
import { company } from '../config/company';
import { usePlatformSettings } from '../context/PlatformSettingsContext';

// Same topics as the mobile app's contact form (Mobile/lib/features/help/contact_screen.dart),
// so support sees one set of subjects whichever app a message came from.
const TOPICS = [
  'General Inquiry / Order Support',
  'Partner Bakery or Store Inquiry',
  'Payment or Refund Inquiry',
  'Pickup & Delivery Question',
  'Product Feedback & Suggestions',
];

// Support hours, from the contact page design. Not stored anywhere else yet:
// change them here if they are different.
const SUPPORT_HOURS = 'Monday to Saturday, 8am to 8pm';

// Filled, borderless fields on the white card (bg-moringa/5, not bg-gray-50:
// see the --color-gray-50 trap in the root CLAUDE.md).
const fill =
  'w-full rounded-xl bg-moringa/5 text-sm text-char placeholder:text-moringa-muted transition focus:outline-none focus:ring-2 focus:ring-moringa/30';

const IconField = ({ Icon, id, label, ...props }) => (
  <div className="relative">
    <label htmlFor={id} className="sr-only">
      {label}
    </label>
    <Icon
      size={18}
      aria-hidden="true"
      className="pointer-events-none absolute left-4 top-1/2 -translate-y-1/2 text-moringa-muted"
    />
    <input id={id} placeholder={label} className={`${fill} h-14 pl-11 pr-4`} {...props} />
  </div>
);

const InfoItem = ({ Icon, label, children }) => (
  <div className="flex items-center gap-3">
    <span className="flex h-10 w-10 shrink-0 items-center justify-center rounded-xl bg-yellow text-char">
      <Icon size={18} aria-hidden="true" />
    </span>
    <div className="min-w-0">
      <p className="text-xs text-moringa-muted">{label}</p>
      <div className="text-sm font-semibold text-char">{children}</div>
    </div>
  </div>
);

const ContactUs = () => {
  const { settings } = usePlatformSettings();
  // The public contact address is fixed (config/company.js), not the admin
  // "support email" setting, so this page always shows contact@chopnow.app.
  const supportEmail = company.email;
  const supportPhone = settings?.supportPhone;

  const empty = { subject: '', name: '', email: '', phone: '', message: '' };
  const [form, setForm] = useState(empty);
  const [state, setState] = useState({ status: 'idle', message: '', reference: '' });
  const sending = state.status === 'sending';
  const set = (key) => (e) => setForm((f) => ({ ...f, [key]: e.target.value }));

  const onSubmit = async (e) => {
    e.preventDefault();
    if (form.message.trim().length < 10) {
      setState({
        status: 'error',
        message: 'Please write a little more (at least 10 characters).',
      });
      return;
    }
    setState({ status: 'sending', message: '' });
    try {
      const { data } = await api.post(
        '/api/contact',
        {
          name: form.name,
          email: form.email,
          message: form.message,
          subject: form.subject || TOPICS[0],
          ...(form.phone.trim() && { phone: form.phone.trim() }),
        },
        { silent: true }
      );
      setState({ status: 'sent', message: '', reference: data?.reference || '' });
      setForm(empty);
    } catch (error) {
      setState({
        status: 'error',
        message:
          error.response?.data?.message || 'We could not send your message. Please try again.',
      });
    }
  };

  return (
    <>
      <Header />

      {/* Hero. pt clears the absolutely positioned header; the deep pb is
          where the form card overlaps it. */}
      <section className="relative overflow-hidden bg-moringa pt-[4.5rem]">
        <div
          aria-hidden="true"
          className="pointer-events-none absolute -right-48 top-0 h-[36rem] w-[36rem] rounded-full border border-fufu/10"
        />
        <div className="relative mx-auto max-w-5xl px-6 pb-40 pt-14 md:pb-48 md:pt-16">
          <p className="font-mono text-xs font-medium uppercase tracking-[0.25em] text-yellow">
            Contact
          </p>
          <h1
            className="mt-3 font-display uppercase leading-[0.95] text-fufu"
            style={{ fontSize: 'clamp(2.75rem, 7vw, 5.5rem)' }}
          >
            We read every message.
          </h1>
          <p className="mt-5 max-w-xl text-base leading-relaxed text-fufu/85 md:text-lg">
            Questions about an order, selling on ChopNow or riding with us? Send us a note and we
            will get back to you.
          </p>
        </div>
      </section>

      <section className="bg-surface px-4 pb-24 md:px-6">
        <div className="relative mx-auto -mt-28 max-w-5xl rounded-3xl border-[3px] border-char bg-surface p-6 md:-mt-36 md:p-12">
          <h2 className="text-3xl font-bold text-char md:text-5xl">Send us a message</h2>
          <p className="mt-4 max-w-3xl text-base leading-relaxed text-char md:text-lg">
            Questions, complaints or suggestions about an order, a payment, selling on ChopNow or
            riding with us: use this form, or email us at{' '}
            <a href={`mailto:${supportEmail}`} className="underline hover:text-moringa">
              {supportEmail}
            </a>
            .
          </p>

          {/* How else to reach us, above the form */}
          <div className="mt-8 grid gap-4 border-y border-fufu-border py-5 sm:grid-cols-3">
            <InfoItem Icon={Mail} label="Email">
              <a href={`mailto:${supportEmail}`} className="break-all hover:underline">
                {supportEmail}
              </a>
            </InfoItem>
            {supportPhone && (
              <InfoItem Icon={Phone} label="Phone">
                <a href={`tel:${supportPhone.replace(/\s+/g, '')}`} className="hover:underline">
                  {supportPhone}
                </a>
              </InfoItem>
            )}
            <InfoItem Icon={Clock} label="Hours">
              {SUPPORT_HOURS}
            </InfoItem>
          </div>

          {state.status === 'sent' ? (
            <div role="status" className="mt-8 flex flex-col items-start gap-3">
              <CheckCircle2 className="h-10 w-10 text-moringa" aria-hidden="true" />
              <p className="text-lg font-semibold text-char">Thanks, your message has been sent.</p>
              <p className="text-sm text-moringa-muted">
                We will reply to the email address you gave us.
                {state.reference && (
                  <>
                    {' '}
                    Your reference is <strong className="text-char">{state.reference}</strong>.
                  </>
                )}
              </p>
              <button
                type="button"
                onClick={() => setState({ status: 'idle', message: '', reference: '' })}
                className="mt-2 text-sm font-semibold text-moringa underline"
              >
                Send another message
              </button>
            </div>
          ) : (
            <form onSubmit={onSubmit} className="mt-8 space-y-4">
              <div className="grid gap-4 md:grid-cols-3">
                <IconField
                  Icon={User}
                  id="contact-name"
                  label="Your name"
                  required
                  minLength={2}
                  maxLength={100}
                  autoComplete="name"
                  value={form.name}
                  onChange={set('name')}
                />
                <IconField
                  Icon={Mail}
                  id="contact-email"
                  label="Your email address"
                  type="email"
                  required
                  maxLength={200}
                  autoComplete="email"
                  value={form.email}
                  onChange={set('email')}
                />
                <IconField
                  Icon={Phone}
                  id="contact-phone"
                  label="Your phone number (optional)"
                  type="tel"
                  maxLength={30}
                  autoComplete="tel"
                  value={form.phone}
                  onChange={set('phone')}
                />
              </div>

              {/* Topic: a dark bar with a "SELECT" hint; the native select
                  sits on top, so keyboard and screen readers work as usual. */}
              <div className="relative">
                <label htmlFor="contact-topic" className="sr-only">
                  Topic
                </label>
                <select
                  id="contact-topic"
                  value={form.subject}
                  onChange={set('subject')}
                  className="h-14 w-full cursor-pointer appearance-none rounded-xl bg-char pl-5 pr-32 text-sm text-fufu focus:outline-none focus:ring-2 focus:ring-yellow"
                >
                  <option value="" disabled>
                    Select a topic
                  </option>
                  {TOPICS.map((t) => (
                    <option key={t} value={t}>
                      {t}
                    </option>
                  ))}
                </select>
                <span
                  aria-hidden="true"
                  className="pointer-events-none absolute right-5 top-1/2 flex -translate-y-1/2 items-center gap-1.5 font-mono text-xs font-semibold uppercase tracking-[0.2em] text-fufu"
                >
                  Select <ChevronDown size={16} />
                </span>
              </div>

              <div>
                <label htmlFor="contact-message" className="sr-only">
                  Message
                </label>
                <textarea
                  id="contact-message"
                  required
                  rows={6}
                  maxLength={2000}
                  placeholder="Type a message..."
                  value={form.message}
                  onChange={set('message')}
                  className={`${fill} resize-y px-5 py-4`}
                />
              </div>

              {state.status === 'error' && (
                <p role="alert" className="text-sm text-red-700">
                  {state.message}
                </p>
              )}

              <button
                type="submit"
                disabled={sending}
                className="inline-flex h-12 items-center justify-center gap-2 rounded-lg bg-moringa px-7 text-sm font-semibold text-fufu transition hover:bg-moringa-dark active:scale-95 disabled:opacity-60"
              >
                {sending ? 'Sending...' : 'Submit message'}
                {!sending && <ArrowRight size={16} aria-hidden="true" />}
              </button>
            </form>
          )}
        </div>

        {/* Office address under the card, with a link to the map */}
        <p className="mx-auto mt-8 flex max-w-5xl items-start gap-2 text-sm text-moringa-muted">
          <MapPin size={16} aria-hidden="true" className="mt-0.5 shrink-0 text-moringa" />
          <span>
            <span className="font-semibold text-char">Office:</span> {company.address}.{' '}
            <a
              href={`https://www.google.com/maps/search/?api=1&query=${encodeURIComponent(company.address)}`}
              target="_blank"
              rel="noopener noreferrer"
              className="font-semibold text-moringa underline"
            >
              Open in Google Maps
            </a>
          </span>
        </p>
      </section>

      <Footer />
    </>
  );
};

export default ContactUs;
