import React, { useEffect, useRef, useState } from 'react';
import SiteLayout from './SiteLayout';
import Seo from './Seo';
import { Container, Display, Eyebrow, HeroArc } from './ui';

/**
 * Frame for the Privacy Policy and Terms of Service: the design's light hero, a sticky "On this page" list
 * built from the page's own headings, and the long text in a readable column. The text itself lives in the
 * page files, unchanged (the mobile app reads it from there too).
 */
const LegalLayout = ({ path, title, crumb, updated, intro, children }) => {
  const body = useRef(null);
  const [toc, setToc] = useState([]);

  useEffect(() => {
    const heads = [...(body.current?.querySelectorAll('h2') || [])];
    heads.forEach((h, i) => {
      h.id = `section-${i + 1}`;
      h.classList.add('scroll-mt-28');
    });
    setToc(heads.map((h) => ({ id: h.id, label: h.textContent.trim() })));
  }, []);

  return (
    <SiteLayout>
      <Seo path={path} crumb={crumb} />
      <section className="relative overflow-hidden bg-fufu">
        <HeroArc tone="light" />
        <Container className="relative py-14 sm:py-20 lg:py-24">
          <Eyebrow>{updated}</Eyebrow>
          <Display as="h1" size="h1" className="mt-5">
            {title}
          </Display>
          {intro && (
            <p className="mt-6 max-w-2xl text-[1.0625rem] leading-relaxed text-moringa sm:text-[1.1875rem]">
              {intro}
            </p>
          )}
        </Container>
      </section>

      <section className="bg-surface">
        <Container className="grid gap-10 py-14 sm:py-16 lg:grid-cols-[17rem_1fr] lg:gap-16 lg:py-20">
          <nav aria-label="On this page" className="hidden lg:block">
            <div className="sticky top-28">
              <p className="font-mono text-[12px] uppercase tracking-[0.2em] text-moringa-muted">
                On this page
              </p>
              <ol className="mt-4 border-t border-fufu-border">
                {toc.map((t) => (
                  <li key={t.id} className="border-b border-fufu-border">
                    <a
                      href={`#${t.id}`}
                      className="block py-2.5 text-[15px] font-semibold leading-snug text-moringa transition-colors hover:text-pepper-deep"
                    >
                      {t.label}
                    </a>
                  </li>
                ))}
              </ol>
            </div>
          </nav>
          <div
            ref={body}
            className="max-w-[46rem] text-[1.0625rem] [&_a]:underline [&_a]:underline-offset-2 [&_h2]:mb-4 [&_h2]:font-display [&_h2]:text-[clamp(1.5rem,2.6vw,1.875rem)] [&_h2]:font-normal [&_h2]:uppercase [&_h2]:leading-[1.08] [&_h2]:tracking-[0.003em] [&_h3]:mb-3 [&_h3]:text-[1.125rem] [&_h3]:font-bold [&_li]:leading-relaxed [&_section]:mb-10 [&_section]:border-b [&_section]:border-fufu-border [&_section]:pb-10 [&_section:last-child]:border-b-0"
          >
            {children}
          </div>
        </Container>
      </section>
    </SiteLayout>
  );
};

export default LegalLayout;
