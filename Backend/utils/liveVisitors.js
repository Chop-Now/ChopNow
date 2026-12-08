/**
 * Who is on the website right now, for the admin Live View.
 *
 * In memory: one entry per open browser tab (Socket.IO connection on the /live
 * namespace). Fine for one server instance; with several instances each would
 * only see its own visitors (move this map to Redis then).
 */
const visitors = new Map(); // socket.id -> { visitorId, path, country, device, browser, os, deviceName, since, lastSeen }

const ID = /^[A-Za-z0-9_-]{8,64}$/;
const cleanId = (v) => (typeof v === 'string' && ID.test(v) ? v : null);
const cleanPath = (v) => {
  if (typeof v !== 'string' || !v.startsWith('/') || v.startsWith('//')) return '/';
  return v.split(/[?#]/)[0].slice(0, 300) || '/';
};

// Far above real traffic; stops a script that opens thousands of connections from
// growing this map without limit.
const MAX_ENTRIES = Number(process.env.LIVE_VISITORS_MAX) || 5000;
const isFull = () => visitors.size >= MAX_ENTRIES;

const add = (socketId, entry) => {
  if (isFull() && !visitors.has(socketId)) return false;
  const now = Date.now();
  visitors.set(socketId, { ...entry, since: now, lastSeen: now });
  return true;
};
const move = (socketId, path) => {
  const v = visitors.get(socketId);
  if (!v) return false;
  v.path = cleanPath(path);
  v.lastSeen = Date.now();
  return true;
};
const remove = (socketId) => visitors.delete(socketId);
const clear = () => visitors.clear();

const tally = (people, key) =>
  Object.entries(
    people.reduce((acc, v) => {
      const k = v[key] ?? 'Unknown';
      acc[k] = (acc[k] ?? 0) + 1;
      return acc;
    }, {})
  )
    .map(([name, count]) => ({ name, count }))
    .sort((a, b) => b.count - a.count);

/** Unique visitors (several tabs count once, at their most recent page). */
const snapshot = () => {
  const latest = new Map();
  for (const v of visitors.values()) {
    const seen = latest.get(v.visitorId);
    if (!seen || seen.lastSeen < v.lastSeen) latest.set(v.visitorId, v);
  }
  const people = [...latest.values()];
  return {
    count: people.length,
    visitors: people
      .sort((a, b) => b.lastSeen - a.lastSeen)
      .slice(0, 200)
      .map(({ path, country, device, browser, os, deviceName, since }) => ({
        path,
        country,
        device,
        browser,
        os,
        deviceName,
        since,
      })),
    pages: tally(people, 'path'),
    countries: tally(people, 'country'),
    devices: tally(people, 'device'),
    models: tally(people, 'deviceName'),
  };
};

module.exports = { cleanId, cleanPath, add, move, remove, clear, snapshot, isFull };
