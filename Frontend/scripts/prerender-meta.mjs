// Runs after `vite build`. Writes one static copy of dist/index.html per public page, with that
// page's own title, description, canonical address and link-preview tags already in the <head>.
// Search engines and chat apps that do not run JavaScript then see the right text for every page.
// The app itself is unchanged: the same script bundle loads and takes over the page.
//
// Vercel serves a real file before it applies the catch-all rewrite, so dist/<route>/index.html
// answers /<route> and every other address still falls through to dist/index.html.
import { readFileSync, writeFileSync, mkdirSync, existsSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { PAGES, SITE_URL, OG_IMAGE } from '../src/site/seoData.js';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const dist = join(root, 'dist');
const indexPath = join(dist, 'index.html');

if (!existsSync(indexPath)) {
  console.error('prerender-meta: dist/index.html not found. Run `vite build` first.');
  process.exit(1);
}

const template = readFileSync(indexPath, 'utf8');

const esc = (text) =>
  String(text).replace(/&/g, '&amp;').replace(/"/g, '&quot;').replace(/</g, '&lt;');

function replaceOnce(html, pattern, replacement, label) {
  if (!pattern.test(html)) {
    throw new Error(`prerender-meta: could not find ${label} in dist/index.html`);
  }
  return html.replace(pattern, () => replacement);
}

function render(path, page) {
  const url = path === '/' ? `${SITE_URL}/` : `${SITE_URL}${path}`;
  let html = template;
  html = replaceOnce(
    html,
    /<title>[\s\S]*?<\/title>/,
    `<title>${esc(page.title)}</title>`,
    '<title>'
  );
  html = replaceOnce(
    html,
    /<meta\s+name="description"\s+content="[^"]*"\s*\/?>/,
    `<meta name="description" content="${esc(page.description)}" />`,
    'description'
  );
  html = replaceOnce(
    html,
    /<meta\s+property="og:url"\s+content="[^"]*"\s*\/?>/,
    `<meta property="og:url" content="${url}" />`,
    'og:url'
  );
  html = replaceOnce(
    html,
    /<meta\s+property="og:title"\s+content="[^"]*"\s*\/?>/,
    `<meta property="og:title" content="${esc(page.title)}" />`,
    'og:title'
  );
  html = replaceOnce(
    html,
    /<meta\s+property="og:description"\s+content="[^"]*"\s*\/?>/,
    `<meta property="og:description" content="${esc(page.description)}" />`,
    'og:description'
  );
  html = replaceOnce(
    html,
    /<meta\s+property="og:image"\s+content="[^"]*"\s*\/?>/,
    `<meta property="og:image" content="${OG_IMAGE}" />`,
    'og:image'
  );
  html = replaceOnce(
    html,
    /<meta\s+name="twitter:url"\s+content="[^"]*"\s*\/?>/,
    `<meta name="twitter:url" content="${url}" />`,
    'twitter:url'
  );
  html = replaceOnce(
    html,
    /<meta\s+name="twitter:title"\s+content="[^"]*"\s*\/?>/,
    `<meta name="twitter:title" content="${esc(page.title)}" />`,
    'twitter:title'
  );
  html = replaceOnce(
    html,
    /<meta\s+name="twitter:description"\s+content="[^"]*"\s*\/?>/,
    `<meta name="twitter:description" content="${esc(page.description)}" />`,
    'twitter:description'
  );
  html = replaceOnce(
    html,
    /<meta\s+name="twitter:image"\s+content="[^"]*"\s*\/?>/,
    `<meta name="twitter:image" content="${OG_IMAGE}" />`,
    'twitter:image'
  );
  // dist/index.html also answers every address that has no file of its own (product pages, the
  // sign-in pages and so on), so the home copy leaves the canonical and robots rule to the app.
  if (path === '/') return html;
  // For the other pages, write the canonical and robots rule in now instead of waiting for the app.
  html = replaceOnce(
    html,
    /<\/head>/,
    `    <link rel="canonical" href="${url}" />\n    <meta name="robots" content="index, follow" />\n  </head>`,
    '</head>'
  );
  return html;
}

let written = 0;
for (const [path, page] of Object.entries(PAGES)) {
  const html = render(path, page);
  if (path === '/') {
    writeFileSync(indexPath, html);
  } else {
    const dir = join(dist, path.slice(1));
    mkdirSync(dir, { recursive: true });
    writeFileSync(join(dir, 'index.html'), html);
  }
  written += 1;
}
console.log(`prerender-meta: wrote ${written} pages`);
