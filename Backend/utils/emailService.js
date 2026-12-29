const sgMail = require('@sendgrid/mail');
const axios = require('axios');
const logger = require('./logger');

// Initialize SendGrid only if configured and Brevo is not active
if (process.env.SENDGRID_API_KEY && !process.env.BREVO_API_KEY) {
  sgMail.setApiKey(process.env.SENDGRID_API_KEY);
}

const FROM_EMAIL = process.env.FROM_EMAIL || 'noreply@chopnow.app';
const FROM_NAME = process.env.FROM_NAME || 'ChopNow';
const APP_URL = process.env.FRONTEND_URL || 'https://www.chopnow.app';

/**
 * Send email using Brevo or SendGrid
 */
const SEND_TIMEOUT_MS = 10000;

// Where a reply to a system email lands. Defaults to the inbox that already receives the
// Contact page, so a reply is never sent to the no-reply address.
const REPLY_TO = () => process.env.CONTACT_INBOX || 'chopnow.app@gmail.com';

// A network error, a timeout, a 429 or a 5xx is worth one more try; a 4xx (bad address, bad
// key) will fail the same way again.
const isRetryable = (error) => {
  const status = error?.response?.status;
  return !status || status === 429 || status >= 500;
};

const postToBrevo = (payload) =>
  axios.post('https://api.brevo.com/v3/smtp/email', payload, {
    timeout: SEND_TIMEOUT_MS,
    headers: {
      'api-key': process.env.BREVO_API_KEY,
      'content-type': 'application/json',
    },
  });

const sendEmail = async (to, subject, html, { replyTo = REPLY_TO() } = {}) => {
  try {
    // ── Use Brevo API if Key is Configured ──
    if (process.env.BREVO_API_KEY) {
      const payload = {
        sender: { name: FROM_NAME, email: FROM_EMAIL },
        to: [{ email: to }],
        subject,
        htmlContent: html,
        ...(replyTo ? { replyTo: { email: replyTo } } : {}),
      };
      let response;
      try {
        response = await postToBrevo(payload);
      } catch (firstError) {
        if (!isRetryable(firstError)) throw firstError;
        logger.warn({ status: firstError?.response?.status }, 'Email send failed, retrying once');
        response = await postToBrevo(payload);
      }
      return response.status === 201 || response.status === 200;
    }

    // ── Fallback to SendGrid ──
    if (!process.env.SENDGRID_API_KEY) {
      logger.warn('No email service configured (Neither BREVO_API_KEY nor SENDGRID_API_KEY found)');
      return false;
    }

    const msg = {
      to,
      from: {
        email: FROM_EMAIL,
        name: FROM_NAME,
      },
      subject,
      html,
      ...(replyTo ? { replyTo } : {}),
    };

    await sgMail.send(msg);
    return true;
  } catch (error) {
    logger.error({ err: error }, 'Error sending email');
    if (error.response && error.response.data) {
      logger.error({ body: error.response.data }, 'Email service response details');
    } else if (error.response) {
      logger.error({ body: error.response.body }, 'SendGrid error details');
    }
    return false;
  }
};

/* ──────────────────────────────────────────────────────────────────────────
 * ChopNow email kit
 *
 * Every email goes through emailTemplate() so they all look like one platform:
 * Moringa header with the real logo, a hero band (Now Yellow or Fufu), a white
 * body, and a dark footer. Layout is tables + inline styles because mail clients
 * ignore most modern CSS. Web fonts (Anton, Poppins, JetBrains Mono) load where
 * the client allows it; the fallbacks are Impact / Segoe UI / Consolas.
 *
 * Colour rules (see CLAUDE.md): never white on Now Yellow; Moringa or Char only.
 * The logo and footer links always point at the public site, never at a dev URL.
 * ────────────────────────────────────────────────────────────────────────── */

const SITE_URL = 'https://www.chopnow.app';
const LOGO_URL = `${SITE_URL}/email/chopnow-logo-email.png`;
const MARK_URL = `${SITE_URL}/email/chopnow-mark-email.png`;
const SUPPORT_EMAIL = 'contact@chopnow.app';

const C = {
  moringa: '#0B3B2C',
  deep: '#062B20',
  yellow: '#FFC531',
  pepper: '#E8552F',
  pepperText: '#B2381A', // pepper darkened to pass AA on cream at small sizes
  fufu: '#FAF3E4',
  fufuDim: '#F2EAD6',
  line: '#E6DCC3',
  char: '#17150F',
  muted: '#53655C',
  page: '#F1ECDF',
};
const F_HEAD = "Anton,Impact,'Arial Narrow',sans-serif";
const F_BODY = "Poppins,'Segoe UI',Helvetica,Arial,sans-serif";
const F_MONO = "'JetBrains Mono',Consolas,'Courier New',monospace";

