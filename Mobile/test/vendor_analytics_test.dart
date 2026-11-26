import 'package:flutter_test/flutter_test.dart';

import 'package:chopnow/core/utils/vendor_analytics.dart';

void main() {
  group('series', () {
    test('reads the server reply', () {
      final s = SalesSeries.fromJson({
        'range': 'month',
        'totalSales': 248500,
        'completedOrders': 114,
        'mealsRescued': 162,
        'shopName': 'Brioche',
        'buckets': [
          {'label': 'W1', 'start': '2026-10-31T22:00:00Z', 'sales': 38000, 'orders': 20},
          {'label': 'W2', 'start': '2026-11-07T22:00:00Z', 'sales': 62000, 'orders': 30},
          {'label': 'W3', 'sales': 91000, 'orders': 40},
          {'label': 'W4', 'sales': 57500, 'orders': 24},
          'junk',
        ],
      });
      expect(s.totalSales, 248500);
      expect(s.completedOrders, 114);
      expect(s.mealsRescued, 162);
      expect(s.shopName, 'Brioche');
      expect(s.buckets.map((b) => b.label), ['W1', 'W2', 'W3', 'W4']);
      expect(s.peak, 91000);
      expect(s.best!.label, 'W3');
      expect(s.hasSales, isTrue);
      expect(s.averageOrder, 2180);
    });

    test('an empty or odd reply is all zero', () {
      final s = SalesSeries.fromJson(null);
      expect(s.totalSales, 0);
      expect(s.buckets, isEmpty);
      expect(s.peak, 0);
      expect(s.best, isNull);
      expect(s.hasSales, isFalse);
      expect(s.averageOrder, isNull);
    });

    test('bars with no sales never win', () {
      final s = SalesSeries.fromJson({
        'buckets': [
          {'label': 'Mon', 'sales': 0, 'orders': 0},
          {'label': 'Tue', 'sales': 0, 'orders': 0}
        ]
      });
      expect(s.best, isNull);
      expect(s.peak, 0);
    });
  });

  group('words', () {
    test('compact amounts', () {
      expect(compactRwf(0), '0');
      expect(compactRwf(950), '950');
      expect(compactRwf(1000), '1k');
      expect(compactRwf(1500), '1.5k');
      expect(compactRwf(38000), '38k');
      expect(compactRwf(91400), '91k');
      expect(compactRwf(1000000), '1M');
      expect(compactRwf(1250000), '1.3M');
      expect(compactRwf(12500000), '13M');
      expect(compactRwf(-2500), '-2.5k');
    });

    test('a tapped bar', () {
      expect(bucketSummary(const SalesBucket(label: 'W1', sales: 38000, orders: 20)), '38,000 RWF · 20 orders');
      expect(bucketSummary(const SalesBucket(label: 'Mon', sales: 1800, orders: 1)), '1,800 RWF · 1 order');
    });

    test('range words and query keys', () {
      expect(SalesRange.week.key, 'week');
      expect(SalesRange.year.label, 'Year');
      expect(SalesRange.month.phrase, 'this month');
      expect(SalesRange.week.unit, 'day');
    });
  });
}
