const multer = require('multer');
const path = require('path');
const { isImage, checkedMemoryStorage } = require('../utils/fileSignature');

// Memory storage (Cloudinary does the real storage), and the bytes must really be an image.
const storage = checkedMemoryStorage(
  isImage,
  'That file is not a valid image (jpeg, png, gif or webp)'
);

// File filter to accept only images
const fileFilter = (req, file, cb) => {
  const extname = /^\.(jpe?g|png|gif|webp)$/.test(path.extname(file.originalname).toLowerCase());
  const mimetype = /^image\/(jpeg|png|gif|webp)$/.test(file.mimetype);

  if (extname && mimetype) {
    return cb(null, true);
  }
  const err = new Error('Only image files are allowed (jpeg, jpg, png, gif, webp)');
  err.statusCode = 400;
  cb(err);
};

// Configure multer
const upload = multer({
  storage: storage,
  limits: {
    fileSize: 5 * 1024 * 1024, // 5MB limit
  },
  fileFilter: fileFilter,
});

module.exports = upload;
