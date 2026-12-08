import React from 'react';
import { Wrench, Mail, Phone } from 'lucide-react';
import { usePlatformSettings } from '../context/PlatformSettingsContext';
import BrandLogo from './brand/BrandLogo';

// Values the admin Settings page shipped with. They were never real contact details, so they
// are never shown to visitors. Visitors are always sent to the ChopNow mailbox.
const PLACEHOLDER_PHONES = ['+250 788 000 000', '+250788000000'];

const MaintenanceMode = () => {
  const { settings } = usePlatformSettings();
  const supportEmail = 'contact@chopnow.app';
  const supportPhone = PLACEHOLDER_PHONES.includes(settings.supportPhone)
    ? ''
    : settings.supportPhone || '';

  return (
    <div className="flex min-h-screen items-center justify-center bg-moringa p-4">
      <div className="w-full max-w-lg text-center">
        <div className="mb-8 flex justify-center">
          <BrandLogo onDark height={40} />
        </div>

        <span className="mx-auto mb-8 flex h-20 w-20 items-center justify-center rounded-full bg-yellow text-moringa">
          <Wrench className="h-10 w-10" />
        </span>

        <h1 className="mb-6 font-display text-[clamp(2.5rem,8vw,4rem)] uppercase leading-none text-fufu">
          Back soon
        </h1>

        <p className="mb-8 text-lg leading-relaxed text-fufu/85">
          {settings.platformName || 'ChopNow'} is down for scheduled maintenance. We'll be back
          shortly. Thank you for your patience.
        </p>

        <div className="rounded-3xl bg-moringa-soft p-6">
          <p className="mb-4 text-fufu/85">Need urgent assistance? Contact us:</p>

          <div className="flex flex-col items-center justify-center gap-4 sm:flex-row">
            <a
              href={`mailto:${supportEmail}`}
              className="flex items-center gap-2 text-fufu transition-colors hover:text-yellow"
            >
              <Mail className="h-5 w-5" />
              <span>{supportEmail}</span>
            </a>

            {supportPhone && (
              <>
                <span className="hidden text-fufu/40 sm:block">|</span>

                <a
                  href={`tel:${supportPhone.replace(/\s+/g, '')}`}
                  className="flex items-center gap-2 text-fufu transition-colors hover:text-yellow"
                >
                  <Phone className="h-5 w-5" />
                  <span>{supportPhone}</span>
                </a>
              </>
            )}
          </div>
        </div>

        <p className="mt-8 font-mono text-xs uppercase tracking-[0.16em] text-fufu/60">
          {settings.platformTagline || 'Save Food, Save Money, Save the Planet'}
        </p>
      </div>
    </div>
  );
};

export default MaintenanceMode;
