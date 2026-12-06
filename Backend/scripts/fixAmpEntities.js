/* eslint-disable no-console */
/**
 * One-off: text saved before the input sanitiser was fixed has "&amp;" where the person typed "&"
 * ("Fish &amp; Chips"). This turns it back. Only "&amp;" is touched, never "&lt;" / "&gt;", so
 * nothing can become a real tag.
 *
 *   node scripts/fixAmpEntities.js            # dry run: counts what would change
 *   node scripts/fixAmpEntities.js --apply    # does it
 *
 * Safe to re-run. Take a backup first (scripts/backup.js).
 */
require('dotenv').config();
const mongoose = require('mongoose');

const apply = process.argv.includes('--apply');

// collection -> text fields written by people
const TARGETS = {
  listings: ['title', 'description', 'ingredients'],
  businesses: ['name', 'description', 'tagline'],
  reviews: ['comment', 'businessResponse.comment'],
  disputes: ['title', 'description'],
};

(async () => {
  await mongoose.connect(process.env.MONGODB_URI || process.env.MONGO_URI);
  const db = mongoose.connection.db;
  let total = 0;
  for (const [collection, fields] of Object.entries(TARGETS)) {
    for (const field of fields) {
      const filter = { [field]: { $type: 'string', $regex: '&amp;' } };
      const count = await db.collection(collection).countDocuments(filter);
      if (!count) continue;
      total += count;
      console.log(`${apply ? 'fixing' : 'would fix'} ${count} x ${collection}.${field}`);
      if (!apply) continue;
      // One field per update, so a document that lacks another field never gets it set to null.
      await db.collection(collection).updateMany(filter, [
        {
          $set: {
            [field]: { $replaceAll: { input: `$${field}`, find: '&amp;', replacement: '&' } },
          },
        },
      ]);
    }
  }
  console.log(`${apply ? 'Fixed' : 'Would fix'} ${total} value(s).`);
  await mongoose.disconnect();
})().catch((err) => {
  console.error('Failed:', err.message);
  process.exit(1);
});
