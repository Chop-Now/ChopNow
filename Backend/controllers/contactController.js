const crypto = require('crypto');
const { sendContactMessage } = require('../utils/emailService');
const logger = require('../utils/logger');

// Where Contact-page messages go (override with CONTACT_INBOX). Defaults to the public contact
// address (the admin-editable "support email" setting is shown to customers, not used here).
const CONTACT_INBOX = () => process.env.CONTACT_INBOX || 'contact@chopnow.app';

/**
 * @desc    Send a message from the public Contact page to the support inbox
 * @route   POST /api/contact
 * @access  Public (rate limited)
 */
const sendContact = async (req, res) => {
  const name = typeof req.body?.name === 'string' ? req.body.name.trim() : '';
  const email = typeof req.body?.email === 'string' ? req.body.email.trim() : '';
  const message = typeof req.body?.message === 'string' ? req.body.message.trim() : '';

  if (name.length < 2 || name.length > 100) {
    return res.status(400).json({ message: 'Please enter your name' });
  }
  if (email.length > 200 || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
    return res.status(400).json({ message: 'Please enter a valid email address' });
  }
  if (message.length < 10 || message.length > 2000) {
    return res.status(400).json({ message: 'Please write a message of 10 to 2000 characters' });
  }

  // Optional extras from the mobile app's contact form. Both are short free text; the
  // reference lets the sender quote the message back to support.
  const subject = typeof req.body?.subject === 'string' ? req.body.subject.trim().slice(0, 80) : '';
  const orderNumber =
    typeof req.body?.orderNumber === 'string' ? req.body.orderNumber.trim().slice(0, 30) : '';
  // Optional phone number from the web contact form, so support can call back.
  const phone = typeof req.body?.phone === 'string' ? req.body.phone.trim().slice(0, 30) : '';
  const reference = `MSG-${crypto.randomBytes(4).toString('hex').toUpperCase()}`;

  try {
    const sent = await sendContactMessage(CONTACT_INBOX(), {
      name,
      email,
      message,
      reference,
      ...(subject && { subject }),
      ...(orderNumber && { orderNumber }),
      ...(phone && { phone }),
    });
    if (!sent) {
      logger.error('Contact message could not be delivered by the mail provider');
      return res.status(503).json({
        message: `We could not send your message right now. Please email ${CONTACT_INBOX()} instead.`,
      });
    }
    return res.status(202).json({ message: 'Thanks, your message has been sent.', reference });
  } catch (error) {
    logger.error({ err: error }, 'Contact message failed');
    return res.status(500).json({ message: 'Something went wrong. Please try again.' });
  }
};

// Vendor sign-up interest goes to the founder's mailbox (override with VENDOR_INTEREST_INBOX).
module.exports = { sendContact };
