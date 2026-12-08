const { isConfigured, requestSubscription } = require('../services/newsletterService');
const logger = require('../utils/logger');

const CHECK_INBOX = 'Check your inbox and click the link to confirm your subscription.';

/**
 * @desc    Sign up for the ChopNow newsletter (double opt-in through Brevo)
 * @route   POST /api/newsletter
 * @access  Public (rate limited)
 *
 * Every valid address gets the same answer, whether or not it is already
 * subscribed, so the endpoint cannot be used to find out who is on the list.
 * The address is never logged (PII rule, root CLAUDE.md).
 */
const subscribe = async (req, res) => {
  // A hidden field real visitors never fill in; bots do. Pretend it worked, send nothing.
  if (typeof req.body?.website === 'string' && req.body.website.trim()) {
    return res.status(202).json({ message: CHECK_INBOX });
  }

  const email = typeof req.body?.email === 'string' ? req.body.email.trim().toLowerCase() : '';
  // Length first: the pattern is only run on short input (CodeQL polynomial-regex).
  if (email.length < 6 || email.length > 200 || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
    return res.status(400).json({ message: 'Please enter a valid email address' });
  }

  if (!isConfigured()) {
    logger.error('Newsletter sign-up refused: Brevo newsletter list or template is not configured');
    return res
      .status(503)
      .json({ message: 'Newsletter sign-up is not available right now. Please try again later.' });
  }

  try {
    await requestSubscription(email);
    return res.status(202).json({ message: CHECK_INBOX });
  } catch (error) {
    // Status only: the error object can carry the request body, which holds the address.
    logger.error({ status: error?.response?.status }, 'Newsletter sign-up failed at Brevo');
    return res
      .status(503)
      .json({ message: 'We could not sign you up right now. Please try again later.' });
  }
};

module.exports = { subscribe };
