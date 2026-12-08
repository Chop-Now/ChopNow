/**
 * After `vite build`: give each public page its own HTML file with its own title,
 * description, link-preview tags and canonical address (dist/<page>/index.html).
 *
 * The site is a single-page app, so every address used to get the same index.html with
 * the home page's title. Google runs the JavaScript and sees the right one eventually,
 * but link previews (WhatsApp, Facebook, X, LinkedIn) never run it, and search engines
 * read the plain HTML first. Vercel serves a real file before the SPA rewrite, so
 * /contact-us gets dist/contact-us/index.html; anything else still gets index.html.
 */
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { PAGES, SITE, fullTitle } from '../src/seo/pages.js';

const dist = join(dirname(fileURLToPath(import.meta.url)), '..', 'dist');
const base = readFileSync(join(dist, 'index.html'), 'utf8');

const esc = (s) => String(s).replace(/&/g, '&amp;').replace(/"/g, '&quot;').replace(/</g, '&lt;');

const setMeta = (html, attr, key, value) => {
  const re = new RegExp(`(<meta\\s+${attr}="${key}"\\s+content=")[^"]*(")`);
  return re.test(html) ? html.replace(re, `$1${esc(value)}$2`) : html;
};

let written = 0;
for (const [path, { title, description }] of Object.entries(PAGES)) {
  if (path === '/') continue; // index.html is also the fallback for every other address
  const url = `${SITE}${path}`;
  const full = fullTitle(title);
  let html = base.replace(/<title>[^<]*<\/title>/, `<title>${esc(full)}</title>`);
  html = setMeta(html, 'name', 'description', description);
  html = setMeta(html, 'property', 'og:title', full);
  html = setMeta(html, 'property', 'og:description', description);
  html = setMeta(html, 'property', 'og:url', url);
  html = setMeta(html, 'name', 'twitter:title', full);
  html = setMeta(html, 'name', 'twitter:description', description);
  html = setMeta(html, 'name', 'twitter:url', url);
  html = html.replace('</head>', `    <link rel="canonical" href="${esc(url)}" />\n  </head>`);
  const out = join(dist, path.slice(1), 'index.html');
  mkdirSync(dirname(out), { recursive: true });
  writeFileSync(out, html);
  written += 1;
}
console.log(`prerender-meta: wrote ${written} page heads`);
