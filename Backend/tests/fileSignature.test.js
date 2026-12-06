const { isImage, isAllowedDocument } = require('../utils/fileSignature');

const hex = (h) => Buffer.from(h, 'hex');
const ascii = (t) => Buffer.from(t, 'latin1');

describe('upload content check', () => {
  const jpeg = hex('ffd8ffe000104a464946');
  const png = hex('89504e470d0a1a0a0000000d');
  const gif = ascii('GIF89a\x01\x00\x01\x00');
  const webp = Buffer.concat([ascii('RIFF'), hex('24000000'), ascii('WEBPVP8 ')]);
  const pdf = ascii('%PDF-1.7\n1 0 obj');
  const docx = hex('504b030414000600');
  const doc = hex('d0cf11e0a1b11ae1');

  it('accepts real images', () => {
    for (const file of [jpeg, png, gif, webp]) expect(isImage(file)).toBe(true);
  });

  it('refuses things that only claim to be images', () => {
    expect(isImage(ascii('<html><script>alert(1)</script></html>'))).toBe(false);
    expect(isImage(ascii('<svg xmlns="http://www.w3.org/2000/svg"/>'))).toBe(false);
    expect(isImage(ascii('MZ\x90\x00 an executable'))).toBe(false);
    expect(isImage(pdf)).toBe(false);
    expect(isImage(Buffer.alloc(0))).toBe(false);
    expect(isImage(ascii('RIFF....WAVE'))).toBe(false);
  });

  it('accepts images, PDF, Word and plain text as documents', () => {
    for (const file of [jpeg, png, pdf, docx, doc, ascii('A permit number: 12345\n')]) {
      expect(isAllowedDocument(file)).toBe(true);
    }
  });

  it('refuses binary files that are not a known document type', () => {
    expect(isAllowedDocument(ascii('MZ\x90\x00\x03\x00\x00\x00'))).toBe(false);
    expect(isAllowedDocument(hex('7f454c4600010101'))).toBe(false);
    expect(isAllowedDocument(Buffer.alloc(0))).toBe(false);
    expect(isAllowedDocument(null)).toBe(false);
  });
});
