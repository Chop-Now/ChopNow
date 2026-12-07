/**
 * Rate limits declared on the routes themselves. The whole API already sits behind the
 * per-IP limit in server.js; these add tighter, route-specific caps (and make the limit
 * visible where the route is defined).
 */
const rateLimit = require('express-rate-limit');
const { HybridRateLimitStore } = require('../utils/rateLimitStore');
const { clientIpKey } = require('../utils/clientIp');

const limiter = (name, windowMs, max, message) =>
  rateLimit({
    store: new HybridRateLimitStore(name),
    keyGenerator: clientIpKey,
    windowMs,
    max,
    message: { message },
    standardHeaders: true,
    legacyHeaders: false,
    // The test suite sends hundreds of requests from one address on purpose.
    skip: () => process.env.NODE_ENV === 'test',
  });

// Admin dashboard reads (site stats, live visitors, visit history): far above real use.
const adminReadLimiter = limiter(
  'adminReadLimiter',
  60 * 1000,
  120,
  'Too many requests, please wait a moment.'
);

// Analytics for shops and customers (sales series, impact): generous, the apps refresh these.
const analyticsLimiter = limiter(
  'analyticsLimiter',
  60 * 1000,
  120,
  'Too many requests, please wait a moment.'
);

// Public sitemap for search engines: they fetch it a few times a day.
const sitemapLimiter = limiter('sitemapLimiter', 15 * 60 * 1000, 60, 'Too many requests.');

module.exports = { adminReadLimiter, analyticsLimiter, sitemapLimiter };
