const multer = require('multer');
const path = require('path');
const { isAllowedDocument, checkedMemoryStorage } = require('../utils/fileSignature');

// Memory storage, and the bytes must really be an image, PDF, Word or text file.
const storage = checkedMemoryStorage(
  isAllowedDocument,
  'That file is not a valid image, PDF, Word or text document'
);

// Both the extension and the declared type must be on the list, and each is matched in full
// (an unanchored pattern would let ".jpgx", or any "image/..." such as SVG, through).
const ALLOWED_EXTENSIONS = /^\.(jpe?g|png|gif|webp|pdf|docx?|txt)$/;
const ALLOWED_MIME_TYPES = new Set([
  'image/jpeg',
  'image/png',
  'image/gif',
  'image/webp',
  'application/pdf',
  'application/msword',
  'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  'text/plain',
]);

const fileFilter = (req, file, cb) => {
  const extname = ALLOWED_EXTENSIONS.test(path.extname(file.originalname).toLowerCase());
  const mimetype = ALLOWED_MIME_TYPES.has(String(file.mimetype).toLowerCase());

  if (extname && mimetype) {
    return cb(null, true);
  }
  const err = new Error('Only images, PDFs, Word documents, and text files are allowed');
  err.statusCode = 400;
  cb(err);
};

// Configure multer
const uploadDocs = multer({
  storage: storage,
  limits: {
    fileSize: 10 * 1024 * 1024, // 10MB limit for docs
  },
  fileFilter: fileFilter,
});

module.exports = uploadDocs;
