import React from 'react';
import { Link } from 'react-router-dom';
import BackLink from '../Components/ui/BackLink';
import Footer from '../Components/Footer';

const DeleteAccount = () => {
  return (
    <div className="min-h-screen bg-fufu">
      <div className="bg-fufu/95 backdrop-blur-md border-b border-fufu-border sticky top-0 z-10">
        <div className="max-w-4xl mx-auto px-6 py-4">
          <BackLink />
        </div>
      </div>

      <div className="max-w-4xl mx-auto px-6 py-12">
        <h1 className="mb-3 font-display uppercase leading-none text-moringa text-4xl md:text-5xl">
          Delete your ChopNow account
        </h1>
        <p className="text-moringa-muted mb-8">
          You can delete your account yourself, in the app or on the website, or ask us to do it.
        </p>

        <div className="prose prose-gray max-w-[72ch]">
          <section className="mb-8">
            <h2 className="text-2xl font-semibold text-moringa mb-4">In the ChopNow app</h2>
            <ol className="list-decimal pl-6 text-moringa-muted space-y-2">
              <li>Open the Profile tab and tap Settings.</li>
              <li>Scroll to the Danger zone and tap Delete account.</li>
              <li>Read what is deleted and confirm.</li>
            </ol>
          </section>

          <section className="mb-8">
            <h2 className="text-2xl font-semibold text-moringa mb-4">Ask us to delete it</h2>
            <p className="text-moringa-muted leading-relaxed mb-4">
              If you cannot sign in, email{' '}
              <a href="mailto:contact@chopnow.app" className="text-moringa hover:underline">
                contact@chopnow.app
              </a>{' '}
              from the address on your account, with the subject &ldquo;Delete my account&rdquo;. We
              confirm it is you, then delete the account and tell you when it is done. You can also
              use our{' '}
              <Link to="/contact-us" className="text-moringa hover:underline">
                contact form
              </Link>
              .
            </p>
          </section>

          <section className="mb-8">
            <h2 className="text-2xl font-semibold text-moringa mb-4">What happens to your data</h2>
            <ul className="list-disc pl-6 text-moringa-muted space-y-2">
              <li>
                Deleted: your profile, saved addresses, cart, favourites, notifications and impact
                totals.
              </li>
              <li>
                Kept: past orders and payment records stay with the shops and payment providers,
                because the law requires them to keep financial records. They are no longer linked
                to a profile you can see.
              </li>
              <li>
                We cannot delete an account while an order is in progress or a shop is still owed
                money. Finish or cancel the order, or request your payout, and try again.
              </li>
            </ul>
            <p className="text-moringa-muted leading-relaxed mt-4">
              See our{' '}
              <Link to="/privacy-policy" className="text-moringa hover:underline">
                Privacy Policy
              </Link>{' '}
              for how long other data is kept.
            </p>
          </section>
        </div>
      </div>

      <Footer />
    </div>
  );
};

export default DeleteAccount;