const escapeHtml = (value) =>
  String(value ?? '').replace(
    /[&<>"']/g,
    (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]
  );
const esc = escapeHtml;

/**
 * A background that survives Gmail's dark-mode colour inversion: Gmail leaves
 * gradient backgrounds alone, so a flat colour is also given as a one-colour gradient.
 */
const solid = (c) => `background:${c};background-image:linear-gradient(${c},${c});`;

/** Body paragraph. `html` must already be escaped / trusted. */
const p = (html, style = '') =>
  `<p style="margin:0 0 16px;font-family:${F_BODY};font-size:15px;line-height:1.6;color:${C.char};${style}">${html}</p>`;

const small = (html) => p(html, `font-size:13px;color:${C.muted};margin:0 0 12px;`);

const greet = (name) => p(`Hello ${esc(name)},`);

const eyebrow = (text, color = C.pepperText) =>
  `<div style="font-family:${F_MONO};font-size:11px;font-weight:700;letter-spacing:2px;text-transform:uppercase;color:${color};margin:0 0 10px;">${esc(text)}</div>`;

/** Primary call to action: Moringa fill, white text. */
const button = (href, label) =>
  `<table role="presentation" align="center" cellpadding="0" cellspacing="0" border="0" style="margin:24px auto;"><tr><td align="center" bgcolor="${C.moringa}" style="${solid(C.moringa)}border-radius:12px;"><a href="${esc(href)}" target="_blank" style="display:inline-block;padding:15px 34px;font-family:${F_BODY};font-size:15px;font-weight:700;color:#FFFFFF;text-decoration:none;border-radius:12px;">${esc(label)}</a></td></tr></table>`;

/** Secondary, outlined link button (map apps). */
const ghostButton = (href, label) =>
  `<a href="${esc(href)}" target="_blank" style="display:inline-block;margin:0 6px 8px 0;padding:9px 16px;font-family:${F_BODY};font-size:13px;font-weight:700;color:${C.moringa};text-decoration:none;border:2px solid ${C.moringa};border-radius:10px;">${esc(label)}</a>`;

const linkFallback = (url) =>
  small(
    `Or copy and paste this link into your browser:<br><span style="word-break:break-all;color:${C.moringa};">${esc(url)}</span>`
  );

/** A soft Fufu panel. */
const panel = (inner, style = '') =>
  `<table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="margin:0 0 20px;"><tr><td style="background:${C.fufuDim};border-radius:16px;padding:24px;text-align:center;${style}">${inner}</td></tr></table>`;

/** A row of single-character tiles: the OTP and the pickup code. */
const codeTiles = (code) => {
  const chars = [...String(code ?? '')];
  const cells = chars
    .map(
      (ch) =>
        `<td width="42" height="56" align="center" valign="middle" style="width:42px;height:56px;background:#FFFFFF;border:2px solid ${C.moringa};border-radius:10px;font-family:${F_HEAD};font-size:30px;line-height:56px;color:${C.moringa};text-align:center;">${esc(ch)}</td>`
    )
    .join('<td width="6" style="width:6px;font-size:0;line-height:0;">&nbsp;</td>');
  return `<table role="presentation" align="center" cellpadding="0" cellspacing="0" border="0" style="margin:0 auto 12px;"><tr>${cells}</tr></table>`;
};

/** Card of label / value rows. `last: true` makes the final row the bold total. */
const detailsCard = (rows, { totalRow = false } = {}) => {
  const list = rows.filter(Boolean);
  const body = list
    .map(([label, value], i) => {
      const isTotal = totalRow && i === list.length - 1;
      const border = isTotal ? `border-top:1px solid ${C.line};` : '';
      return `<tr><td style="padding:8px 0;${border}font-family:${F_BODY};font-size:${isTotal ? 15 : 14}px;font-weight:${isTotal ? 700 : 400};color:${C.char};">${esc(label)}</td><td align="right" style="padding:8px 0;${border}font-family:${isTotal ? F_HEAD : F_BODY};font-size:${isTotal ? 20 : 14}px;font-weight:${isTotal ? 400 : 600};color:${C.moringa};text-align:right;">${esc(value)}</td></tr>`;
    })
    .join('');
  return `<table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="margin:0 0 20px;"><tr><td style="border:1px solid ${C.line};border-radius:16px;padding:8px 20px;"><table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0">${body}</table></td></tr></table>`;
};

/** Highlighted note. tone: info | warn | danger. `htmlBody` is trusted/escaped by the caller. */
const notice = (title, htmlBody, tone = 'info') => {
  const tones = {
    info: { bg: C.fufuDim, bar: C.moringa },
    warn: { bg: '#FFF1CC', bar: C.yellow },
    danger: { bg: '#FBE6DF', bar: C.pepper },
  };
  const t = tones[tone] || tones.info;
  return `<table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="margin:0 0 20px;"><tr><td style="background:${t.bg};border-left:5px solid ${t.bar};border-radius:6px 14px 14px 6px;padding:16px 20px;font-family:${F_BODY};font-size:14px;line-height:1.55;color:${C.char};">${
    title
      ? `<div style="font-weight:700;color:${C.moringa};margin:0 0 4px;">${esc(title)}</div>`
      : ''
  }${htmlBody}</td></tr></table>`;
};

const bulletList = (items) =>
  `<ul style="margin:0 0 20px;padding-left:20px;font-family:${F_BODY};font-size:14px;line-height:1.6;color:${C.char};">${items
    .map((i) => `<li style="margin:0 0 8px;">${i}</li>`)
    .join('')}</ul>`;

const sectionTitle = (text) =>
  `<div style="font-family:${F_HEAD};font-size:22px;text-transform:uppercase;color:${C.moringa};margin:8px 0 12px;">${esc(text)}</div>`;

/**
 * The shared layout. Options:
 *  tone      'yellow' (celebratory / orders) or 'cream' (security, notices)
 *  eyebrow   small mono line above the headline
 *  lead      one or two sentences under the headline
 *  tag       small label at the right of the header (e.g. ORDER CN-20481, SECURITY)
 *  reason    why the person got this email (footer)
 */
const emailTemplate = (title, content, opts = {}) => {
  const { tone = 'cream', eyebrow: eyebrowText, lead, tag, reason, signoff = true } = opts;
  const heroBg = tone === 'yellow' ? C.yellow : C.fufu;
  const eyebrowColor = tone === 'yellow' ? C.moringa : C.pepperText;
  const headline = `${String(title ?? '')
    .trim()
    .replace(/[.!\s]+$/, '')}.`;
  const footerReason = reason || 'You are getting this email because you have a ChopNow account.';
  const preheader = esc(lead || title || '');

  return `<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<meta name="x-apple-disable-message-reformatting">
<meta name="color-scheme" content="light only">
<meta name="supported-color-schemes" content="light only">
<title>${esc(title)}</title>
<link href="https://fonts.googleapis.com/css2?family=Anton&family=JetBrains+Mono:wght@500;700&family=Poppins:wght@400;600;700&display=swap" rel="stylesheet">
<style>
  @media only screen and (max-width: 480px) {
    .cn-h1 { font-size: 32px !important; line-height: 1.1 !important; }
    .cn-pad { padding-left: 20px !important; padding-right: 20px !important; }
  }
</style>
</head>
<body style="margin:0;padding:0;background:${C.page};">
<div style="display:none;max-height:0;overflow:hidden;opacity:0;color:${C.page};">${preheader}</div>
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="background:${C.page};">
<tr><td align="center" style="padding:24px 12px;">
  <table role="presentation" width="600" cellpadding="0" cellspacing="0" border="0" style="width:100%;max-width:600px;background:#FFFFFF;border-radius:18px;overflow:hidden;">
    <tr><td bgcolor="${C.moringa}" style="${solid(C.moringa)}padding:22px 32px;" class="cn-pad">
      <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0"><tr>
        <td align="left" valign="middle"><a href="${SITE_URL}" target="_blank"><img src="${LOGO_URL}" width="146" height="32" alt="ChopNow" style="display:block;border:0;height:32px;width:146px;"></a></td>
        <td align="right" valign="middle" style="font-family:${F_MONO};font-size:11px;font-weight:700;letter-spacing:1.5px;text-transform:uppercase;color:${C.yellow};">${tag ? esc(tag) : ''}</td>
      </tr></table>
    </td></tr>
    <tr><td align="center" style="background:${heroBg};padding:40px 32px 40px;" class="cn-pad">
      <table role="presentation" align="center" cellpadding="0" cellspacing="0" border="0" style="margin:0 auto 20px;"><tr><td width="76" height="76" align="center" valign="middle" bgcolor="${C.moringa}" style="width:76px;height:76px;border-radius:38px;${solid(C.moringa)}text-align:center;"><img src="${MARK_URL}" width="40" height="41" alt="ChopNow" style="display:block;margin:0 auto;border:0;width:40px;height:41px;"></td></tr></table>
      ${eyebrowText ? eyebrow(eyebrowText, eyebrowColor) : ''}
      <h1 class="cn-h1" style="margin:0;font-family:${F_HEAD};font-size:42px;line-height:1.08;font-weight:400;text-transform:uppercase;color:${C.moringa};">${esc(headline)}</h1>
      ${lead ? `<p style="margin:16px auto 0;max-width:440px;font-family:${F_BODY};font-size:16px;line-height:1.6;color:${C.moringa};">${esc(lead)}</p>` : ''}
    </td></tr>
    <tr><td style="padding:32px;" class="cn-pad">
      ${content}
      ${signoff ? `<p style="margin:8px 0 0;font-family:${F_BODY};font-size:14px;line-height:1.6;color:${C.muted};">With thanks,<br><strong style="color:${C.moringa};">The ChopNow team</strong></p>` : ''}
    </td></tr>
    <tr><td align="center" bgcolor="${C.deep}" style="${solid(C.deep)}padding:32px;" class="cn-pad">
      <a href="${SITE_URL}" target="_blank"><img src="${LOGO_URL}" width="146" height="32" alt="ChopNow" style="display:block;margin:0 auto 16px;border:0;height:32px;width:146px;"></a>
      <div style="font-family:${F_BODY};font-size:13px;font-weight:600;line-height:2;">
        <a href="${SITE_URL}/faq" target="_blank" style="color:#FFFFFF;text-decoration:none;">Help centre</a>
        <span style="color:#7FA394;">&nbsp;&middot;&nbsp;</span>
        <a href="${SITE_URL}/privacy-policy" target="_blank" style="color:#FFFFFF;text-decoration:none;">Privacy</a>
        <span style="color:#7FA394;">&nbsp;&middot;&nbsp;</span>
        <a href="${SITE_URL}/terms-of-service" target="_blank" style="color:#FFFFFF;text-decoration:none;">Terms</a>
        <span style="color:#7FA394;">&nbsp;&middot;&nbsp;</span>
        <a href="${SITE_URL}/contact-us" target="_blank" style="color:#FFFFFF;text-decoration:none;">Contact us</a>
      </div>
      <div style="font-family:${F_BODY};font-size:12px;color:#A9C2B7;margin-top:10px;">ChopNow &middot; Kigali, Rwanda</div>
      <div style="border-top:1px solid #1D4A3B;margin-top:20px;padding-top:16px;font-family:${F_BODY};font-size:12px;line-height:1.5;color:#A9C2B7;">${esc(footerReason)}</div>
    </td></tr>
  </table>
</td></tr>
</table>
</body>
</html>`;
};

/* ── helpers shared by several emails ── */

const money = (order, amount) =>
  `${order.pricing?.currency || 'RWF'} ${(amount ?? 0).toLocaleString()}`;

const humanize = (value) => {
  const s = String(value ?? '').replace(/_/g, ' ');
  return s.charAt(0).toUpperCase() + s.slice(1);
};

const formatAddress = (address) => {
  if (!address) return '';
  if (typeof address === 'string') return address;
  return Object.values(address)
    .filter((v) => typeof v === 'string' && v.trim())
    .join(', ');
};

const mapLinks = (business) => {
  const coords = business && typeof business === 'object' && business.location?.coordinates;
  if (!coords || coords.length !== 2 || coords[0] === 0 || coords[1] === 0) return null;
  return {
    google: `https://www.google.com/maps/dir/?api=1&destination=${coords[1]},${coords[0]}`,
    apple: `http://maps.apple.com/?daddr=${coords[1]},${coords[0]}`,
    waze: `https://waze.com/ul?ll=${coords[1]},${coords[0]}&navigate=yes`,
  };
};

const qrImage = (code) =>
  `<div style="background:#FFFFFF;border-radius:14px;display:inline-block;padding:10px;margin:0 0 8px;"><img src="https://api.qrserver.com/v1/create-qr-code/?size=150x150&data=${encodeURIComponent(code)}" width="150" height="150" alt="Pickup QR code" style="display:block;border:0;"></div>`;

/** Pickup code panel: tiles + QR. */
const pickupCodePanel = (code, note) =>
  panel(
    `${eyebrow('Your pickup code')}${codeTiles(code)}${qrImage(code)}<div style="font-family:${F_BODY};font-size:13px;color:${C.muted};">${esc(note)}</div>`
  );

/** Where to collect: shop, address, time, directions. */
const pickupLocation = (order, title) => {
  const hasVendor = order.business && typeof order.business === 'object';
  const vendorName = hasVendor ? order.business.name : 'Vendor';
  const address = hasVendor ? formatAddress(order.business.address) : '';
  const links = mapLinks(order.business);
  const lines = [
    `<div style="font-weight:700;color:${C.moringa};margin:0 0 6px;">${esc(title)}</div>`,
    `<div><strong>${esc(vendorName)}</strong></div>`,
    address ? `<div>${esc(address)}</div>` : '',
    order.pickupDetails?.pickupTime
      ? `<div>Pickup time: ${esc(order.pickupDetails.pickupTime)}</div>`
      : '',
    links
      ? `<div style="margin-top:14px;">${ghostButton(links.google, 'Google Maps')}${ghostButton(links.apple, 'Apple Maps')}${ghostButton(links.waze, 'Waze')}</div>`
      : '',
  ].join('');
  return notice('', lines, 'info');
};

/** One-time-code body, used by all four code emails. */
const securityCodeContent = ({ name, intro, code, minutes, ignore, warnTone = false }) =>
  `${greet(name)}${p(intro)}${panel(
    `${eyebrow('Your 6-digit code')}${codeTiles(code)}<div style="font-family:${F_BODY};font-size:13px;color:${C.muted};">The code expires in ${minutes} minutes.</div>`
  )}${notice(
    '',
    'ChopNow will never ask for this code or your MoMo PIN by phone or WhatsApp.',
    warnTone ? 'warn' : 'info'
  )}${small(ignore)}`;

/**
 * Send email verification
 */
const sendVerificationEmail = async (email, name, verificationToken) => {
  const verificationUrl = `${APP_URL}/verify-email?token=${verificationToken}`;

  const content = `
    ${greet(name)}
    ${p('Thank you for signing up. Please verify your email address to finish creating your account.')}
    ${button(verificationUrl, 'Verify my email')}
    ${linkFallback(verificationUrl)}
    ${small('This link will expire in 24 hours.')}
    ${small("If you didn't create an account, you can safely ignore this email.")}
  `;

  return sendEmail(
    email,
    'Verify your ChopNow account',
    emailTemplate('Confirm your email', content, {
      tone: 'yellow',
      eyebrow: 'One last step',
      lead: 'Welcome to ChopNow. Confirm your email to start rescuing good food.',
      tag: 'Welcome',
    })
  );
};

/**
 * Send password reset email
 */
const sendPasswordResetEmail = async (email, name, resetToken) => {
  const resetUrl = `${APP_URL}/reset-password?token=${resetToken}`;

  const content = `
    ${greet(name)}
    ${p('We received a request to reset your password. Tap the button below to choose a new one.')}
    ${button(resetUrl, 'Reset my password')}
    ${linkFallback(resetUrl)}
    ${small('This link will expire in 1 hour.')}
    ${small("If you didn't ask for this, you can ignore this email. Your password will stay the same.")}
  `;

  return sendEmail(
    email,
    'Reset your ChopNow password',
    emailTemplate('Reset your password', content, {
      eyebrow: 'Password reset',
      lead: 'Use the button below to set a new password.',
      tag: 'Security',
    })
  );
};

/**
 * Send OTP for password reset
 */
const sendPasswordResetOTPEmail = async (email, name, otpCode) => {
  const content = securityCodeContent({
    name,
    intro: 'We received a request to reset your password. Use this code to continue.',
    code: otpCode,
    minutes: 15,
    ignore: "Didn't ask for this? Your account is still safe. You can ignore this email.",
  });

  return sendEmail(
    email,
    'Reset your ChopNow password - Verification Code',
    emailTemplate('Here is your code', content, {
      eyebrow: 'Reset your password',
      lead: 'Enter this code in ChopNow to set a new password.',
      tag: 'Security',
    })
  );
};

/**
 * Send OTP for email login
 */
const sendOTPEmail = async (email, name, otpCode) => {
  const content = securityCodeContent({
    name,
    intro: 'Use this code to sign in to your ChopNow account.',
    code: otpCode,
    minutes: 10,
    ignore:
      "Didn't request this code? You can ignore this email, or contact us if it keeps happening.",
  });

  return sendEmail(
    email,
    'Your ChopNow login code',
    emailTemplate('Your login code', content, {
      eyebrow: 'Sign in',
      lead: 'Enter this code in ChopNow to sign in.',
      tag: 'Security',
    })
  );
};

/**
 * Send OTP for password change verification
 */
const sendPasswordChangeOTP = async (email, name, otpCode) => {
  const content = securityCodeContent({
    name,
    intro: 'You asked to change your password. Use this code to confirm it is you.',
    code: otpCode,
    minutes: 10,
    ignore:
      "Important: if you didn't ask to change your password, please secure your account right away.",
  });

  return sendEmail(
    email,
    'Password Change Verification - ChopNow',
    emailTemplate('Confirm your password change', content, {
      eyebrow: 'Password change',
      lead: 'Enter this code in ChopNow to continue.',
      tag: 'Security',
    })
  );
};

/**
 * Send OTP for sensitive information change (vendor)
 */
const sendSensitiveChangeOTP = async (email, name, otpCode, changeType) => {
  const content = securityCodeContent({
    name,
    intro: `You asked to update your ${esc(changeType)}. Use this code to confirm it is you.`,
    code: otpCode,
    minutes: 10,
    ignore: `Important: if you didn't make this request, please contact us at ${SUPPORT_EMAIL} right away.`,
  });

  return sendEmail(
    email,
    `Verify ${changeType} Update - ChopNow`,
    emailTemplate('Security check', content, {
      eyebrow: `Update your ${changeType}`,
      lead: 'Enter this code in ChopNow to confirm the change.',
      tag: 'Security',
    })
  );
};

/**
 * Send order confirmation email
 */
const sendOrderConfirmationEmail = async (email, name, order) => {
  const isPickup = order.fulfillmentType === 'pickup';
  const code = order.pickupDetails?.pickupCode;
  const shop = order.business && typeof order.business === 'object' ? order.business.name : '';

  const content = `
    ${greet(name)}
    ${p('Your order is confirmed. Here are the details.')}
    ${isPickup && code ? pickupCodePanel(code, 'Show this at the counter to collect your food.') : ''}
    ${detailsCard(
      [
        ['Order number', order.orderNumber],
        ['Collection', humanize(order.fulfillmentType)],
        ['Status', humanize(order.status)],
        ['Total', money(order, order.pricing?.total)],
      ],
      { totalRow: true }
    )}
    ${isPickup ? pickupLocation(order, 'Store pickup details') : ''}
    ${button(`${APP_URL}/my-orders`, 'View my order')}
  `;

  return sendEmail(
    email,
    `Order Confirmed - #${order.orderNumber}`,
    emailTemplate('Your order is placed', content, {
      tone: 'yellow',
      eyebrow: isPickup ? 'Pickup order' : 'Delivery order',
      lead: shop ? `${shop} has your order.` : 'The shop has your order.',
      tag: `Order ${order.orderNumber}`,
    })
  );
};

/**
 * Send order status update email
 */
const sendOrderStatusUpdateEmail = async (email, name, order, status) => {
  const statusMessages = {
    confirmed: 'Your order has been confirmed by the vendor.',
    ready_for_pickup: 'Your order is ready for pickup!',
    out_for_delivery: 'Your order is on the way!',
    completed: 'Your order has been completed. Thank you!',
    cancelled: 'Your order has been cancelled.',
  };
  const message = statusMessages[status] || 'Your order status has been updated.';

  const content = `
    ${greet(name)}
    ${p(esc(message))}
    ${detailsCard([
      ['Order number', order.orderNumber],
      ['New status', humanize(status)],
    ])}
    ${button(`${APP_URL}/my-orders`, 'View my order')}
  `;

  return sendEmail(
    email,
    `Order Update - #${order.orderNumber}`,
    emailTemplate('Order update', content, {
      tone: status === 'cancelled' ? 'cream' : 'yellow',
      eyebrow: humanize(status),
      lead: message,
      tag: `Order ${order.orderNumber}`,
    })
  );
};

/**
 * Send vendor order notification
 */
const sendVendorOrderNotification = async (email, businessName, order) => {
  const content = `
    ${greet(businessName)}
    ${p('You have received a new order. Please review and confirm it.')}
    ${detailsCard(
      [
        ['Order number', order.orderNumber],
        ['Status', humanize(order.status)],
        ['Total', money(order, order.pricing?.subtotal ?? order.pricing?.total)],
      ],
      { totalRow: true }
    )}
    ${button(`${APP_URL}/dashboard`, 'Open my dashboard')}
  `;

  return sendEmail(
    email,
    `New Order - #${order.orderNumber}`,
    emailTemplate('New order received', content, {
      tone: 'yellow',
      eyebrow: 'New order',
      lead: 'A customer is waiting for you to accept their order.',
      tag: `Order ${order.orderNumber}`,
      reason: 'You are getting this email because you manage a shop on ChopNow.',
    })
  );
};

/**
 * Nudge a vendor about a paid order nobody has accepted yet.
 */
const sendVendorOrderReminderEmail = async (email, businessName, order, hoursLeft) => {
  const content = `
    ${greet(businessName)}
    ${p('A customer has paid for an order that is still waiting for you to accept it.')}
    ${detailsCard(
      [
        ['Order number', order.orderNumber],
        ['Total', money(order, order.pricing?.subtotal ?? order.pricing?.total)],
      ],
      { totalRow: true }
    )}
    ${notice(
      'Accept it soon',
      `Please accept it, or cancel it if you cannot fulfil it, in your dashboard. If it is not accepted within about ${esc(hoursLeft)} hours it will be cancelled automatically and the customer refunded.`,
      'warn'
    )}
    ${button(`${APP_URL}/dashboard`, 'Open my dashboard')}
  `;

  return sendEmail(
    email,
    `Action needed: order #${order.orderNumber} is waiting`,
    emailTemplate('A paid order is waiting', content, {
      tone: 'yellow',
      eyebrow: 'Action needed',
      lead: 'Accept this order before the time runs out.',
      tag: `Order ${order.orderNumber}`,
      reason: 'You are getting this email because you manage a shop on ChopNow.',
    })
  );
};

/**
 * Send admin notification (vendor approval, etc.)
 */
const sendAdminNotification = async (email, name, subject, message) => {
  const content = `
    ${greet(name)}
    ${p(esc(message).replace(/\n/g, '<br>'))}
  `;

  return sendEmail(
    email,
    subject || 'ChopNow Admin Notification',
    emailTemplate(subject || 'Notification', content, { eyebrow: 'From ChopNow' })
  );
};

/**
 * Send password changed confirmation
 */
const sendPasswordChangedConfirmation = async (email, name) => {
  const content = `
    ${greet(name)}
    ${p('Your password has been changed. You can now sign in with the new one.')}
    ${notice(
      "Wasn't you?",
      `Reset your password right away and contact us at <a href="mailto:${SUPPORT_EMAIL}" style="color:${C.moringa};font-weight:700;">${SUPPORT_EMAIL}</a>.`,
      'danger'
    )}
  `;

  return sendEmail(
    email,
    'Password Changed - ChopNow',
    emailTemplate('Password changed', content, {
      eyebrow: 'Security',
      lead: 'Your ChopNow password was just changed.',
      tag: 'Security',
    })
  );
};

/**
 * Send order ready for pickup email with pickup code
 */
const sendOrderReadyForPickupEmail = async (email, name, order) => {
  const code = order.pickupDetails?.pickupCode || 'N/A';

  const content = `
    ${greet(name)}
    ${p('Great news, your order is ready to collect.')}
    ${pickupCodePanel(code, 'Show the QR code or these characters to the shop.')}
    ${detailsCard([['Order number', order.orderNumber]])}
    ${pickupLocation(order, 'Where to collect')}
    ${small('Please collect your order soon so it stays fresh.')}
    ${button(`${APP_URL}/my-orders`, 'View my order')}
  `;

  return sendEmail(
    email,
    `Your Order is Ready for Pickup - #${order.orderNumber}`,
    emailTemplate('Your order is ready', content, {
      tone: 'yellow',
      eyebrow: 'Ready for pickup',
      lead: 'Head to the shop and show your pickup code.',
      tag: `Order ${order.orderNumber}`,
    })
  );
};

/**
 * Send order out for delivery email
 */
const sendOrderOutForDeliveryEmail = async (email, name, order) => {
  const addr = order.deliveryDetails?.address;
  const addressText = addr ? [addr.street, addr.city].filter(Boolean).join(', ') : '';

  const content = `
    ${greet(name)}
    ${p('Your order is on its way. Please be ready to receive it.')}
    ${detailsCard(
      [
        ['Order number', order.orderNumber],
        addressText ? ['Delivering to', addressText] : null,
        ['Total', money(order, order.pricing?.total)],
      ],
      { totalRow: true }
    )}
    ${button(`${APP_URL}/my-orders`, 'View my order')}
  `;

  return sendEmail(
    email,
    `Your Order is On The Way - #${order.orderNumber}`,
    emailTemplate('Your order is on the way', content, {
      tone: 'yellow',
      eyebrow: 'Out for delivery',
      lead: 'Your rider is heading to you now.',
      tag: `Order ${order.orderNumber}`,
    })
  );
};

/**
 * Send order cancelled email to customer
 */
const sendOrderCancelledEmail = async (email, name, order, reason = '') => {
  const content = `
    ${greet(name)}
    ${p("We're sorry, your order has been cancelled.")}
    ${detailsCard(
      [
        ['Order number', order.orderNumber],
        reason ? ['Reason', reason] : null,
        ['Total', money(order, order.pricing?.total)],
      ],
      { totalRow: true }
    )}
    ${notice('Refunds', 'If you were charged, a refund will be processed within 3-5 business days.')}
    ${small('We apologise for the inconvenience. There is plenty more good food waiting for you.')}
    ${button(SITE_URL, 'Find more food')}
  `;

  return sendEmail(
    email,
    `Order Cancelled - #${order.orderNumber}`,
    emailTemplate('Your order was cancelled', content, {
      eyebrow: 'Order cancelled',
      lead: 'This order will not go ahead.',
      tag: `Order ${order.orderNumber}`,
    })
  );
};

/**
 * Send order cancelled notification to vendor
 */
const sendVendorOrderCancelledEmail = async (email, businessName, order, customerName) => {
  const content = `
    ${greet(businessName)}
    ${p('An order has been cancelled.')}
    ${detailsCard(
      [
        ['Order number', order.orderNumber],
        ['Customer', customerName],
        ['Total', money(order, order.pricing?.subtotal ?? order.pricing?.total)],
      ],
      { totalRow: true }
    )}
    ${small('Please update your inventory if needed.')}
  `;

  return sendEmail(
    email,
    `Order Cancelled - #${order.orderNumber}`,
    emailTemplate('Order cancelled', content, {
      eyebrow: 'Order cancelled',
      lead: 'A customer order for your shop was cancelled.',
      tag: `Order ${order.orderNumber}`,
      reason: 'You are getting this email because you manage a shop on ChopNow.',
    })
  );
};

/**
 * Send order completed/delivered email
 */
const sendOrderCompletedEmail = async (email, name, order) => {
  const content = `
    ${greet(name)}
    ${p('Your order is complete. Thank you for helping cut food waste!')}
    ${detailsCard(
      [
        ['Order number', order.orderNumber],
        ['Total', money(order, order.pricing?.total)],
      ],
      { totalRow: true }
    )}
    ${panel(
      `<div style="font-family:${F_HEAD};font-size:22px;text-transform:uppercase;color:${C.moringa};">You just saved good food from the bin.</div>`
    )}
    ${small("We'd love to hear how it went. A quick review helps the shop and other customers.")}
    ${button(`${APP_URL}/my-orders`, 'Rate my order')}
  `;

  return sendEmail(
    email,
    `Order Completed - #${order.orderNumber}`,
    emailTemplate('Order complete', content, {
      tone: 'yellow',
      eyebrow: 'Enjoy your food',
      lead: 'Thank you for choosing surplus food.',
      tag: `Order ${order.orderNumber}`,
    })
  );
};

/**
 * Tell a customer their refund has been sent back to their mobile money number
 */
const sendRefundCompletedEmail = async (email, name, order, amount) => {
  const content = `
    ${greet(name)}
    ${p('Your refund has been sent back to the mobile money number you paid from.')}
    ${detailsCard(
      [
        ['Order number', order.orderNumber],
        ['Refunded', money(order, amount)],
      ],
      { totalRow: true }
    )}
    ${small('It can take a few minutes to show in your mobile money balance. If it has not arrived after a day, reply to this email or use the Contact page.')}
  `;

  return sendEmail(
    email,
    `Refund Sent - #${order.orderNumber}`,
    emailTemplate('Your refund has been sent', content, {
      tone: 'yellow',
      eyebrow: 'Refund',
      lead: 'The money is on its way back to you.',
      tag: `Order ${order.orderNumber}`,
    }),
    { replyTo: REPLY_TO() }
  );
};

const COMPLAINT_TYPE_LABELS = {
  refund: 'Refund request',
  missing_item: 'Missing items',
  vendor_unresponsive: 'Shop did not respond',
  delivery_issue: 'Delivery problem',
  poor_quality: 'Food quality',
  other: 'Other problem',
};

/**
 * Give a shop a copy of a complaint the moment a customer files it, so they hear it from
 * us first and can see which order and which customer it is about.
 */
const sendVendorComplaintOpenedEmail = async (
  email,
  businessName,
  { order, dispute, customerName }
) => {
  const photos = Array.isArray(dispute.evidence) ? dispute.evidence.length : 0;
  const content = `
    ${greet(businessName)}
    ${p('A customer has reported a problem with an order from your shop. Nothing has been decided yet and no money has been taken from you. Our team will review it and email you the outcome.')}
    ${detailsCard([
      dispute.ticketNumber ? ['Reference', dispute.ticketNumber] : null,
      ['Order number', order.orderNumber],
      ['Customer', customerName],
      ['Order total', money(order, order.pricing?.total)],
      ['Problem', COMPLAINT_TYPE_LABELS[dispute.type] || humanize(dispute.type)],
      photos ? ['Photos attached', String(photos)] : null,
    ])}
    ${notice('What the customer wrote', `<em>${esc(dispute.description)}</em>`)}
    ${small('If you have your side of the story (for example the food was handed over fine), reply to this email with the reference above and our team will add it to the case.')}
    ${button(`${APP_URL}/dashboard`, 'Open my dashboard')}
  `;

  return sendEmail(
    email,
    `A customer reported a problem - order #${order.orderNumber}`,
    emailTemplate('A customer reported a problem', content, {
      eyebrow: 'Complaint received',
      lead: 'Here is a copy of the report, for your records.',
      tag: dispute.ticketNumber || `Order ${order.orderNumber}`,
      reason: 'You are getting this email because you manage a shop on ChopNow.',
    }),
    { replyTo: REPLY_TO() }
  );
};

/**
 * Tell a shop exactly how a complaint was settled, in full: what was decided, who made it,
 * why, and, when money comes out of their balance, how much and how it was worked out.
 */
const sendVendorComplaintResolvedEmail = async (
  email,
  businessName,
  {
    order,
    dispute,
    customerName,
    refundAmount = 0,
    fundedBy,
    vendorDeduction = 0,
    balanceAfter,
    orderCompleted,
  }
) => {
  const action = dispute.resolution?.action;
  const isRefund = action === 'full_refund' || action === 'partial_refund';
  const vendorPays = isRefund && fundedBy === 'vendor' && vendorDeduction > 0;
  const comment = dispute.resolution?.comment;

  const outcome = isRefund
    ? `The customer was refunded ${money(order, refundAmount)}${action === 'full_refund' ? ' (the full order)' : ' (a partial refund)'}.`
    : action === 'replacement'
      ? 'The customer was offered a replacement.'
      : 'Our team reviewed the report and closed it without a refund.';

  let money_block;
  if (vendorPays) {
    const share = `${money(order, refundAmount)} refunded x ${money(order, order.pricing?.vendorAmount)} your share of the order / ${money(order, order.pricing?.total)} order total = ${money(order, vendorDeduction)}`;
    money_block = `
      ${notice(
        `${money(order, vendorDeduction)} was taken from your earnings`,
        `Our team decided this refund was the shop's responsibility, so your share of it comes out of what you earned on this order. How it was worked out: ${esc(share)}.${
          orderCompleted
            ? `${
                balanceAfter === undefined || balanceAfter === null
                  ? ''
                  : ` Your balance after this is ${esc(money(order, balanceAfter))}.`
              } It appears in your payout history as "Refund on order ${esc(order.orderNumber)}".`
            : ' The order was not finished yet, so your earnings from it will simply be that much lower.'
        }`,
        'warn'
      )}`;
  } else if (isRefund) {
    money_block = notice(
      'Nothing was taken from you',
      'ChopNow covered this refund. Your earnings from this order are unchanged.'
    );
  } else {
    money_block = notice(
      'Nothing was taken from you',
      'No money was refunded and your balance is unchanged.'
    );
  }

  const content = `
    ${greet(businessName)}
    ${p(`The report about order #${esc(order.orderNumber)} has been resolved. ${esc(outcome)}`)}
    ${detailsCard([
      dispute.ticketNumber ? ['Reference', dispute.ticketNumber] : null,
      ['Order number', order.orderNumber],
      ['Customer', customerName],
      ['Order total', money(order, order.pricing?.total)],
      isRefund ? ['Refunded to customer', money(order, refundAmount)] : null,
      ['Charged to your shop', vendorPays ? money(order, vendorDeduction) : money(order, 0)],
    ])}
    ${money_block}
    ${comment ? notice('Reason from the ChopNow team', esc(comment)) : ''}
    ${notice('What the customer reported', `<em>${esc(dispute.description)}</em>`)}
    ${small('If you think this decision is wrong, reply to this email with the reference above and our team will look again.')}
    ${button(`${APP_URL}/dashboard`, 'See it in my dashboard')}
  `;

  return sendEmail(
    email,
    `Report resolved - order #${order.orderNumber}${vendorPays ? ` - ${money(order, vendorDeduction)} deducted` : ''}`,
    emailTemplate('A report about your shop was resolved', content, {
      tone: vendorPays ? 'cream' : 'yellow',
      eyebrow: 'Complaint resolved',
      lead: vendorPays
        ? 'Here is exactly what was decided and why.'
        : 'Here is how it was settled.',
      tag: dispute.ticketNumber || `Order ${order.orderNumber}`,
      reason: 'You are getting this email because you manage a shop on ChopNow.',
    })
  );
};

