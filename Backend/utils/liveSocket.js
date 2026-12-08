/**
 * Live website visitors over Socket.IO.
 *
 *  /live        Website visitors, no sign-in needed. Presence only: the tab says which
 *               page it is on; page views themselves are stored through POST /api/events.
 *  /admin-live  The admin Live View. Needs an access token of a user with the admin role;
 *               receives a `live` snapshot on connect and whenever someone arrives, moves
 *               or leaves (at most once a second).
 *
 * The default namespace keeps its own sign-in rule (see socket.js); these namespaces have
 * their own middleware and do not touch it.
 */
const User = require('../models/User');
const { verifyAccessToken } = require('./tokens');
const { describeRequest } = require('./clientInfo');
const liveVisitors = require('./liveVisitors');
const logger = require('./logger');

const PAGE_CHANGES_PER_MINUTE = 30;
const ADMIN_RECHECK_MS = 5 * 60 * 1000;

const isDashboardPath = (path) => /^\/(admin|dashboard|rider-dashboard)(\/|$)/.test(path);

/** Resolves to the admin user for a handshake token, or null. */
const adminFromToken = async (raw) => {
  if (!raw || typeof raw !== 'string') return null;
  const token = raw.split(' ')[1] || raw;
  try {
    const decoded = verifyAccessToken(token);
    if (decoded.type === 'refresh') return null;
    const user = await User.findById(decoded.id).select('roles status +tokenVersion').lean();
    if (!user || user.status === 'suspended') return null;
    if ((decoded.tokenVersion || 0) !== (user.tokenVersion || 0)) return null;
    if (!(user.roles || []).includes('admin')) return null;
    return { id: String(user._id), tokenVersion: user.tokenVersion || 0 };
  } catch {
    return null;
  }
};

function attachLiveNamespaces(io) {
  const admins = io.of('/admin-live');

  let pending = null;
  const broadcast = () => {
    if (pending) return;
    pending = setTimeout(() => {
      pending = null;
      admins.emit('live', liveVisitors.snapshot());
    }, 1000);
    pending.unref?.();
  };

  io.of('/live').on('connection', (socket) => {
    const auth = socket.handshake.auth || {};
    const visitorId = liveVisitors.cleanId(auth.visitorId);
    if (!visitorId || liveVisitors.isFull()) {
      socket.disconnect(true);
      return;
    }
    const path = liveVisitors.cleanPath(auth.path);
    const info = describeRequest(socket.handshake.headers, auth.hints);
    // A dashboard tab is not a website visitor; it is tracked once it opens a website page.
    if (!isDashboardPath(path)) {
      liveVisitors.add(socket.id, { visitorId, path, ...info });
      broadcast();
    }

    let budget = PAGE_CHANGES_PER_MINUTE;
    const refill = setInterval(() => {
      budget = PAGE_CHANGES_PER_MINUTE;
    }, 60 * 1000);
    refill.unref?.();

    socket.on('page', (next) => {
      budget -= 1;
      if (budget < 0) return;
      const clean = liveVisitors.cleanPath(next);
      if (isDashboardPath(clean)) {
        if (liveVisitors.remove(socket.id)) broadcast();
        return;
      }
      if (!liveVisitors.move(socket.id, clean)) {
        liveVisitors.add(socket.id, { visitorId, path: clean, ...info });
      }
      broadcast();
    });

    socket.on('disconnect', () => {
      clearInterval(refill);
      if (liveVisitors.remove(socket.id)) broadcast();
    });
  });

  admins.use(async (socket, next) => {
    const auth = socket.handshake.auth || {};
    const admin = await adminFromToken(auth.token || socket.handshake.headers.authorization);
    if (!admin) return next(new Error('unauthorized'));
    socket.admin = admin;
    return next();
  });

  admins.on('connection', (socket) => {
    socket.emit('live', liveVisitors.snapshot());
    // Drop the connection if the admin is suspended or signed out everywhere.
    const recheck = setInterval(async () => {
      try {
        const u = await User.findById(socket.admin.id).select('roles status +tokenVersion').lean();
        if (
          !u ||
          u.status === 'suspended' ||
          !(u.roles || []).includes('admin') ||
          (u.tokenVersion || 0) !== socket.admin.tokenVersion
        ) {
          socket.disconnect(true);
        }
      } catch (err) {
        logger.error({ err }, 'Live view admin recheck failed');
      }
    }, ADMIN_RECHECK_MS);
    recheck.unref?.();
    socket.on('disconnect', () => clearInterval(recheck));
  });
}

module.exports = { attachLiveNamespaces, adminFromToken };
