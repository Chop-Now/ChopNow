import React, { useState } from 'react';
import { ArrowRight, CheckCircle2, Mail, MapPin, Phone } from 'lucide-react';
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

const field =
  'w-full rounded-lg border border-fufu-border bg-surface px-4 py-3 text-sm text-char placeholder:text-moringa-muted/70 transition focus:border-moringa focus:outline-none focus:ring-2 focus:ring-moringa/15';
const labelClass = 'mb-1.5 block text-sm font-medium text-char';

const InfoCard = ({ Icon, label, children }) => (
  <div className="flex items-center gap-4 rounded-2xl border border-fufu-border bg-surface p-5">
    <span className="flex h-11 w-11 shrink-0 items-center justify-center rounded-xl bg-yellow text-char">
      <Icon size={20} aria-hidden="true" />
    </span>
    <div className="min-w-0">
      <p className="text-xs text-moringa-muted">{label}</p>
      <div className="font-semibold text-char">{children}</div>
    </div>
  </div>
);

const ContactUs = () => {
  const { settings } = usePlatformSettings();
  const supportEmail = settings?.supportEmail || company.email;
  const supportPhone = settings?.supportPhone;

  const empty = { subject: TOPICS[0], name: '', email: '', orderNumber: '', message: '' };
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
        { ...form, orderNumber: form.orderNumber.trim() || undefined },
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

      {/* Hero. pt clears the absolutely positioned header. */}
      <section className="relative overflow-hidden bg-moringa pt-[4.5rem]">
        <div
          aria-hidden="true"
          className="pointer-events-none absolute -right-48 top-0 h-[36rem] w-[36rem] rounded-full border border-fufu/10"
        />
        <div className="relative mx-auto max-w-6xl px-6 py-16 md:px-12 md:py-20">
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

      <section className="bg-fufu px-6 pb-24 pt-14 md:px-12 md:pt-20">
        <div className="mx-auto grid max-w-6xl gap-6 lg:grid-cols-[1.45fr_1fr]">
          {/* Form */}
          <div className="rounded-3xl border border-fufu-border bg-surface p-6 md:p-8">
            <h2 className="font-display text-3xl uppercase text-moringa">Send us a message</h2>

            {state.status === 'sent' ? (
              <div role="status" className="mt-6 flex flex-col items-start gap-3">
                <CheckCircle2 className="h-10 w-10 text-moringa" aria-hidden="true" />
                <p className="text-lg font-semibold text-char">
                  Thanks, your message has been sent.
                </p>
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
              <form onSubmit={onSubmit} className="mt-5 space-y-4">
                <div>
                  <label htmlFor="contact-topic" className={labelClass}>
                    Topic
                  </label>
                  <select
                    id="contact-topic"
                    value={form.subject}
                    onChange={set('subject')}
                    className={field}
                  >
                    {TOPICS.map((t) => (
                      <option key={t}>{t}</option>
                    ))}
                  </select>
                </div>
                <div className="grid gap-4 sm:grid-cols-2">
                  <div>
                    <label htmlFor="contact-name" className={labelClass}>
                      Your name
                    </label>
                    <input
                      id="contact-name"
                      required
                      minLength={2}
                      maxLength={100}
                      autoComplete="name"
                      placeholder="Full name"
                      value={form.name}
                      onChange={set('name')}
                      className={field}
                    />
                  </div>
                  <div>
                    <label htmlFor="contact-email" className={labelClass}>
                      Email
                    </label>
                    <input
                      id="contact-email"
                      type="email"
                      required
                      maxLength={200}
                      autoComplete="email"
                      placeholder="you@example.com"
                      value={form.email}
                      onChange={set('email')}
                      className={field}
                    />
                  </div>
                </div>
                <div>
                  <label htmlFor="contact-order" className={labelClass}>
                    Order number (optional)
                  </label>
                  <input
                    id="contact-order"
                    maxLength={30}
                    placeholder="CN-XXXXX"
                    value={form.orderNumber}
                    onChange={set('orderNumber')}
                    className={field}
                  />
                </div>
                <div>
                  <label htmlFor="contact-message" className={labelClass}>
                    Message
                  </label>
                  <textarea
                    id="contact-message"
                    required
                    rows={5}
                    maxLength={2000}
                    placeholder="How can we help?"
                    value={form.message}
                    onChange={set('message')}
                    className={`${field} resize-y`}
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
                  className="flex h-12 w-full items-center justify-center gap-2 rounded-lg bg-yellow text-sm font-semibold text-char transition hover:bg-yellow-dark active:scale-[0.99] disabled:opacity-60"
                >
                  {sending ? 'Sending...' : 'Send message'}
                  {!sending && <ArrowRight size={16} aria-hidden="true" />}
                </button>
              </form>
            )}
          </div>

          {/* Details */}
          <div className="flex flex-col gap-4">
            <InfoCard Icon={Mail} label="Email">
              <a href={`mailto:${supportEmail}`} className="break-all hover:underline">
                {supportEmail}
              </a>
            </InfoCard>
            {supportPhone && (
              <InfoCard Icon={Phone} label="Phone">
                <a href={`tel:${supportPhone.replace(/\s+/g, '')}`} className="hover:underline">
                  {supportPhone}
                </a>
              </InfoCard>
            )}
            <InfoCard Icon={MapPin} label="Office">
              <span className="text-sm font-semibold leading-snug">{company.address}</span>
            </InfoCard>

            {/* Map illustration (no tiles, no tracking); opens the real address in Google Maps. */}
            <a
              href={`https://www.google.com/maps/search/?api=1&query=${encodeURIComponent(company.address)}`}
              target="_blank"
              rel="noopener noreferrer"
              aria-label="Open our office address in Google Maps"
              className="group relative block h-48 overflow-hidden rounded-2xl border border-fufu-border bg-fufu-dim"
            >
              <svg
                aria-hidden="true"
                className="absolute inset-0 h-full w-full"
                viewBox="0 0 400 190"
                preserveAspectRatio="none"
              >
                <path d="M0 160 L400 80" stroke="#ffffff" strokeWidth="12" />
                <path d="M250 0 L200 190" stroke="#ffffff" strokeWidth="10" />
              </svg>
              <span className="absolute left-1/2 top-[44%] flex h-10 w-10 -translate-x-1/2 -translate-y-1/2 items-center justify-center rounded-full bg-moringa text-yellow shadow-lg transition group-hover:scale-110">
                <MapPin size={18} aria-hidden="true" />
              </span>
              <span className="absolute bottom-3 right-3 rounded-md bg-surface px-2.5 py-1 text-xs font-semibold text-moringa shadow">
                Open in Google Maps
              </span>
            </a>
          </div>
        </div>
      </section>

      <Footer />
    </>
  );
};

export default ContactUs;
