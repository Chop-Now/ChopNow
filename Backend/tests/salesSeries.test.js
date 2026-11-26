/**
 * A shop's sales over time (vendor Analytics): the bucketing is pure, so these
 * need no database. Days and months are Kigali time (UTC+2).
 */
const { bucketsFor, windowFor, buildSalesSeries } = require('../utils/salesSeries');

// Thursday 26 Nov 2026, 12:00 UTC = 14:00 in Kigali.
const NOW = new Date('2026-11-26T12:00:00Z');

const order = (over = {}) => ({
  status: 'completed',
  createdAt: '2026-11-26T08:00:00Z',
  pricing: { subtotal: 4000, vendorAmount: 3600 },
  impact: { meals: 2, reversedFraction: 0 },
  ...over,
});

describe('bucketsFor', () => {
  it('week: seven days, today last, each starting at Kigali midnight', () => {
    const b = bucketsFor('week', NOW);
    expect(b).toHaveLength(7);
    expect(b.map((x) => x.label)).toEqual(['Fri', 'Sat', 'Sun', 'Mon', 'Tue', 'Wed', 'Thu']);
    // Kigali midnight of the 26th is 22:00 UTC on the 25th.
    expect(b[6].start.toISOString()).toBe('2026-11-25T22:00:00.000Z');
    expect(b[6].end.toISOString()).toBe('2026-11-26T22:00:00.000Z');
    expect(b[0].start.toISOString()).toBe('2026-11-19T22:00:00.000Z');
  });

  it('week: just after Kigali midnight is already the next day', () => {
    // 22:30 UTC on the 26th is 00:30 on the 27th in Kigali.
    const b = bucketsFor('week', new Date('2026-11-26T22:30:00Z'));
    expect(b[6].label).toBe('Fri');
    expect(b[6].start.toISOString()).toBe('2026-11-26T22:00:00.000Z');
  });

  it('month: four weekly buckets covering the calendar month', () => {
    const b = bucketsFor('month', NOW);
    expect(b.map((x) => x.label)).toEqual(['W1', 'W2', 'W3', 'W4']);
    expect(b[0].start.toISOString()).toBe('2026-10-31T22:00:00.000Z'); // 1 Nov, Kigali
    expect(b[1].start.toISOString()).toBe('2026-11-07T22:00:00.000Z'); // 8 Nov
    expect(b[3].start.toISOString()).toBe('2026-11-21T22:00:00.000Z'); // 22 Nov
    expect(b[3].end.toISOString()).toBe('2026-11-30T22:00:00.000Z'); // 1 Dec, Kigali
    // No gaps or overlaps.
    for (let i = 1; i < b.length; i += 1) expect(b[i].start.getTime()).toBe(b[i - 1].end.getTime());
  });

  it('year: twelve months, this month last, across the new year', () => {
    const b = bucketsFor('year', new Date('2026-02-10T12:00:00Z'));
    expect(b).toHaveLength(12);
    expect(b.map((x) => x.label)).toEqual([
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
      'Jan',
      'Feb',
    ]);
    for (let i = 1; i < b.length; i += 1) expect(b[i].start.getTime()).toBe(b[i - 1].end.getTime());
  });

  it('rejects an unknown range', () => {
    expect(() => bucketsFor('decade', NOW)).toThrow('Unknown range');
  });

  it('windowFor spans the first bucket to the last', () => {
    const w = windowFor('week', NOW);
    expect(w.start.toISOString()).toBe('2026-11-19T22:00:00.000Z');
    expect(w.end.toISOString()).toBe('2026-11-26T22:00:00.000Z');
  });
});

describe('buildSalesSeries', () => {
  it('sums what the shop receives, completed orders only', () => {
    const s = buildSalesSeries(
      [
        order(),
        order({ pricing: { subtotal: 2000, vendorAmount: 1800 }, impact: { meals: 1 } }),
        order({ status: 'cancelled' }),
        order({ status: 'preparing' }),
      ],
      'week',
      NOW
    );
    expect(s.totalSales).toBe(5400);
    expect(s.completedOrders).toBe(2);
    expect(s.mealsRescued).toBe(3);
    expect(s.buckets[6]).toMatchObject({ label: 'Thu', sales: 5400, orders: 2 });
    expect(s.buckets[0]).toMatchObject({ sales: 0, orders: 0 });
  });

  it('falls back to the items subtotal, and never counts delivery', () => {
    const s = buildSalesSeries(
      [order({ pricing: { subtotal: 4000, deliveryFee: 2500, total: 6500 } })],
      'week',
      NOW
    );
    expect(s.totalSales).toBe(4000);
  });

  it('buckets by the day the order completed, in Kigali time', () => {
    // Placed Wednesday, completed at 23:30 UTC Wednesday = 01:30 Thursday in Kigali.
    const o = order({
      createdAt: '2026-11-25T09:00:00Z',
      statusTimestamps: { completedAt: '2026-11-25T23:30:00Z' },
    });
    const s = buildSalesSeries([o], 'week', NOW);
    expect(s.buckets[6].orders).toBe(1);
    expect(s.buckets[5].orders).toBe(0);
  });

  it('an order with no completion time counts on the day it was placed', () => {
    const s = buildSalesSeries([order({ createdAt: '2026-11-24T08:00:00Z' })], 'week', NOW);
    expect(s.buckets[4]).toMatchObject({ label: 'Tue', orders: 1 });
  });

  it('ignores an order outside the window or without a usable date', () => {
    const s = buildSalesSeries(
      [
        order({ createdAt: '2026-01-01T08:00:00Z' }),
        order({ createdAt: 'nonsense' }),
        order({ createdAt: undefined }),
      ],
      'week',
      NOW
    );
    expect(s.completedOrders).toBe(0);
    expect(s.totalSales).toBe(0);
  });

  it('refunds reduce the meals rescued', () => {
    const s = buildSalesSeries(
      [order({ impact: { meals: 4, reversedFraction: 0.5 } })],
      'week',
      NOW
    );
    expect(s.mealsRescued).toBe(2);
  });

  it('month: orders land in their week of the month', () => {
    const s = buildSalesSeries(
      [
        order({ createdAt: '2026-11-03T10:00:00Z' }), // W1
        order({ createdAt: '2026-11-10T10:00:00Z' }), // W2
        order({ createdAt: '2026-11-29T10:00:00Z' }), // W4 (the 22nd to month end)
      ],
      'month',
      NOW
    );
    expect(s.buckets.map((b) => b.orders)).toEqual([1, 1, 0, 1]);
    expect(s.completedOrders).toBe(3);
  });

  it('year: orders land in their month, including the one just ended', () => {
    const s = buildSalesSeries(
      [
        order({ createdAt: '2026-11-03T10:00:00Z' }),
        order({ createdAt: '2026-10-31T21:59:00Z' }),
        order({ createdAt: '2026-10-31T22:01:00Z' }),
      ],
      'year',
      NOW
    );
    const nov = s.buckets[11];
    const oct = s.buckets[10];
    expect(nov.label).toBe('Nov');
    expect(oct.label).toBe('Oct');
    // 21:59 UTC on 31 Oct is still October in Kigali; 22:01 UTC is 1 November.
    expect(oct.orders).toBe(1);
    expect(nov.orders).toBe(2);
  });

  it('no orders: zeros, the right number of bars', () => {
    const s = buildSalesSeries([], 'year', NOW);
    expect(s.totalSales).toBe(0);
    expect(s.buckets).toHaveLength(12);
    expect(buildSalesSeries(undefined, 'week', NOW).buckets).toHaveLength(7);
  });
});
