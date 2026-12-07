import { BACKEND_ORIGIN } from './api';

/**
 * Anonymous website analytics for the admin dashboard (Live View, visitor stats).
 *
 * No account, name or email is sent: a random visitor id (kept in this browser) and a
 * session id (new after 30 minutes idle). The server works out the device from the
 * user agent and the country from the proxy; it stores no IP address.
 * Dashboard pages (/admin, /dashboard, /rider-dashboard) are not website traffic.
 */
const VISITOR_KEY = 'chopnow-visitor';
const SESSION_KEY = 'chopnow-session';
const SESSION_IDLE_MS = 30 * 60 * 1000;
const DASHBOARD = /^\/(admin|dashboard|rider-dashboard)(\/|$)/;

const randomId = () =>
  (globalThis.crypto?.randomUUID?.() || `${Date.now()}${Math.random()}`).replace(/[^a-z0-9]/gi, '');

const store = {
  get: (k) => {
    try {
      return localStorage.getItem(k);
    } catch {
      return null;
    }
  },
  set: (k, v) => {
    try {
      localStorage.setItem(k, v);
    } catch {
      // private mode: ids live for this page only
    }
  },
};

let memoryVisitor = null;
function visitorId() {
  let id = store.get(VISITOR_KEY) || memoryVisitor;
  if (!id) {
    id = randomId();
    store.set(VISITOR_KEY, id);
  }
  memoryVisitor = id;
  return id;
}

function sessionId() {
  const now = Date.now();
  let s;
  try {
    s = JSON.parse(store.get(SESSION_KEY));
  } catch {
    s = null;
  }
  if (!s?.id || now - s.at > SESSION_IDLE_MS) s = { id: randomId(), at: now };
  s.at = now;
  store.set(SESSION_KEY, JSON.stringify(s));
  return s.id;
}

// Chromium can tell us the real phone model / OS version (the user-agent string is frozen).
let hintsPromise = null;
function deviceHints() {
  hintsPromise ??= (
    navigator.userAgentData?.getHighEntropyValues?.(['model', 'platform', 'platformVersion']) ??
    Promise.resolve(null)
  )
    .then((h) =>
      h
        ? {
            model: h.model || undefined,
            platform: h.platform || undefined,
            platformVersion: h.platformVersion || undefined,
          }
        : undefined
    )
    .catch(() => undefined);
  return hintsPromise;
}

let firstView = true;
let last = { key: '', at: 0 };

/** Record an event: 'pageview', 'add_to_cart' or 'checkout'. Never throws. */
export function track(type, path = window.location.pathname) {
  try {
    if (DASHBOARD.test(path)) return;
    // An identical event twice in a row (StrictMode runs effects twice in development).
    const key = `${type}:${path}`;
    if (key === last.key && Date.now() - last.at < 1500) return;
    last = { key, at: Date.now() };
    const event = {
      type,
      visitorId: visitorId(),
      sessionId: sessionId(),
      path,
      referrer: firstView && type === 'pageview' ? document.referrer || null : null,
    };
    if (type === 'pageview') firstView = false;
    deviceHints().then((hints) => {
      // Straight to the API server, not through Vercel's /api rewrite: the server works out
      // the visitor's country from the network in front of it, and through the rewrite that
      // is a Vercel data centre (South Africa for visitors in Rwanda). In development
      // BACKEND_ORIGIN is '' and Vite's proxy forwards /api.
      const origin = BACKEND_ORIGIN ? BACKEND_ORIGIN.replace('/api/v1', '') : '';
      fetch(`${origin}/api/events`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ ...event, hints }),
        // keepalive lets a same-site request finish while the page is being left; browsers
        // do not allow it on a cross-site request that needs a CORS preflight.
        keepalive: !origin,
      }).catch(() => {});
    });
  } catch {
    // analytics must never break the site
  }
}

let socket = null;
let connecting = false;
let currentPath = '/';

/** Tell the Live View which page this tab is on (one small socket per tab). */
export function presence(path) {
  currentPath = path;
  if (socket) {
    socket.emit('page', path);
    return;
  }
  if (connecting || DASHBOARD.test(path)) return; // only connect once a website page is open
  connecting = true;
  // Loaded on demand, after the page is up: the socket library stays out of the main bundle.
  import('socket.io-client')
    .then(({ io }) => {
      const origin = BACKEND_ORIGIN
        ? BACKEND_ORIGIN.replace('/api/v1', '')
        : window.location.origin;
      socket = io(`${origin}/live`, {
        // auth is read on every (re)connect, so it carries the current page.
        auth: (cb) =>
          deviceHints().then((hints) => cb({ visitorId: visitorId(), path: currentPath, hints })),
        transports: ['websocket', 'polling'],
      });
    })
    .catch(() => {
      connecting = false; // offline or blocked: try again on the next page
    });
}