/**
 * Send business verification approved email
 */
const sendBusinessApprovedEmail = async (email, businessName, ownerName, adminMessage = '') => {
  const dashboardUrl = `${APP_URL}/dashboard`;

  const content = `
    ${greet(ownerName)}
    ${p(`Congratulations! <strong>${esc(businessName)}</strong> has been verified and approved on ChopNow.`)}
    ${adminMessage ? notice('Message from the ChopNow team', esc(adminMessage)) : ''}
    ${sectionTitle("What's next")}
    ${bulletList([
      'Open your dashboard to manage your shop',
      'Add your first food listings to start selling',
      'Set your opening hours and delivery options',
      'Start saving food and earning money',
    ])}
    ${button(dashboardUrl, 'Go to my dashboard')}
    ${small('Thank you for joining ChopNow in our mission to cut food waste.')}
  `;

  return sendEmail(
    email,
    `Congratulations! ${businessName} is Now Approved on ChopNow`,
    emailTemplate('Your shop is approved', content, {
      tone: 'yellow',
      eyebrow: 'Welcome aboard',
      lead: `${businessName} can now sell on ChopNow.`,
      tag: 'Approved',
      reason: 'You are getting this email because you registered a shop on ChopNow.',
    })
  );
};

/**
 * Send business verification rejected email
 */
