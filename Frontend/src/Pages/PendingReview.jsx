import React from 'react';
import { Link, useNavigate } from 'react-router-dom';
import {
  Hourglass,
  FileSearch,
  MailCheck,
  LayoutDashboard,
  MessageCircleQuestion,
  Mail,
  RefreshCw,
} from 'lucide-react';
import { OnboardingShell, Section } from '../Components/onboarding/OnboardingShell';
import { primaryBtn, secondaryBtn, BUSINESS_STEPS } from '../Components/onboarding/styles';

const NEXT = [
  {
    icon: FileSearch,
    title: 'We check your details',
    text: 'Our team looks at your phone number, location and document.',
    now: true,
  },
  {
    icon: MailCheck,
    title: 'You get an email',
    text: 'We email you when your shop is approved, or if we need anything else.',
  },
  {
    icon: LayoutDashboard,
    title: 'You start selling',
    text: 'Your dashboard opens: add your first surplus deal and customers can buy it.',
  },
];

/** What a business sees after sending its details, while the team reviews them. */
const PendingReview = () => {
  const navigate = useNavigate();

  return (
    <OnboardingShell steps={BUSINESS_STEPS} current={2}>
      <div className="mt-8 space-y-4">
        <Section>
          <div className="flex flex-col items-center text-center">
            <span className="flex h-14 w-14 items-center justify-center rounded-full bg-yellow/25 text-moringa">
              <Hourglass className="h-7 w-7" aria-hidden="true" />
            </span>
            <p className="mt-4 font-mono text-[11px] font-medium uppercase tracking-[0.2em] text-pepper-text">
              Step 3 of 4
            </p>
            <h1 className="mt-1 text-2xl font-semibold text-moringa">
              Thanks! We're checking your shop
            </h1>
            <p className="mt-2 max-w-md text-[13px] leading-relaxed text-moringa-muted">
              You've done your part. Reviews usually take 1 to 3 business days. You don't need to
              keep this page open: we'll email you.
            </p>
            <div className="mt-5 flex w-full max-w-sm flex-col gap-2">
              <button type="button" onClick={() => navigate('/dashboard')} className={primaryBtn}>
                <RefreshCw className="h-4 w-4" aria-hidden="true" />
                Check my status
              </button>
              <Link to="/" className={`${secondaryBtn} h-11`}>
                Back to the ChopNow home page
              </Link>
            </div>
          </div>
        </Section>

        <Section title="What happens next">
          <ol className="space-y-4">
            {NEXT.map(({ icon: Icon, title, text, now }, i) => (
              <li key={title} className="flex gap-3">
                <span
                  className={`flex h-9 w-9 shrink-0 items-center justify-center rounded-lg ${now ? 'bg-yellow text-char' : 'bg-mint text-moringa'}`}
                >
                  <Icon className="h-4 w-4" aria-hidden="true" />
                </span>
                <div>
                  <p className="text-[13px] font-semibold text-char">
                    {i + 1}. {title}
                    {now && (
                      <span className="ml-2 rounded-full bg-yellow/30 px-2 py-0.5 text-[10px] font-semibold uppercase tracking-wide text-char">
                        Now
                      </span>
                    )}
                  </p>
                  <p className="mt-0.5 text-xs leading-relaxed text-moringa-muted">{text}</p>
                </div>
              </li>
            ))}
          </ol>
        </Section>

        <Section
          title="Questions?"
          hint="Most answers are in our FAQs. Or write to us and we'll reply."
        >
          <div className="flex flex-col gap-2 sm:flex-row">
            <Link to="/#faqs" className={`${secondaryBtn} flex-1`}>
              <MessageCircleQuestion className="h-4 w-4" aria-hidden="true" />
              Read the FAQs
            </Link>
            <a href="mailto:contact@chopnow.app" className={`${secondaryBtn} flex-1`}>
              <Mail className="h-4 w-4" aria-hidden="true" />
              contact@chopnow.app
            </a>
          </div>
        </Section>
      </div>
    </OnboardingShell>
  );
};

export default PendingReview;
