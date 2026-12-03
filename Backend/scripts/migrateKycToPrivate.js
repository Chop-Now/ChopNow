/* eslint-disable no-console */
/**
 * One-off: moves existing business verification documents from public Cloudinary storage to
 * private (authenticated) storage and records what is needed to sign links for them.
 *
 *   node scripts/migrateKycToPrivate.js            # dry run: lists what would change
 *   node scripts/migrateKycToPrivate.js --apply    # does it
 *
 * Safe to re-run: documents that already carry a publicId are skipped. Take a backup first
 * (scripts/backup.js). The old public address stops working once an asset is moved.
 */
require('dotenv').config();
const mongoose = require('mongoose');
const cloudinary = require('../config/cloudinary');
const Business = require('../models/Business');

const apply = process.argv.includes('--apply');

// https://res.cloudinary.com/<cloud>/<resource_type>/upload/v123/chopnow/businesses/kyc/abc.pdf
const parse = (url) => {
  const m = /\/(image|raw|video)\/upload\/(?:v\d+\/)?(.+?)(?:\.([A-Za-z0-9]+))?$/.exec(url || '');
  if (!m) return null;
  const isRaw = m[1] === 'raw';
  // Raw assets keep their extension inside the public id
  return {
    resourceType: m[1],
    publicId: isRaw && m[3] ? `${m[2]}.${m[3]}` : m[2],
    format: isRaw ? '' : m[3] || '',
  };
};

(async () => {
  await mongoose.connect(process.env.MONGODB_URI || process.env.MONGO_URI);
  const shops = await Business.find({ 'verification.documents.0': { $exists: true } });
  let moved = 0;
  let skipped = 0;
  let failed = 0;
  for (const shop of shops) {
    for (const doc of shop.verification.documents) {
      if (doc.publicId) {
        skipped += 1;
        continue;
      }
      const info = parse(doc.url);
      if (!info) {
        failed += 1;
        console.log(`? ${shop._id} cannot read the address of a document`);
        continue;
      }
      console.log(
        `${apply ? 'moving' : 'would move'} ${shop._id} ${info.resourceType} ${info.publicId}`
      );
      if (!apply) continue;
      try {
        const result = await cloudinary.uploader.rename(info.publicId, info.publicId, {
          resource_type: info.resourceType,
          type: 'upload',
          to_type: 'authenticated',
          overwrite: true,
          invalidate: true,
        });
        doc.publicId = result.public_id;
        doc.resourceType = result.resource_type || info.resourceType;
        doc.deliveryType = 'authenticated';
        doc.format = result.format || info.format;
        doc.url = result.secure_url;
        moved += 1;
      } catch (err) {
        failed += 1;
        console.log(`! ${shop._id} ${info.publicId}: ${err.message}`);
      }
    }
    if (apply) await shop.save();
  }
  console.log(
    `done: moved ${moved}, already private ${skipped}, failed ${failed}${apply ? '' : ' (dry run)'}`
  );
  await mongoose.disconnect();
})().catch((e) => {
  console.error(e);
  process.exit(1);
});