const sendBusinessRejectedEmail = async (email, businessName, ownerName, reason = '') => {
  const content = `
    ${greet(ownerName)}
    ${p(`We have reviewed your verification application for <strong>${esc(businessName)}</strong>. Unfortunately we could not approve it this time.`)}
    ${reason ? notice('Reason', esc(reason), 'danger') : ''}
    ${sectionTitle('What you can do')}
    ${bulletList([
      'Read the reason above',
      'Update your shop details or documents',
      'Submit your application again',
      'Contact us if you have questions',
    ])}
    ${small(`If you think this was a mistake, write to us at <a href="mailto:${SUPPORT_EMAIL}" style="color:${C.moringa};font-weight:700;">${SUPPORT_EMAIL}</a>.`)}
  `;

  return sendEmail(
    email,
    `Business Verification Update - ${businessName}`,
    emailTemplate('Verification update', content, {
      eyebrow: 'Application not approved',
      lead: `We could not approve ${businessName} yet.`,
      tag: 'Verification',
      reason: 'You are getting this email because you registered a shop on ChopNow.',
    })
  );
};

/**
 * Send business more info requested email
 */
const sendBusinessInfoRequestedEmail = async (email, businessName, ownerName, message = '') => {
  const dashboardUrl = `${APP_URL}/dashboard`;

  const content = `
    ${greet(ownerName)}
    ${p(`We are reviewing your verification application for <strong>${esc(businessName)}</strong>. To finish, we need a little more information from you.`)}
    ${message ? notice('What we need', esc(message), 'warn') : ''}
    ${button(dashboardUrl, 'Update my application')}
    ${small('Please send it as soon as you can so we can complete your verification.')}
  `;

  return sendEmail(
    email,
    `Action Required: Additional Information Needed - ${businessName}`,
    emailTemplate('We need a bit more information', content, {
      eyebrow: 'Action needed',
      lead: `Your application for ${businessName} is almost there.`,
      tag: 'Verification',
      reason: 'You are getting this email because you registered a shop on ChopNow.',
    })
  );
};

