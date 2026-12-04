/**
 * Pure review helpers (no database). Run on their own with:
 *   npx jest --config '{"testEnvironment":"node","testMatch":["**\/tests/reviewAdmin.test.js"]}' --rootDir .
 */
const {
  buildAdminReviewQuery,
  parsePaging,
  publicCustomer,
  escapeRegex,
} = require('../utils/reviewAdmin');

describe('buildAdminReviewQuery', () => {
  it('is empty with no filters, and ignores unknown values', () => {
    expect(buildAdminReviewQuery({})).toEqual({});
    expect(
      buildAdminReviewQuery({ status: 'all', rating: '9', business: 'nope', replied: 'x' })
    ).toEqual({});
    expect(buildAdminReviewQuery()).toEqual({});
  });

  it('filters by status, rating and business', () => {
    const id = '64b7f0f2f1a4c3a1b2c3d4e5';
    expect(buildAdminReviewQuery({ status: 'hidden', rating: '4', business: id })).toEqual({
      status: 'hidden',
      rating: 4,
      business: id,
    });
  });

  it("'low' means two stars or fewer", () => {
    expect(buildAdminReviewQuery({ rating: 'low' }).rating).toEqual({ $lte: 2 });
  });

  it('searches the review and the shop reply, with regex characters escaped', () => {
    const q = buildAdminReviewQuery({ q: '  a.b(c  ' });
    const re = q.$and[0].$or[0].comment;
    expect(re.test('xx a.b(c yy')).toBe(true);
    expect(re.test('aXb(c')).toBe(false);
    expect(q.$and[0].$or[1]['businessResponse.comment']).toBeInstanceOf(RegExp);
  });

  it('caps the search text and ignores a non-string', () => {
    const q = buildAdminReviewQuery({ q: 'a'.repeat(500) });
    expect(q.$and[0].$or[0].comment.source.length).toBe(100);
    expect(buildAdminReviewQuery({ q: { $ne: 1 } })).toEqual({});
  });

  it('replied yes / no', () => {
    expect(buildAdminReviewQuery({ replied: 'yes' }).$and).toHaveLength(1);
    expect(buildAdminReviewQuery({ replied: 'no' }).$and[0].$or).toHaveLength(2);
    // Text search and replied together are both kept
    expect(buildAdminReviewQuery({ q: 'x', replied: 'no' }).$and).toHaveLength(2);
  });
});

describe('parsePaging', () => {
  it('defaults and bounds', () => {
    expect(parsePaging({})).toEqual({ page: 1, limit: 20, skip: 0 });
    expect(parsePaging({ page: '3', limit: '10' })).toEqual({ page: 3, limit: 10, skip: 20 });
    expect(parsePaging({ page: '-4', limit: '9999' }).limit).toBe(100);
    expect(parsePaging({ page: 'x', limit: '0' })).toEqual({ page: 1, limit: 20, skip: 0 });
    expect(parsePaging({ limit: '500' }, { maxLimit: 200 }).limit).toBe(200);
  });
});

describe('publicCustomer', () => {
  it('first name and last initial only', () => {
    const c = publicCustomer({ _id: 'u1', firstName: 'Jean', lastName: 'kamanzi', email: 'a@b.c' });
    expect(c.firstName).toBe('Jean');
    expect(c.lastName).toBe('K.');
    expect(c.email).toBeUndefined();
  });

  it('copes with a deleted account or missing names', () => {
    expect(publicCustomer(null).firstName).toBe('A customer');
    expect(publicCustomer({ firstName: '', lastName: '' })).toMatchObject({
      firstName: 'A customer',
      lastName: '',
    });
  });
});

describe('escapeRegex', () => {
  it('escapes special characters', () => {
    expect(escapeRegex('a.b*c')).toBe('a\\.b\\*c');
  });
});
