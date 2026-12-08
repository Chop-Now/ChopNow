import React, { useState } from 'react';
import toast from 'react-hot-toast';
import { CheckCircle2, Mail, MapPin, Phone } from 'lucide-react';
import api from '../services/api';
import SiteLayout from '../site/SiteLayout';
import Seo from '../site/Seo';
import { PageHero } from '../site/sections';
import { company } from '../config/company';
import { usePlatformSettings } from '../context/PlatformSettingsContext';
import { CONTACT_EMAIL } from '../site/config';
import { Card, Container, Display, IconTile, Section } from '../site/ui';

const TOPICS = [
  'General inquiry or order support',
  'Selling on ChopNow',
  'A problem with an order',
  'Riding with ChopNow',
  'Press and partnerships',
];

const inputClass =
  'mt-2 h-12 w-full rounded-xl border border-fufu-border bg-surface px-4 text-base text-moringa outline-none transition-colors placeholder:text-moringa-muted/70 focus:border-moringa';

const ContactUs = () => {
  const { settings } = usePlatformSettings();
  const email = CONTACT_EMAIL;
  const phone = settings?.supportPhone;

  const [form, setForm] = useState({
    subject: TOPICS[0],
    name: '',
    email: '',
    orderNumber: '',
    message: '',
  });
  const [sending, setSending] = useState(false);
  const [sent, setSent] = useState(false);
  const update = (field) => (e) => setForm((f) => ({ ...f, [field]: e.target.value }));

  const handleSubmit = async (e) => {
    e.preventDefault();
    if (form.message.trim().length < 10) {
      toast.error('Please write a little more (at least 10 characters)');
      return;
    }
    setSending(true);
    try {
      // The same /api/contact call as before. subject and orderNumber are the optional fields the
      // server already accepts; an empty order number is simply left out.
      const payload = {
        name: form.name,
        email: form.email,
        message: form.message,
        subject: form.subject,
        ...(form.orderNumber.trim() ? { orderNumber: form.orderNumber.trim() } : {}),
      };
      await api.post('/api/contact', payload, { silent: true });
      setSent(true);
      setForm({ subject: TOPICS[0], name: '', email: '', orderNumber: '', message: '' });
    } catch (error) {
      // A server-side failure (the mail service is down) is answered with our public address, not
      // whichever inbox the server happens to name in its own text.
      const serverSide = (error.response?.status || 0) >= 500;
      toast.error(
        serverSide
          ? `We could not send your message right now. Please email ${email} instead.`
          : error.response?.data?.errors?.[0]?.msg ||
              error.response?.data?.message ||
              'We could not send your message. Please try again.'
      );
    } finally {
      setSending(false);
    }
  };

  const details = [
    { icon: Mail, label: 'Email', value: email, href: `mailto:${email}` },
    phone && {
      icon: Phone,
      label: 'Phone',
      value: phone,
      href: `tel:${phone.replace(/\s+/g, '')}`,
    },
    { icon: MapPin, label: 'Office', value: company.address },
  ].filter(Boolean);

  return (
    <SiteLayout>
      <Seo path="/contact-us" crumb="Contact" />
      <PageHero
        eyebrow="Contact"
        title="We read every message."
        intro="Questions about an order or selling on ChopNow? Send us a note and we will get back to you."
      />

      <Section tone="fufu" className="lg:py-24">
        <Container className="grid items-start gap-8 lg:grid-cols-[1.25fr_1fr] lg:gap-10">
          <Card className="p-6 sm:p-10">
            <Display as="h2" size="h3">
              Send us a message
            </Display>

            {sent ? (
              <div role="status" className="mt-6 rounded-2xl bg-fufu p-6 text-center">
                <CheckCircle2 className="mx-auto h-9 w-9 text-moringa" aria-hidden="true" />
                <p className="mt-3 text-lg font-semibold text-moringa">
                  Thanks, your message has been sent.
                </p>
                <p className="mt-1 text-base text-moringa-muted">
                  We will reply to your email address as soon as we can.
                </p>
              </div>
            ) : (
              <form onSubmit={handleSubmit} className="mt-6 grid gap-5 sm:grid-cols-2">
                <div className="sm:col-span-2">
                  <label htmlFor="topic" className="text-sm font-semibold text-moringa">
                    Topic
                  </label>
                  <select
                    id="topic"
                    className={inputClass}
                    value={form.subject}
                    onChange={update('subject')}
                  >
                    {TOPICS.map((t) => (
                      <option key={t}>{t}</option>
                    ))}
                  </select>
                </div>
                <div>
                  <label htmlFor="name" className="text-sm font-semibold text-moringa">
                    Your name
                  </label>
                  <input
                    id="name"
                    name="name"
                    className={inputClass}
                    value={form.name}
                    onChange={update('name')}
                    maxLength={100}
                    placeholder="Full name"
                    autoComplete="name"
                    required
                  />
                </div>
                <div>
                  <label htmlFor="email" className="text-sm font-semibold text-moringa">
                    Email
                  </label>
                  <input
                    id="email"
                    name="email"
                    type="email"
                    className={inputClass}
                    value={form.email}
                    onChange={update('email')}
                    placeholder="you@example.com"
                    autoComplete="email"
                    required
                  />
                </div>
                <div className="sm:col-span-2">
                  <label htmlFor="orderNumber" className="text-sm font-semibold text-moringa">
                    Order number (optional)
                  </label>
                  <input
                    id="orderNumber"
                    name="orderNumber"
                    className={inputClass}
                    value={form.orderNumber}
                    onChange={update('orderNumber')}
                    maxLength={30}
                    placeholder="Shown on your order"
                    autoComplete="off"
                  />
                </div>
                <div className="sm:col-span-2">
                  <label htmlFor="message" className="text-sm font-semibold text-moringa">
                    Message
                  </label>
                  <textarea
                    id="message"
                    name="message"
                    className={`${inputClass} h-40 resize-none py-3`}
                    value={form.message}
                    onChange={update('message')}
                    maxLength={2000}
                    placeholder="How can we help?"
                    required
                  />
                </div>
                <div className="sm:col-span-2">
                  <button
                    type="submit"
                    disabled={sending}
                    className="inline-flex min-h-14 w-full items-center justify-center rounded-xl bg-moringa px-8 text-base font-semibold text-fufu transition-colors hover:bg-moringa-dark focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-moringa disabled:opacity-60 sm:w-auto"
                  >
                    {sending ? 'Sending…' : 'Send message'}
                  </button>
                </div>
              </form>
            )}
          </Card>

          <div className="space-y-4">
            {details.map((d) => (
              <Card key={d.label} className="flex items-center gap-4 p-5">
                <IconTile icon={d.icon} size="sm" />
                <div className="min-w-0">
                  <p className="text-sm text-moringa-muted">{d.label}</p>
                  {d.href ? (
                    <a
                      href={d.href}
                      className="break-words text-[1.0625rem] font-bold text-moringa underline-offset-2 hover:underline"
                    >
                      {d.value}
                    </a>
                  ) : (
                    <p className="text-[1.0625rem] font-bold leading-snug text-moringa">
                      {d.value}
                    </p>
                  )}
                </div>
              </Card>
            ))}
            <p className="px-1 text-sm leading-relaxed text-moringa-muted">
              Company: {company.legalName}, {company.country}.
            </p>
          </div>
        </Container>
      </Section>
    </SiteLayout>
  );
};

export default ContactUs;
