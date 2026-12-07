const express = require('express');
const { getShopsSitemap } = require('../controllers/sitemapController');
const { sitemapLimiter } = require('../middleware/routeLimits');

const router = express.Router();

// GET /api/sitemap/shops.xml - public, for search engines (see robots.txt)
router.get('/shops.xml', sitemapLimiter, getShopsSitemap);

module.exports = router;
