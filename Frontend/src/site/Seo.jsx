import React from 'react';
import { Helmet } from 'react-helmet-async';
import { OG_IMAGE, PAGES, SITE_NAME, SITE_URL } from './seoData';

/**
 * Title, description, social cards and structured data for one marketing page. The text comes from
 * seoData.js, which the build also uses to write each page's static <head>, so what a crawler reads
 * without running JavaScript matches what the page shows.
 *
 * `jsonLd` is an object (or array of objects) added as application/ld+json.
 * `crumb` adds a BreadcrumbList for inner pages.
 */
const Seo = ({ path, jsonLd, crumb, image = OG_IMAGE }) => {
  const page = PAGES[path];
  if (!page) return null;
  const url = path === '/' ? `${SITE_URL}/` : `${SITE_URL}${path}`;
  const graph = [];
  if (crumb) {
    graph.push({
      '@context': 'https://schema.org',
      '@type': 'BreadcrumbList',
      itemListElement: [
        { '@type': 'ListItem', position: 1, name: 'Home', item: `${SITE_URL}/` },
        { '@type': 'ListItem', position: 2, name: crumb, item: url },
      ],
    });
  }
  if (jsonLd) graph.push(...(Array.isArray(jsonLd) ? jsonLd : [jsonLd]));

  return (
    <Helmet>
      <title>{page.title}</title>
      <meta name="description" content={page.description} />
      <link rel="canonical" href={url} />
      <meta property="og:type" content="website" />
      <meta property="og:site_name" content={SITE_NAME} />
      <meta property="og:title" content={page.title} />
      <meta property="og:description" content={page.description} />
      <meta property="og:url" content={url} />
      <meta property="og:image" content={image} />
      <meta name="twitter:card" content="summary_large_image" />
      <meta name="twitter:title" content={page.title} />
      <meta name="twitter:description" content={page.description} />
      <meta name="twitter:image" content={image} />
      {graph.map((item, i) => (
        <script key={i} type="application/ld+json">
          {JSON.stringify(item)}
        </script>
      ))}
    </Helmet>
  );
};

export default Seo;
