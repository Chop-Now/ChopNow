const cloudinary = require('../config/cloudinary');
const logger = require('./logger');

/**
 * Business verification documents (ID, licence) are private. They are stored in Cloudinary as
 * `authenticated` assets, so the address kept in the database opens nothing by itself. Only the
 * owner and admins ever receive a link, and it is a signed download link that stops working
 * after a few minutes.
 */
const KYC_FOLDER = 'chopnow/businesses/kyc';
const LINK_LIFETIME_SECONDS = 10 * 60;

/** True for a document stored privately (it carries the id needed to sign a link). */
const isPrivateDocument = (doc) =>
  Boolean(doc && doc.publicId && doc.deliveryType === 'authenticated');

/** The short-lived link for one stored document; a legacy public document keeps its own url. */
const signedDocumentUrl = (doc, now = Date.now()) => {
  if (!isPrivateDocument(doc)) return doc?.url;
  try {
    return cloudinary.utils.private_download_url(doc.publicId, doc.format || '', {
      resource_type: doc.resourceType || 'image',
      type: 'authenticated',
      expires_at: Math.floor(now / 1000) + LINK_LIFETIME_SECONDS,
    });
  } catch (err) {
    // Missing storage keys must not break the shop's response, and must not fall back to the
    // stored address: no link is better than a wrong one.
    logger.error({ err }, 'Could not sign a verification document link');
    return null;
  }
};

/** A copy of [doc] that is safe to send to its owner or an admin. */
// What kind of file it is, so the admin viewer knows how to show it (the signed link
// itself does not end in a file extension).
const IMAGE_FORMATS = ['jpg', 'jpeg', 'png', 'webp', 'gif', 'heic', 'heif', 'avif', 'bmp'];
const documentKind = (doc) => {
  const ext =
    String(doc?.format || '').toLowerCase() ||
    (String(doc?.url || '').match(/\.([a-z0-9]+)(?:[?#]|$)/i)?.[1] || '').toLowerCase();
  if (ext === 'pdf') return 'pdf';
  if (IMAGE_FORMATS.includes(ext)) return 'image';
  if (!ext && doc?.resourceType === 'image') return 'image';
  return 'file';
};

const presentDocument = (doc, now) => {
  const plain = typeof doc?.toObject === 'function' ? doc.toObject() : { ...doc };
  const out = { ...plain, url: signedDocumentUrl(plain, now), kind: documentKind(plain) };
  // The storage id is never needed by a client.
  delete out.publicId;
  delete out.resourceType;
  delete out.deliveryType;
  delete out.format;
  return out;
};

/** [business] (plain object or lean doc) with every verification document presented. */
const withPresentedDocuments = (business, now) => {
  const docs = business?.verification?.documents;
  if (!Array.isArray(docs) || docs.length === 0) return business;
  business.verification.documents = docs.map((d) => presentDocument(d, now));
  return business;
};

module.exports = {
  documentKind,
  KYC_FOLDER,
  LINK_LIFETIME_SECONDS,
  isPrivateDocument,
  signedDocumentUrl,
  presentDocument,
  withPresentedDocuments,
};
