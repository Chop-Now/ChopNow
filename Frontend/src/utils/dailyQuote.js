import quotes from 'inspirational-quotes/data/data.json';

/**
 * One motivational quote a day for the admin sign-in page, from the
 * inspirational-quotes package (MIT). There is no food-quote library on npm.
 *
 * The package's own getQuote() picks at random on every load (and can return
 * nothing), so we use only its list and choose by date: everyone sees the same
 * quote all day, and it changes at midnight Kigali time. The list is grouped by
 * theme, so we step through it with a stride instead of in order.
 */
const LIST = quotes.filter((q) => q?.text && q.text.length <= 200);
const gcd = (a, b) => (b ? gcd(b, a % b) : a);
const STRIDE = [97, 89, 83, 79, 73].find((s) => gcd(s, LIST.length) === 1) || 1;

/** Days since 1970-01-01 in Kigali (UTC+2). */
export const kigaliDay = (now = new Date()) =>
  Math.floor((now.getTime() + 2 * 60 * 60 * 1000) / 86400000);

export function quoteForDay(day = kigaliDay()) {
  const q = LIST[(((day * STRIDE) % LIST.length) + LIST.length) % LIST.length];
  // Some entries carry their own quotation marks; the page draws its own.
  const text = q.text
    .trim()
    .replace(/^["'“”‘’]+|["'“”‘’]+$/g, '')
    .trim();
  return { text, author: q.from || 'Unknown' };
}
