const { parseQuery } = require('../utils/queryParser');

describe('parseQuery', () => {
  it('returns plain strings for single keys', () => {
    expect(parseQuery('status=active&limit=10')).toEqual({ status: 'active', limit: '10' });
  });

  it('keeps the last value of a repeated key, never an array', () => {
    const q = parseQuery('status=a&status=b&status=c&business=x&business=y');
    expect(q.status).toBe('c');
    expect(q.business).toBe('y');
    expect(Array.isArray(q.status)).toBe(false);
  });

  it('never builds an object from bracket syntax', () => {
    const q = parseQuery('status[$ne]=x&a[b]=1');
    expect(q.status).toBeUndefined();
    expect(q['status[$ne]']).toBe('x');
    expect(typeof q['a[b]']).toBe('string');
  });

  it('handles an empty query string', () => {
    expect(Object.keys(parseQuery(''))).toHaveLength(0);
  });
});
