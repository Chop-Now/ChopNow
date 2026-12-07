/**
 * Download report tables as one CSV file (opens in Excel / Google Sheets).
 * sections: [{ title, rows: [{ column: value, ... }] }]; each section gets a
 * title line, a header row and its rows, with a blank line between sections.
 */
const cell = (v) => {
  let s = v === null || v === undefined ? '' : String(v);
  // A cell starting with = + - @ would run as a formula in a spreadsheet: neutralise it.
  if (/^[=+\-@\t\r]/.test(s)) s = `'${s}`;
  return /[",\n\r]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s;
};

// Byte-order mark: tells Excel the file is UTF-8 (names with accents stay readable).
const BOM = String.fromCharCode(0xfeff);
const CRLF = String.fromCharCode(13, 10);

export function downloadCsv(filename, sections) {
  const lines = [];
  for (const { title, rows } of sections) {
    if (!rows?.length) continue;
    if (lines.length) lines.push('');
    if (title) lines.push(cell(title));
    const cols = Object.keys(rows[0]);
    lines.push(cols.map(cell).join(','));
    for (const r of rows) lines.push(cols.map((c) => cell(r[c])).join(','));
  }
  if (!lines.length) lines.push('No data for this report yet');
  const blob = new Blob([BOM + lines.join(CRLF)], { type: 'text/csv;charset=utf-8' });
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = filename;
  document.body.appendChild(a);
  a.click();
  a.remove();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}

export const today = () => new Date().toISOString().slice(0, 10);
