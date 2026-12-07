export const presets = [
  { label: 'Today', days: 1 },
  { label: 'Last 7 days', days: 7 },
  { label: 'Last 30 days', days: 30 },
  { label: 'Last 90 days', days: 90 },
  { label: 'Last 365 days', days: 365 },
];

export function rangeLabel(r) {
  if (r.from && r.to) return `${r.from} – ${r.to}`;
  return presets.find((p) => p.days === r.days)?.label ?? `Last ${r.days} days`;
}
