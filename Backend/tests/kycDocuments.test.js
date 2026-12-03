process.env.CLOUDINARY_CLOUD_NAME = 'demo';
process.env.CLOUDINARY_API_KEY = '123456789012345';
process.env.CLOUDINARY_API_SECRET = 'test-secret';

const {
  isPrivateDocument,
  signedDocumentUrl,
  presentDocument,
  withPresentedDocuments,
  LINK_LIFETIME_SECONDS,
} = require('../utils/kycDocuments');

const privateDoc = {
  url: 'https://res.cloudinary.com/demo/image/authenticated/s--x--/v1/chopnow/businesses/kyc/abc.jpg',
  publicId: 'chopnow/businesses/kyc/abc',
  resourceType: 'image',
  deliveryType: 'authenticated',
  format: 'jpg',
};
const legacyDoc = {
  url: 'https://res.cloudinary.com/demo/image/upload/v1/chopnow/businesses/kyc/old.jpg',
};
const NOW = Date.UTC(2026, 11, 3, 12, 0, 0);

describe('KYC documents are private', () => {
  test('only documents with a public id and authenticated delivery count as private', () => {
    expect(isPrivateDocument(privateDoc)).toBe(true);
    expect(isPrivateDocument(legacyDoc)).toBe(false);
    expect(isPrivateDocument(undefined)).toBe(false);
  });

  test('a private document gets a signed, expiring download link', () => {
    const url = signedDocumentUrl(privateDoc, NOW);
    expect(url).toContain('api.cloudinary.com');
    expect(url).toContain('signature=');
    expect(url).toContain(`expires_at=${Math.floor(NOW / 1000) + LINK_LIFETIME_SECONDS}`);
    expect(url).toContain('type=authenticated');
    expect(url).not.toContain(privateDoc.url);
  });

  test('the link changes with time, so an old link cannot be reused', () => {
    expect(signedDocumentUrl(privateDoc, NOW)).not.toBe(
      signedDocumentUrl(privateDoc, NOW + 3600e3)
    );
  });

  test('a legacy public document keeps its own address', () => {
    expect(signedDocumentUrl(legacyDoc, NOW)).toBe(legacyDoc.url);
  });

  test('what a client receives carries no storage details', () => {
    const out = presentDocument({ ...privateDoc, uploadedAt: new Date(NOW) }, NOW);
    expect(out.url).toContain('signature=');
    for (const k of ['publicId', 'resourceType', 'deliveryType', 'format']) {
      expect(out).not.toHaveProperty(k);
    }
    expect(out.uploadedAt).toEqual(new Date(NOW));
  });

  test('a shop with no documents is returned untouched', () => {
    const shop = { name: 'x', verification: { status: 'pending', documents: [] } };
    expect(withPresentedDocuments(shop)).toBe(shop);
    expect(withPresentedDocuments({ name: 'y' })).toEqual({ name: 'y' });
  });

  test('every document of a shop is presented', () => {
    const shop = { verification: { documents: [privateDoc, legacyDoc] } };
    withPresentedDocuments(shop, NOW);
    expect(shop.verification.documents[0].url).toContain('signature=');
    expect(shop.verification.documents[1].url).toBe(legacyDoc.url);
    expect(shop.verification.documents[0].publicId).toBeUndefined();
  });
});

describe('when storage keys are missing', () => {
  test('no link is given, and nothing throws', () => {
    jest.resetModules();
    jest.doMock('../config/cloudinary', () => ({
      utils: {
        private_download_url: () => {
          throw new Error('Must supply api_key');
        },
      },
    }));
    const fresh = require('../utils/kycDocuments');
    expect(fresh.signedDocumentUrl(privateDoc, NOW)).toBeNull();
    expect(() => fresh.presentDocument(privateDoc, NOW)).not.toThrow();
    jest.dontMock('../config/cloudinary');
  });
});
