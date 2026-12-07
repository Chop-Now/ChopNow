const express = require('express');
const { getShopsSitemap } = require('../controllers/sitemapController');

const router = express.Router();

// GET /api/sitemap/shops.xml - public, for search engines (see robots.txt)
router.get('/shops.xml', getShopsSitemap);

module.exports = router;
