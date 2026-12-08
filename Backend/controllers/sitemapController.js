/**
 * Sitemap of the public shop pages (www.chopnow.app/store/<id>), for search engines.
 * The static pages are in Frontend/public/sitemap.xml; robots.txt lists both.
 * Only shops that are live and approved, the same ones customers can browse.
 */
const Business = require('../models/Business');
const logger = require('../utils/logger');

const SITE = 'https://www.chopnow.app';
const MAX_URLS = 5000;

const getShopsSitemap = async (req, res) => {
  try {
    const shops = await Business.find({
      status: 'active',
      'verification.status': { $in: ['approved', 'verified'] },
    })
      .select('_id updatedAt')
      .sort({ updatedAt: -1 })
      .limit(MAX_URLS)
      .lean();

    const urls = shops
      .map(
        (s) =>
          `  <url>\n    <loc>${SITE}/store/${s._id}</loc>\n` +
          (s.updatedAt ? `    <lastmod>${new Date(s.updatedAt).toISOString()}</lastmod>\n` : '') +
          `    <changefreq>daily</changefreq>\n  </url>`
      )
      .join('\n');

    res
      .type('application/xml')
      .set('Cache-Control', 'public, max-age=3600')
      .send(
        `<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n${urls}\n</urlset>\n`
      );
  } catch (err) {
    logger.error({ err }, 'Shop sitemap failed');
    res.status(500).type('text/plain').send('Sitemap unavailable');
  }
};

module.exports = { getShopsSitemap };
