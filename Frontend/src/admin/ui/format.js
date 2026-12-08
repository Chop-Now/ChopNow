// Number formatting for the admin (Rwandan francs, no decimals).
export const money = (n, compact = false) =>
  `RWF ${new Intl.NumberFormat('en-US', { notation: compact ? 'compact' : 'standard', maximumFractionDigits: compact ? 1 : 0 }).format(Math.round(n ?? 0))}`;
export const num = (n, compact = false) =>
  new Intl.NumberFormat('en-US', {
    notation: compact ? 'compact' : 'standard',
    maximumFractionDigits: 1,
  }).format(n ?? 0);
export const percent = (n) => `${((n ?? 0) * 100).toFixed(1)}%`;
export const shortDate = (iso) =>
  new Date(`${iso}T00:00:00Z`).toLocaleDateString('en-GB', {
    day: 'numeric',
    month: 'short',
    timeZone: 'UTC',
  });
export const longDate = (d) =>
  new Date(d).toLocaleDateString('en-GB', {
    day: 'numeric',
    month: 'short',
    year: 'numeric',
    timeZone: 'UTC',
  });
export const dateTime = (d) =>
  new Date(d).toLocaleString('en-GB', {
    day: 'numeric',
    month: 'short',
    hour: '2-digit',
    minute: '2-digit',
  });
// Relative change between two periods, or null when there is no baseline.
export const change = (cur, prev) => (prev ? (cur - prev) / prev : null);

const regions =
  typeof Intl.DisplayNames === 'function'
    ? new Intl.DisplayNames(['en'], { type: 'region' })
    : null;
export function countryName(code) {
  if (!code || code === 'Unknown' || !/^[A-Z]{2}$/.test(code)) return 'Unknown';
  try {
    return regions?.of(code) || code;
  } catch {
    return code;
  }
}
export const flag = (code) =>
  code && /^[A-Z]{2}$/.test(code)
    ? String.fromCodePoint(...[...code].map((c) => 0x1f1a5 + c.charCodeAt(0)))
    : '🌐';