/**
 * Send business rescinded (approval revoked) email
 */
const sendBusinessRescindedEmail = async (email, businessName, ownerName, reason = '') => {
  const dashboardUrl = `${APP_URL}/dashboard`;

  const content = `
    ${greet(ownerName)}
    ${p(`The verification for <strong>${esc(businessName)}</strong> has been withdrawn and your shop is back in review.`)}
    ${reason ? notice('Reason', esc(reason), 'warn') : ''}
    ${sectionTitle('What this means')}
    ${bulletList([
      'Your shop is on hold for now',
      'Your listings are not visible to customers',
      'You may need to update your shop details or documents',
      'Once that is done you can ask for verification again',
    ])}
    ${button(dashboardUrl, 'Review my account')}
    ${small(`Questions about this decision? Write to us at <a href="mailto:${SUPPORT_EMAIL}" style="color:${C.moringa};font-weight:700;">${SUPPORT_EMAIL}</a>.`)}
  `;

  return sendEmail(
    email,
    `Important: Business Verification Status Update - ${businessName}`,
    emailTemplate('Verification status update', content, {
      eyebrow: 'Account on hold',
      lead: `${businessName} is back in review.`,
      tag: 'Verification',
      reason: 'You are getting this email because you registered a shop on ChopNow.',
    })
  );
};

