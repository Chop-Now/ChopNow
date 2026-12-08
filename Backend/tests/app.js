/**
 * Test application helper
 *
 * Builds the same Express app that server.js builds but does NOT call
 * startServer(), connectDB(), or app.listen(). This lets supertest drive
 * requests directly against the app without opening a port.
 *
 * Environment variables (JWT_SECRET, MONGO_URI, NODE_ENV) are expected to
 * already be set by tests/setup.js before this module is required.
 */

require('dotenv').config();

// Ensure required env vars are present (setup.js sets defaults)
process.env.JWT_SECRET =
  process.env.JWT_SECRET || 'test-jwt-secret-that-is-at-least-32-characters-long';
process.env.MONGO_URI = process.env.MONGO_URI_TEST || 'mongodb://localhost:27017/chopnow-test';
process.env.NODE_ENV = 'test';

const express = require('express');
const mongoose = require('mongoose');
const cors = require('cors');
const cookieParser = require('cookie-parser');
const helmet = require('helmet');

// Import routes
const userRoutes = require('../routes/userRoutes');
const businessRoutes = require('../routes/businessRoutes');
const listingRoutes = require('../routes/listingRoutes');
const orderRoutes = require('../routes/orderRoutes');
const deliveryRoutes = require('../routes/deliveryRoutes');
const disputeRoutes = require('../routes/disputeRoutes');
const payoutRoutes = require('../routes/payoutRoutes');
const paymentRoutes = require('../routes/paymentRoutes');
const reviewRoutes = require('../routes/reviewRoutes');
const settingsRoutes = require('../routes/settingsRoutes');
const analyticsRoutes = require('../routes/analyticsRoutes');
const favoriteRoutes = require('../routes/favoriteRoutes');
const contactRoutes = require('../routes/contactRoutes');
const newsletterRoutes = require('../routes/newsletterRoutes');
const clientErrorRoutes = require('../routes/clientErrorRoutes');
const eventRoutes = require('../routes/eventRoutes');
const sitemapRoutes = require('../routes/sitemapRoutes');
const notificationRoutes = require('../routes/notificationRoutes');
const cartRoutes = require('../routes/cartRoutes');
const riderRoutes = require('../routes/riderRoutes');

// Import middleware
const { errorHandler, notFound } = require('../middleware/errorHandler');
const requestId = require('../middleware/requestId');
const { optionalAuth } = require('../middleware/auth');
const { checkMaintenanceMode } = require('../middleware/platformSettings');

const app = express();
app.set('query parser', require('../utils/queryParser').parseQuery);

// ── Minimal middleware stack (mirrors server.js but skips rate limiters,
//    swagger, pino-http, and integrations that are unnecessary for tests) ──
app.use(helmet({ contentSecurityPolicy: false }));
app.use(requestId);
app.use(cors());
app.use(express.json({ limit: '1mb' }));
app.use(express.urlencoded({ extended: true, limit: '1mb' }));
app.use((req, _res, next) => {
  if (req.body === undefined) req.body = {};
  next();
});
app.use(cookieParser());

// ── Security well-known ──
app.get('/.well-known/security.txt', (req, res) => {
  res
    .type('text/plain')
    .send(
      `Contact: mailto:security@chopnow.app\n` +
        `Preferred-Languages: en\n` +
        `Canonical: https://api.chopnow.app/.well-known/security.txt\n` +
        `Policy: https://chopnow.app/security-policy\n`
    );
});

// ── Health checks ──
app.get('/health', (req, res) => {
  res.json({ status: 'ok' });
});

app.get('/ready', (req, res) => {
  const dbReady = mongoose.connection.readyState === 1;
  if (dbReady) {
    res.json({ status: 'ready', database: 'connected' });
  } else {
    res.status(503).json({
      status: 'not ready',
      database: mongoose.STATES[mongoose.connection.readyState] || 'disconnected',
    });
  }
});

// ── Root ──
app.get('/', (req, res) => {
  res.json({
    message: 'Welcome to ChopNow API',
    version: '1.0.0',
  });
});

// M13: same maintenance-mode gate as server.js, so it can actually be tested.
app.use(optionalAuth);
app.use(checkMaintenanceMode);

// ── API routes ──
app.use('/api/v1/users', userRoutes);
app.use('/api/users', userRoutes); // backward compatibility
app.use('/api/v1/businesses', businessRoutes);
app.use('/api/v1/listings', listingRoutes);
app.use('/api/v1/orders', orderRoutes);
app.use('/api/v1/deliveries', deliveryRoutes);
app.use('/api/v1/disputes', disputeRoutes);
app.use('/api/v1/payouts', payoutRoutes);
app.use('/api/v1/payments', paymentRoutes);
app.use('/api/v1/reviews', reviewRoutes);
app.use('/api/v1/settings', settingsRoutes);
app.use('/api/v1/analytics', analyticsRoutes);
app.use('/api/v1/favorites', favoriteRoutes);
app.use('/api/v1/contact', contactRoutes);
app.use('/api/v1/newsletter', newsletterRoutes);
app.use('/api/v1/client-errors', clientErrorRoutes);
app.use('/api/v1/events', eventRoutes);
app.use('/api/v1/sitemap', sitemapRoutes);
app.use('/api/v1/notifications', notificationRoutes);
app.use('/api/v1/cart', cartRoutes);
app.use('/api/v1/rider', riderRoutes);
app.use('/api/analytics', analyticsRoutes);

// ── Error handling ──
app.use(notFound);
app.use(errorHandler);

module.exports = app;
