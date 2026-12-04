import 'package:chopnow/core/models/business_model.dart';
import 'package:chopnow/core/utils/vendor_dashboard.dart';
import 'package:flutter_test/flutter_test.dart';

// 2026-11-26 15:00 in Kigali is 13:00 UTC.
final now = DateTime.utc(2026, 11, 26, 13, 0);

Map<String, dynamic> order(
  String status, {
  required DateTime at,
  num vendor = 1000,
  Map<String, dynamic>? impact,
  DateTime? completedAt,
  String method = 'mobile_money',
}) =>
    {
      'status': status,
      'createdAt': at.toIso8601String(),
      'pricing': {
        'vendorAmount': vendor,
        'subtotal': vendor + 500,
        'deliveryFee': 700
      },
      'payment': {'paymentMethod': method},
      'fulfillmentType': 'pickup',
      if (impact != null) 'impact': impact,
      if (completedAt != null)
        'statusTimestamps': {'completedAt': completedAt.toIso8601String()},
    };

Map<String, dynamic> listing(String status, int qty) => {
      'status': status,
      'inventory': {'quantity': qty},
    };

void main() {
  group('today in Kigali', () {
    test('a late-evening UTC order is already tomorrow in Kigali', () {
      final lateUtc =
          DateTime.utc(2026, 11, 25, 23, 30); // 01:30 on the 26th in Kigali
      final n = dashboardNumbers(
          orders: [order('confirmed', at: lateUtc, vendor: 700)],
          listings: const [],
          now: now);
      expect(n.salesToday, 700);
      final yesterday =
          DateTime.utc(2026, 11, 25, 21, 30); // 23:30 on the 25th in Kigali
      expect(
          dashboardNumbers(
                  orders: [order('confirmed', at: yesterday)],
                  listings: const [],
                  now: now)
              .salesToday,
          0);
    });

    test('Kigali time is UTC+2', () {
      expect(kigaliTime(DateTime.utc(2026, 1, 1, 22)).day, 2);
      expect(kigaliTime(now).hour, 15);
    });
  });

  group('the numbers', () {
    final orders = [
      order('pending',
          at: DateTime.utc(2026, 11, 26, 8, 0), vendor: 3600), // new
      order('paid', at: DateTime.utc(2026, 11, 26, 9, 0), vendor: 2200), // new
      order('confirmed',
          at: DateTime.utc(2026, 11, 26, 10, 0), vendor: 1000), // to prepare
      order('preparing',
          at: DateTime.utc(2026, 11, 26, 11, 0), vendor: 1500), // to prepare
      order('ready_for_pickup',
          at: DateTime.utc(2026, 11, 26, 11, 30),
          vendor: 900), // active, not to prepare
      order('completed',
          at: DateTime.utc(2026, 11, 26, 7, 0),
          vendor: 4000,
          impact: {'meals': 4, 'kg': 2.5, 'co2e': 6.1},
          completedAt: DateTime.utc(2026, 11, 26, 9, 30)),
      order('completed',
          at: DateTime.utc(2026, 11, 3, 7, 0),
          vendor: 500,
          impact: {'meals': 2, 'kg': 1.0, 'co2e': 2.0}), // earlier this month
      order('completed',
          at: DateTime.utc(2026, 10, 30, 7, 0),
          vendor: 500,
          impact: {
            'meals': 9,
            'kg': 9.0,
            'co2e': 9.0
          }), // last month: not counted
      order('cancelled', at: DateTime.utc(2026, 11, 26, 8, 30), vendor: 9999),
      order('pending_payment',
          at: DateTime.utc(2026, 11, 26, 8, 40),
          vendor: 8888), // unpaid: hidden
    ];
    final n = dashboardNumbers(
      orders: orders,
      listings: [
        listing('active', 4),
        listing('active', 2),
        listing('sold_out', 0),
        listing('expired', 5)
      ],
      now: now,
    );

    test('sales today leave out cancelled and unpaid orders', () {
      expect(n.salesToday, 3600 + 2200 + 1000 + 1500 + 900 + 4000);
    });

    test('counts', () {
      expect(n.pendingOrders, 2);
      expect(n.toPrepare, 4); // two new + confirmed + preparing
      expect(n.activeOrders, 5); // + ready for pickup
      expect(n.completedToday, 1);
      expect(n.surplusLeft, 6); // only live deals
    });

    test('this month\'s impact counts completed orders of this month only', () {
      expect(n.mealsMonth, 6);
      expect(n.kgMonth, 3.5);
      expect(n.co2eMonth, closeTo(8.1, 0.001));
    });

    test('nothing yet is all zeros and no chart', () {
      final z =
          dashboardNumbers(orders: const [], listings: const [], now: now);
      expect(z.salesToday, 0);
      expect(z.bars, isEmpty);
      expect(z.surplusLeft, 0);
    });
  });

  group('sales chart', () {
    test('hours are merged into at most six bars', () {
      final orders = [
        for (var h = 6; h <= 17; h++)
          order('confirmed',
              at: DateTime.utc(2026, 11, 26, h - 2), vendor: 100),
      ];
      final bars =
          dashboardNumbers(orders: orders, listings: const [], now: now).bars;
      expect(bars.length, lessThanOrEqualTo(6));
      expect(bars.first.label, '06:00');
      expect(bars.fold<num>(0, (a, b) => a + b.amount), 1200);
    });

    test('a single hour is a single bar', () {
      final bars = dashboardNumbers(orders: [
        order('confirmed', at: DateTime.utc(2026, 11, 26, 8), vendor: 500)
      ], listings: const [], now: now)
          .bars;
      expect(bars.single.label, '10:00');
      expect(bars.single.amount, 500);
    });
  });

  group('is the store open', () {
    const hours = [
      DayHours(day: 'Monday', from: '08:00', to: '20:00'),
      DayHours(day: 'Tuesday', from: '08:00', to: '20:00'),
      DayHours(day: 'Wednesday', closed: true),
      DayHours(
          day: 'Thursday',
          from: '08:00',
          to: '20:00'), // 26 Nov 2026 is a Thursday
      DayHours(day: 'Saturday', from: '09:00', to: '14:00'),
    ];

    test('no hours set: open, nothing to say', () {
      final s = storeState(const [], now);
      expect(s.open, isTrue);
      expect(s.detail, isNull);
    });

    test('inside the hours', () {
      final s = storeState(hours, now); // 15:00 Thursday
      expect(s.open, isTrue);
      expect(s.detail, 'Closing 20:00');
    });

    test('before opening and after closing', () {
      final early =
          storeState(hours, DateTime.utc(2026, 11, 26, 4, 0)); // 06:00 Kigali
      expect(early.open, isFalse);
      expect(early.detail, 'Opens 08:00');
      final late =
          storeState(hours, DateTime.utc(2026, 11, 26, 19, 0)); // 21:00 Kigali
      expect(late.open, isFalse);
      expect(late.detail, 'Opens Saturday 09:00'); // Friday has no hours set
    });

    test('a closed day looks ahead to the next opening', () {
      final wed = storeState(hours, DateTime.utc(2026, 11, 25, 10, 0));
      expect(wed.open, isFalse);
      expect(wed.detail, 'Opens tomorrow 08:00');
    });

    test('paused orders beat the hours: not open, whatever the clock says', () {
      final s = storeState(hours, now,
          acceptingOrders: false); // would be open at 15:00
      expect(s.open, isFalse);
      expect(s.paused, isTrue);
      expect(s.headline, 'Orders paused');
      expect(s.short, 'Paused');
      expect(s.detail, 'Not taking new orders');
    });

    test('words for an ordinary open and closed shop', () {
      expect(storeState(hours, now).headline, 'Store Open');
      expect(storeState(hours, now).short, 'Open now');
      final closed = storeState(hours, DateTime.utc(2026, 11, 26, 4, 0));
      expect(closed.headline, 'Store Closed');
      expect(closed.short, 'Closed');
    });

    test(
        'the pause switch is read from the server, and is on when it says nothing',
        () {
      expect(
          Business.fromJson({'_id': 'b', 'name': 'x'}).acceptingOrders, isTrue);
      expect(
          Business.fromJson({'_id': 'b', 'name': 'x', 'acceptingOrders': true})
              .acceptingOrders,
          isTrue);
      expect(
          Business.fromJson({'_id': 'b', 'name': 'x', 'acceptingOrders': false})
              .acceptingOrders,
          isFalse);
    });

    test('hours that never open', () {
      final s = storeState(const [DayHours(day: 'Monday', closed: true)], now);
      expect(s.open, isFalse);
      expect(s.detail, 'Closed');
    });
  });

  test('numbers are grouped like people write them', () {
    expect(groupedNumber(48600), '48,600');
    expect(groupedNumber(999), '999');
    expect(groupedNumber(1234567), '1,234,567');
    expect(groupedNumber(0), '0');
    expect(groupedNumber(1250.6), '1,251');
  });
}
