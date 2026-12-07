const Bowser = require('bowser');

/**
 * What kind of device and browser a website visitor uses, and roughly where they are.
 *
 * Descriptive only (shown on the admin Live View), never used for security.
 * - Country: the two-letter code a proxy in front of us adds (Vercel for /api calls,
 *   Cloudflare in front of Render). Without one it is null ("Unknown"); we do not
 *   ship an IP database and never store the IP.
 * - Device: parsed from the user agent, with Chromium's client hints (sent by the
 *   browser in the request body) filling in the real phone model and OS version,
 *   which the frozen user-agent string hides.
 */
const COUNTRY_HEADERS = ['x-vercel-ip-country', 'cf-ipcountry', 'x-country-code'];

const countryFor = (headers = {}) => {
  // A request the website forwarded through Vercel's /api rewrite reaches Render from a
  // Vercel data centre, so Cloudflare's country header is that data centre's country
  // (Cape Town for visitors in Rwanda), not the visitor's. Only Vercel's own header counts then.
  const viaVercel = typeof headers['x-vercel-id'] === 'string';
  const names = viaVercel ? ['x-vercel-ip-country'] : COUNTRY_HEADERS;
  for (const name of names) {
    const v = headers[name];
    if (typeof v === 'string' && /^[A-Z]{2}$/i.test(v) && !/^(XX|T1)$/i.test(v)) {
      return v.toUpperCase();
    }
  }
  return null;
};

const hintText = /^[\w .,()+-]{1,60}$/;
const cleanHints = (h) => {
  if (!h || typeof h !== 'object') return {};
  const pick = (v) => (typeof v === 'string' && hintText.test(v.trim()) ? v.trim() : undefined);
  return {
    model: pick(h.model),
    platform: pick(h.platform),
    platformVersion: pick(h.platformVersion),
  };
};

const major = (v) => Number.parseInt(String(v ?? '').split('.')[0], 10);

// Readable OS name with version, e.g. "iOS 18.1", "macOS 15", "Windows 11", "Android 14".
const osFor = (os, hints) => {
  const name = os.name;
  const hv = hints.platformVersion;
  if (name === 'Windows') {
    if (hv) return major(hv) >= 13 ? 'Windows 11' : 'Windows 10';
    return os.versionName === '10'
      ? 'Windows 10/11'
      : os.versionName
        ? `Windows ${os.versionName}`
        : 'Windows';
  }
  if (name === 'macOS') return hv && major(hv) >= 11 ? `macOS ${major(hv)}` : 'macOS';
  if (name === 'Android') return `Android ${hv ? major(hv) : (os.version ?? '')}`.trim();
  if (name === 'iOS' || name === 'iPadOS') return `${name} ${os.version ?? ''}`.trim();
  if (name === 'Chrome OS') return 'ChromeOS';
  return name || null;
};

// The most specific device name the browser lets us know.
const nameFor = (type, os, platform, hints) => {
  if (['iPhone', 'iPad', 'iPod'].includes(platform.model)) return platform.model;
  if (os.name === 'macOS') return 'Mac';
  if (os.name === 'Windows') return type === 'tablet' ? 'Windows tablet' : 'Windows PC';
  if (os.name === 'Chrome OS') return 'Chromebook';
  if (os.name === 'Android') {
    const model = hints.model || (platform.model && platform.model !== 'K' ? platform.model : null);
    if (model) {
      return platform.vendor && !model.startsWith(platform.vendor)
        ? `${platform.vendor} ${model}`
        : model;
    }
    return type === 'tablet' ? 'Android tablet' : 'Android phone';
  }
  if (os.name === 'Linux') return 'Linux PC';
  return null;
};

/** { device: 'mobile'|'tablet'|'desktop'|'tv', browser, os, deviceName } */
const deviceFor = (userAgent, rawHints) => {
  if (!userAgent) return { device: null, browser: null, os: null, deviceName: null };
  const parser = Bowser.getParser(String(userAgent).slice(0, 512));
  const hints = cleanHints(rawHints);
  const type = parser.getPlatformType(true);
  const device = type === 'mobile' || type === 'tablet' ? type : type === 'tv' ? 'tv' : 'desktop';
  const os = parser.getOS();
  const platform = parser.getPlatform();
  return {
    device,
    browser: parser.getBrowserName() || null,
    os: osFor(os, hints),
    deviceName: nameFor(type, os, platform, hints),
  };
};

const describeRequest = (headers = {}, hints) => ({
  country: countryFor(headers),
  ...deviceFor(headers['user-agent'], hints),
});

/** Keep only the host of a referrer URL, and drop our own site (internal navigation). */
const referrerHost = (value, ownHosts = []) => {
  if (!value || typeof value !== 'string') return null;
  try {
    const host = new URL(value).host.toLowerCase();
    if (!host || ownHosts.includes(host)) return null;
    return host.slice(0, 255);
  } catch {
    return null;
  }
};

module.exports = { countryFor, cleanHints, deviceFor, describeRequest, referrerHost };
