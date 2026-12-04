/**
 * Jest Test Setup
 *
 * - Connects to a test MongoDB instance (MONGO_URI env var or localhost fallback)
 * - Clears all collections before each test
 * - Closes the connection after all tests
 * - Mocks the logger to suppress output during tests
 * - Mocks emailService to prevent real emails from being sent
 */
const mongoose = require('mongoose');

// ── Set required env vars for the app to load without crashing ──
process.env.JWT_SECRET =
  process.env.JWT_SECRET || 'test-jwt-secret-that-is-at-least-32-characters-long';
process.env.MONGO_URI = process.env.MONGO_URI_TEST || 'mongodb://localhost:27017/chopnow-test';
process.env.NODE_ENV = 'test';
// Cash is off in production unless this is set; suites that test cash need it.
process.env.ALLOW_CASH_PAYMENTS = 'true';
process.env.FIELD_ENCRYPTION_KEY =
  process.env.FIELD_ENCRYPTION_KEY || require('crypto').randomBytes(32).toString('base64');
// M6: verifySignature now requires this explicit opt-in to accept an
// unsigned pawaPay webhook - tests deliberately post to /payments/webhook
// without real RFC-9421 signatures, so it must be on here.
process.env.PAWAPAY_ALLOW_UNSIGNED_WEBHOOKS = 'true';
// The courier is off in tests unless a suite switches it on with a fake fetch: a developer's local
// .env may hold the real key, and no test may ever reach the real courier.
process.env.MOVING_MAN_API_KEY = '';
process.env.MOVING_MAN_COMPANY = '';

// ── Mock the logger so tests produce no pino output ──
jest.mock('../utils/logger', () => {
  const noop = () => {};
  const child = () => mockLogger;
  const mockLogger = {
    info: noop,
    warn: noop,
    error: noop,
    debug: noop,
    fatal: noop,
    trace: noop,
    child,
    // pino-http compatibility
    level: 'silent',
  };
  return mockLogger;
});

// ── Mock emailService so no real emails are ever sent ──
// Every export is mocked (derived from the real module) so a newly-added email
// helper can never silently be `undefined` in tests.
jest.mock('../utils/emailService', () => {
  const actual = jest.requireActual('../utils/emailService');
  return Object.fromEntries(
    Object.keys(actual).map((name) => [name, jest.fn().mockResolvedValue(true)])
  );
});

// ── Connect to test database before the suite runs ──
beforeAll(async () => {
  const uri = process.env.MONGO_URI;

  // Safety guard: Check if uri points to production Atlas instance
  if (uri && (uri.includes('mongodb.net') || uri.includes('replicaSet') || !uri.includes('test'))) {
    console.error(
      '❌ FATAL ERROR: Attempting to run tests against a non-test or production database: ' + uri
    );
    process.exit(1);
  }

  // Disconnect first if already connected (e.g. app preloaded connection)
  if (mongoose.connection.readyState !== 0) {
    await mongoose.disconnect();
  }
  // Fail fast with a clear error instead of hanging until the hook times out.
  await mongoose.connect(uri, { serverSelectionTimeoutMS: 10000 });
});

// ── Clear every collection before each test for isolation ──
beforeEach(async () => {
  const collections = mongoose.connection.collections;
  for (const key of Object.keys(collections)) {
    await collections[key].deleteMany({});
  }
});

// ── Tear down after the entire suite ──
afterAll(async () => {
  await mongoose.connection.close();
});