/**
 * Tell the team a refund is waiting to be paid back by hand. Refunds are not automatic: until
 * someone sends the money and marks it done, the customer is waiting.
 */
const sendOpsRefundQueuedEmail = async (
  inbox,
  { orderNumber, amount, currency, payerPhone, reason }
) => {
  const content = `
    ${p('A refund was queued and needs to be paid back to the customer by hand.')}
    ${detailsCard([
      ['Order number', orderNumber],
      ['Amount', `${currency || 'RWF'} ${(amount ?? 0).toLocaleString()}`],
      payerPhone ? ['Pay back to', `+${String(payerPhone).replace(/^\+/, '')}`] : null,
      reason ? ['Reason', reason] : null,
    ])}
    ${p('Open the admin dashboard, go to Problems, then Refunds, send the money from the mobile money account, and mark the refund as sent. The customer is told automatically.')}
    ${button(`${APP_URL}/admin`, 'Open admin')}
  `;
  return sendEmail(
    inbox,
    `Refund to pay: ${currency || 'RWF'} ${(amount ?? 0).toLocaleString()} - order #${orderNumber}`,
    emailTemplate('A refund is waiting', content, {
      eyebrow: 'Action needed',
      tag: `Order ${orderNumber}`,
      reason: 'Internal notice for the ChopNow team.',
      signoff: false,
    })
  );
};

