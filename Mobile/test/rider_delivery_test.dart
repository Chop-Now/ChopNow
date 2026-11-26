import 'package:flutter_test/flutter_test.dart';

import 'package:chopnow/core/utils/rider_delivery.dart';

Map<String, dynamic> d({
  String status = 'assigned',
  num fee = 2200,
  String? deliveredAt,
}) =>
    {
      '_id': 'd1',
      'status': status,
      'deliveryFee': fee,
      'order': {'_id': 'o1', 'orderNumber': 'CN-8502'},
      'pickupLocation': {
        'businessName': 'Brioche Artisan Bakery',
        'address': 'KG 9 Ave, Nyarutarama, Kigali',
        'contactPhone': '+250788000111',
        'location': {'type': 'Point', 'coordinates': [30.09, -1.95]},
      },
      'dropoffLocation': {
        'recipientName': 'Keza',
        'recipientPhone': '+250788112233',
        'address': 'KG 566 St, Kacyiru, Kigali',
        'instructions': 'Call at the gate',
        'location': {'type': 'Point', 'coordinates': [30.06, -1.93]},
      },
      if (deliveredAt != null) 'statusTimestamps': {'deliveredAt': deliveredAt},
    };

void main() {
  final now = DateTime.utc(2026, 11, 26, 12);

  test('reads the delivery', () {
    final x = d();
    expect(idOf(x), 'd1');
    expect(orderIdOf(x), 'o1');
    expect(orderNumberOfDelivery(x), '#CN-8502');
    expect(vendorName(x), 'Brioche Artisan Bakery');
    expect(pickupAddress(x), 'KG 9 Ave, Nyarutarama, Kigali');
    expect(recipientName(x), 'Keza');
    expect(recipientPhone(x), '+250788112233');
    expect(vendorPhone(x), '+250788000111');
    expect(dropoffNote(x), 'Call at the gate');
    expect(feeOf(x), 2200);
    expect(pickupPoint(x), [30.09, -1.95]);
    expect(dropoffPoint(x), [30.06, -1.93]);
    expect(pointOf({'coordinates': ['x']}), isNull);
    expect(orderIdOf({'order': 'abc'}), 'abc');
    expect(recipientName({}), 'the customer');
  });

  test('areas, distances and times in words', () {
    expect(areaOf('KG 566 St, Kacyiru, Kigali'), 'Kacyiru, Kigali');
    expect(areaOf('Kimironko'), 'Kimironko');
    expect(areaOf('KG 1 Ave, Kigali'), 'Kigali');
    expect(areaOf(''), 'Kigali');
    expect(distanceLabel(3.64), '3.6 km');
    expect(distanceLabel(0.85), '850 m');
    expect(distanceLabel(null), '');
    expect(minutesLabel(4), '4 mins');
    expect(minutesLabel(1), '1 min');
    expect(minutesLabel(65), '1h 5m');
    expect(minutesLabel(120), '2h');
    expect(minutesLabel(0), '');
    expect(routeLabel(d()), 'Brioche Artisan Bakery → Kacyiru');
  });

  test('straight-line distance and a sensible estimate', () {
    final km = haversineKm([30.09, -1.95], [30.06, -1.93]);
    expect(km, closeTo(3.9, 0.3));
    expect(haversineKm([30.0, -1.9], [30.0, -1.9]), 0);
    expect(estimateMinutes(10), 30);
    expect(estimateMinutes(0), 1);
  });

  test('directions link opens a map with the destination', () {
    final u = directionsUri([30.06, -1.93]);
    expect(u.host, 'www.google.com');
    expect(u.queryParameters['destination'], '-1.93,30.06');
  });

  group('stages', () {
    test('from the status and what the rider has tapped', () {
      expect(stageOfDelivery(d()), RiderStage.toPickup);
      expect(stageOfDelivery(d(), arrivedAtPickup: true), RiderStage.atPickup);
      expect(stageOfDelivery(d(status: 'picked_up')), RiderStage.toCustomer);
      expect(stageOfDelivery(d(status: 'in_transit'), arrivedAtCustomer: true), RiderStage.atCustomer);
      expect(stageOfDelivery(d(status: 'delivered')), RiderStage.done);
      expect(stageOfDelivery(d(status: 'cancelled')), RiderStage.closed);
      expect(stageOfDelivery(d(status: 'failed')), RiderStage.closed);
    });

    test('the delivery being worked on', () {
      expect(activeDelivery([d(status: 'delivered'), d(status: 'picked_up')])!['status'], 'picked_up');
      expect(activeDelivery([d(status: 'delivered'), d(status: 'cancelled')]), isNull);
      expect(activeDelivery([]), isNull);
    });
  });

  test("today's count and earnings use Kigali's day", () {
    final mine = [
      d(status: 'delivered', fee: 2200, deliveredAt: '2026-11-26T08:00:00Z'),
      d(status: 'delivered', fee: 1800, deliveredAt: '2026-11-26T09:00:00Z'),
      d(status: 'delivered', fee: 999, deliveredAt: '2026-11-25T08:00:00Z'),
      d(status: 'assigned', fee: 500),
      // 22:30 UTC on the 25th is 00:30 on the 26th in Kigali: today.
      d(status: 'delivered', fee: 100, deliveredAt: '2026-11-25T22:30:00Z'),
    ];
    final t = todayOf(mine, now);
    expect(t.count, 3);
    expect(t.earned, 4100);
    expect(todayOf([], now), (count: 0, earned: 0));
  });

  test('week bars: Monday first, today marked, short amounts', () {
    // Thursday 26 Nov 2026 -> index 3.
    final bars = weekBars([6800, 8200, 9400, 7100, 11500, 5600, 0], now);
    expect(bars.map((b) => b.letter).join(), 'MTWTFSS');
    expect(bars.indexWhere((b) => b.today), 3);
    expect(bars[4].amount, 11500);
    expect(weekBars(null, now).every((b) => b.amount == 0), isTrue);
    expect(compactMoney(6800), '6.8k');
    expect(compactMoney(11500), '12k');
    expect(compactMoney(1000), '1k');
    expect(compactMoney(950), '950');
    expect(compactMoney(0), '0');
    expect(weekRangeLabel(now), '20 Nov – 26 Nov');
  });
}
