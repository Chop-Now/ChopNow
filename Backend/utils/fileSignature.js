const multer = require('multer');

/**
 * Looks at the first bytes of an upload, not at the name or the type the client declared (both
 * are chosen by the sender). A file that claims to be a photo or a PDF but is something else
 * (HTML, a script, an executable) is refused before it is stored or sent to Cloudinary.
 */

const startsWith = (buf, bytes, offset = 0) =>
  buf.length >= offset + bytes.length && bytes.every((b, i) => buf[offset + i] === b);

const ascii = (text) => [...text].map((c) => c.charCodeAt(0));

const IMAGE_CHECKS = {
  jpeg: (b) => startsWith(b, [0xff, 0xd8, 0xff]),
  png: (b) => startsWith(b, [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]),
  gif: (b) => startsWith(b, ascii('GIF87a')) || startsWith(b, ascii('GIF89a')),
  webp: (b) => startsWith(b, ascii('RIFF')) && startsWith(b, ascii('WEBP'), 8),
};

const DOCUMENT_CHECKS = {
  pdf: (b) => startsWith(b, ascii('%PDF-')),
  // Old Word (.doc) is an OLE container, new Word (.docx) is a zip.
  doc: (b) => startsWith(b, [0xd0, 0xcf, 0x11, 0xe0, 0xa1, 0xb1, 0x1a, 0xe1]),
  docx: (b) => startsWith(b, [0x50, 0x4b, 0x03, 0x04]),
  // Plain text never contains a NUL byte.
  text: (b) => !b.subarray(0, 8192).includes(0),
};

const isImage = (buffer) =>
  Buffer.isBuffer(buffer) && Object.values(IMAGE_CHECKS).some((check) => check(buffer));

const isAllowedDocument = (buffer) =>
  Buffer.isBuffer(buffer) &&
  buffer.length > 0 &&
  (isImage(buffer) || Object.values(DOCUMENT_CHECKS).some((check) => check(buffer)));

/**
 * multer storage that keeps the file in memory (like multer.memoryStorage) but refuses it unless
 * its content passes `accepts(buffer)`. Drop-in for the `storage` option.
 */
const checkedMemoryStorage = (accepts, message) => {
  const memory = multer.memoryStorage();
  return {
    _handleFile(req, file, cb) {
      memory._handleFile(req, file, (err, info) => {
        if (err) return cb(err);
        if (!accepts(info.buffer)) {
          const refusal = new Error(message);
          refusal.statusCode = 400;
          return cb(refusal);
        }
        return cb(null, info);
      });
    },
    _removeFile(req, file, cb) {
      memory._removeFile(req, file, cb);
    },
  };
};

module.exports = { isImage, isAllowedDocument, checkedMemoryStorage };