/**
 * Tell the team a paid delivery order could not get a rider. The customer has paid and is waiting,
 * and only the shop saw the error.
 */
const sendOpsCourierFailedEmail = async (
  inbox,
  { orderNumber, shopName, shopPhone, recipientPhone, address, code, uncertain }
) => {
  const content = `
    ${p(
      uncertain
        ? 'The courier did not answer in time for a paid delivery order, so a rider may or may not be on the way.'
        : 'A paid delivery order could not get a rider. The customer has paid and is waiting.'
    )}
    ${detailsCard([
      ['Order number', orderNumber],
      ['Shop', shopName],
      shopPhone ? ['Shop phone', shopPhone] : null,
      address ? ['Deliver to', address] : null,
      recipientPhone ? ['Customer phone', recipientPhone] : null,
      ['Courier said', code],
    ])}
    ${p(
      uncertain
        ? 'Ask Moving Man whether they have this order number before anyone cancels it. The shop can tap Send out for delivery again: the same order is never booked twice.'
        : 'Ask Moving Man what is wrong, then have the shop tap Send out for delivery again. If no rider can come, cancel the order so the customer gets their money back.'
    )}
    ${button(`${APP_URL}/admin`, 'Open admin')}
  `;
  return sendEmail(
    inbox,
    `${uncertain ? 'Check the rider' : 'No rider'} for paid order #${orderNumber}`,
    emailTemplate(uncertain ? 'Is a rider coming?' : 'No rider for a paid order', content, {
      eyebrow: 'Action needed',
      tag: `Order ${orderNumber}`,
      reason: 'Internal notice for the ChopNow team.',
      signoff: false,
    })
  );
};

