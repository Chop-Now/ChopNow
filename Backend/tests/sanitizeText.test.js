/**
 * sanitize-html escapes "&", "<" and ">" in the plain text it returns. Users type "&" all the time
 * ("Fish & Chips"), and clients escape text themselves, so the middleware must hand "&" back while
 * keeping "<" and ">" escaped. (The real library is ESM-only and cannot load under this Jest
 * config, so a stand-in that escapes the same three characters is used; the real behaviour was
 * checked by hand: sanitizeHtml('Bread & Butter 5 < 6', {allowedTags: []}) ->
 * 'Bread &amp; Butter 5 &lt; 6'.)
 */
jest.mock(
  'sanitize-html',
  () => (value) =>
    value
      .replace(/<[^>]*>/g, '')
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
);

const sanitizeInput = require('../middleware/sanitizeInput');

const run = (body) => {
  const req = { body };
  sanitizeInput(req, {}, () => {});
  return req.body;
};

describe('sanitizeInput keeps ampersands readable', () => {
  it('stores "Fish & Chips" as typed', () => {
    expect(run({ name: 'Fish & Chips' }).name).toBe('Fish & Chips');
  });

  it('works inside nested objects and arrays', () => {
    const out = run({ a: { b: ['Salt & Pepper'] } });
    expect(out.a.b[0]).toBe('Salt & Pepper');
  });

  it('still strips tags', () => {
    expect(run({ name: 'Hi <b>there</b> & you' }).name).toBe('Hi there & you');
  });

  it('never lets a real angle bracket through', () => {
    const out = run({ name: '5 < 6 > 4' }).name;
    expect(out).not.toMatch(/[<>]/);
  });

  it('cannot be tricked into producing a tag by double-escaping', () => {
    const out = run({ name: '&amp;lt;script&amp;gt;' }).name;
    expect(out).not.toMatch(/[<>]/);
  });
});
