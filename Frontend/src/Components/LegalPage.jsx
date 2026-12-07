import React from 'react';
import Header from './Header';
import Footer from './Footer';

/**
 * Long-form text pages (Terms, Privacy, Impact methodology): site header, a
 * white page with a large centred title and one readable column, site footer.
 * The `.legal-prose` styles in index.css set the type for everything inside.
 */
const LegalPage = ({ title, updated, children }) => (
  <>
    <Header />
    {/* pt clears the absolutely positioned header */}
    <div className="bg-surface px-6 pb-28 pt-[4.5rem]">
      <div className="mx-auto max-w-3xl pt-14 md:pt-20">
        <h1 className="text-center text-4xl font-bold tracking-tight text-char md:text-6xl">
          {title}
        </h1>
        {updated && <p className="mt-4 text-center text-sm text-moringa-muted">{updated}</p>}
        <div className="legal-prose mt-12 md:mt-16">{children}</div>
      </div>
    </div>
    <Footer />
  </>
);

export default LegalPage;