/**
 * A message typed into the public Contact page, delivered to the support inbox.
 * Replying to the email answers the sender directly.
 */
const sendContactMessage = async (
  inbox,
  { name, email, message, subject, orderNumber, reference }
) => {
  const content = `
    ${detailsCard([
      ['From', `${name} <${email}>`],
      reference ? ['Reference', reference] : null,
      subject ? ['Topic', subject] : null,
      orderNumber ? ['Order number', orderNumber] : null,
    ])}
    <div style="background:${C.fufuDim};border-radius:14px;padding:20px;margin:0 0 20px;white-space:pre-wrap;font-family:${F_BODY};font-size:15px;line-height:1.6;color:${C.char};">${esc(message)}</div>
    ${small('Sent from the ChopNow Contact page. Reply to this email to answer them.')}
  `;
  return sendEmail(
    inbox,
    `ChopNow contact${reference ? ` ${reference}` : ''}: ${String(name).slice(0, 60)}`,
    emailTemplate('New message', content, {
      eyebrow: 'Contact page',
      tag: 'Inbox',
      reason: 'Internal notice from the ChopNow website.',
      signoff: false,
    }),
    { replyTo: email }
  );
};

/**
 * A vendor's "I'd like to sell on ChopNow" form from the public /vendors page.
 * Replying to the email answers the vendor directly.
 */
const sendVendorInterest = async (
  inbox,
  { businessName, contactName, phone, email, location, foodType, message }
) => {
  const content = `
    ${detailsCard([
      ['Business', businessName || '-'],
      ['Contact person', contactName || '-'],
      ['Phone', phone || '-'],
      ['Email', email || '-'],
      ['Location', location || '-'],
      ['Type of food', foodType || '-'],
    ])}
    ${
      message
        ? `<div style="background:${C.fufuDim};border-radius:14px;padding:20px;margin:0 0 20px;white-space:pre-wrap;font-family:${F_BODY};font-size:15px;line-height:1.6;color:${C.char};">${esc(message)}</div>`
        : ''
    }
    ${small('Sent from the ChopNow vendor sign-up form. Reply to this email to answer them.')}
  `;
  return sendEmail(
    inbox,
    `New vendor interest: ${String(businessName).slice(0, 60)}`,
    emailTemplate('A vendor wants to join', content, {
      tone: 'yellow',
      eyebrow: 'Vendor sign-up form',
      tag: 'Inbox',
      reason: 'Internal notice from the ChopNow website.',
      signoff: false,
    }),
    { replyTo: email }
  );
};

module.exports = {
  sendRefundCompletedEmail,
  sendVendorComplaintOpenedEmail,
  sendVendorComplaintResolvedEmail,
  sendOpsRefundQueuedEmail,
  sendOpsCourierFailedEmail,
  sendVendorInterest,
  sendVendorOrderReminderEmail,
  sendContactMessage,
  sendVerificationEmail,
  sendPasswordResetEmail,
  sendPasswordResetOTPEmail,
  sendOTPEmail,
  sendPasswordChangeOTP,
  sendSensitiveChangeOTP,
  sendOrderConfirmationEmail,
  sendOrderStatusUpdateEmail,
  sendVendorOrderNotification,
  sendAdminNotification,
  sendPasswordChangedConfirmation,
  sendOrderReadyForPickupEmail,
  sendOrderOutForDeliveryEmail,
  sendOrderCancelledEmail,
  sendVendorOrderCancelledEmail,
  sendOrderCompletedEmail,
  sendBusinessApprovedEmail,
  sendBusinessRejectedEmail,
  sendBusinessInfoRequestedEmail,
  sendBusinessRescindedEmail,
  // exposed so the layout can be previewed and tested
  emailTemplate,
};
