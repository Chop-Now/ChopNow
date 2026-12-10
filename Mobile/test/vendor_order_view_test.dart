import 'package:flutter_test/flutter_test.dart';

import 'package:chopnow/core/utils/vendor_order_view.dart';

Map<String, dynamic> o({
  String status = 'confirmed',
  String method = 'mobile_money',
  String fulfillment = 'pickup',
  String number = 'CN-8501',
  Map<String, dynamic>? customer,
  List<Map<String, dynamic>>? items,
  String created = '2026-11-26T08:00:00Z',
  Map<String, dynamic>? extra,
}) =>
    {
      '_id': 'o1',
      'orderNumber': number,
      'status': status,
      'fulfillmentType': fulfillment,
      'createdAt': created,
      'payment': {'paymentMethod': method, 'paymentStatus': 'completed'},
      'customer': customer ?? {'firstName': 'Eric', 'lastName': 'Niyonzima', 'phone': '+250788456789'},
      'items': items ?? [item('Sourdough', 2, '2026-11-26T15:00:00Z', '2026-11-26T17:30:00Z')],
      ...?extra,
    };

Map<String, dynamic> item(String title, int q, String from, String until) => {
      'quantity': q,
      'listing': {
        'title': title,
        'category': 'baked-goods',
        'timeWindow': {'availableFrom': from, 'availableUntil': until},
      },
    };

void main() {
  // 12:00 UTC = 14:00 Kigali.
  final now = DateTime.utc(2026, 11, 26, 12);

  group('tabs', () {
    test('every status lands in one tab', () {
      expect(ordersTabOf(o(status: 'pending')), OrdersTab.pending);
      expect(ordersTabOf(o(status: 'paid')), OrdersTab.pending);
      expect(ordersTabOf(o(status: 'pending_payment', method: 'cash')), OrdersTab.pending);
      expect(ordersTabOf(o(status: 'pending_payment')), isNull, reason: 'unpaid MoMo is not the shop\'s yet');
      expect(ordersTabOf(o(status: 'confirmed')), OrdersTab.preparing);
      expect(ordersTabOf(o(status: 'preparing')), OrdersTab.preparing);
      expect(ordersTabOf(o(status: 'ready_for_pickup')), OrdersTab.ready);
      expect(ordersTabOf(o(status: 'out_for_delivery')), OrdersTab.ready);
      expect(ordersTabOf(o(status: 'completed')), OrdersTab.history);
      expect(ordersTabOf(o(status: 'cancelled')), OrdersTab.history);
    });

    test('counts and filtering by tab and search', () {
      final all = [
        o(status: 'paid', number: 'CN-1', created: '2026-11-26T09:00:00Z'),
        o(status: 'paid', number: 'CN-2', created: '2026-11-26T08:00:00Z', customer: {'firstName': 'Keza', 'lastName': 'Mutesi'}),
        o(status: 'preparing', number: 'CN-3'),
        o(status: 'completed', number: 'CN-4'),
        o(status: 'pending_payment', number: 'CN-5'),
      ];
      final c = ordersTabCounts(all);
      expect(c[OrdersTab.pending], 2);
      expect(c[OrdersTab.preparing], 1);
      expect(c[OrdersTab.ready], 0);
      expect(c[OrdersTab.history], 1);
      // Oldest first for work to do.
      expect(visibleOrders(all, OrdersTab.pending, '').map((e) => e['orderNumber']), ['CN-2', 'CN-1']);
      expect(visibleOrders(all, OrdersTab.pending, 'keza').single['orderNumber'], 'CN-2');
      expect(visibleOrders(all, OrdersTab.pending, 'cn-1').single['orderNumber'], 'CN-1');
      expect(visibleOrders(all, OrdersTab.pending, 'zzz'), isEmpty);
    });
  });

  group('people', () {
    test('names, initials, phone, note', () {
      final x = o(extra: {'notes': {'customerNotes': ' Paper bag please '}});
      expect(customerFullName(x), 'Eric Niyonzima');
      expect(customerInitials(x), 'EN');
      expect(customerPhone(x), '+250788456789');
      expect(customerNote(x), 'Paper bag please');
    });

    test('a delivery falls back to the recipient and the delivery instructions', () {
      final x = o(customer: {}, fulfillment: 'delivery', extra: {
        'deliveryDetails': {'recipientName': 'Keza M', 'recipientPhone': '+250722111222', 'instructions': 'Blue gate'},
      });
      expect(customerFullName(x), 'Keza M');
      expect(customerPhone(x), '+250722111222');
      expect(customerNote(x), 'Blue gate');
      expect(customerFullName({}), 'Customer');
      expect(customerPhone({}), isNull);
      expect(customerNote({}), isNull);
    });
  });

  group('window and lines', () {
    test('the window is the time every item shares', () {
      final x = o(items: [
        item('A', 1, '2026-11-26T14:00:00Z', '2026-11-26T17:30:00Z'),
        item('B', 1, '2026-11-26T15:00:00Z', '2026-11-26T17:00:00Z'),
      ]);
      final w = orderWindow(x)!;
      expect(w.from, DateTime.utc(2026, 11, 26, 15));
      expect(w.until, DateTime.utc(2026, 11, 26, 17));
    });

    test('items that never overlap show the whole span', () {
      final x = o(items: [
        item('A', 1, '2026-11-26T10:00:00Z', '2026-11-26T11:00:00Z'),
        item('B', 1, '2026-11-26T15:00:00Z', '2026-11-26T17:00:00Z'),
      ]);
      final w = orderWindow(x)!;
      expect(w.from, DateTime.utc(2026, 11, 26, 10));
      expect(w.until, DateTime.utc(2026, 11, 26, 17));
    });

    test('no listing windows: no window', () {
      expect(orderWindow(o(items: [{'quantity': 1, 'listing': {'title': 'A'}}])), isNull);
    });

    test('fulfillment line reads Kigali time, or the delivery area', () {
      expect(fulfillmentLine(o(), now), 'Pickup Today 17:00 – 19:30');
      expect(fulfillmentLine(o(items: []), now), 'Pickup');
      expect(
          fulfillmentLine(o(fulfillment: 'delivery', extra: {
            'deliveryDetails': {'address': {'street': 'KG 7 Ave, Kacyiru', 'city': 'Kigali'}}
          }), now),
          'Deliver to KG 7 Ave, Kacyiru');
      expect(deliveryAddress(o(fulfillment: 'delivery', extra: {
        'deliveryDetails': {'address': {'street': 'KG 7 Ave', 'city': 'Kigali'}}
      })), 'KG 7 Ave, Kigali');
      expect(deliveryAddress(o(fulfillment: 'delivery', extra: {
        'deliveryDetails': {'address': 'KG 7 Ave, Kigali'}
      })), 'KG 7 Ave, Kigali');
      expect(fulfillmentLine(o(fulfillment: 'delivery'), now), 'Delivery');
    });

    test('a window that runs for days names both ends', () {
      final x = o(items: [
        item('A', 1, '2026-11-26T15:00:00Z', '2026-11-30T20:00:00Z'),
      ]);
      expect(fulfillmentLine(x, now), 'Pickup Today 17:00 – 30 Nov 22:00');
      final w = orderWindow(x)!;
      expect(windowSentence(w, now), 'Today, 5:00 PM – 30 Nov, 10:00 PM');
    });

    test('window sentence and closes-in', () {
      final w = orderWindow(o())!;
      expect(windowSentence(w, now), 'Today, 5:00 PM – 7:30 PM');
      expect(closesInLabel(w, now), 'Pickup closes in 5h 30m');
      expect(closesInLabel(w, DateTime.utc(2026, 11, 26, 18)), isNull);
      expect(closesInLabel(null, now), isNull);
    });

    test('pack lines and units', () {
      final x = o(items: [item('Sourdough', 2, '2026-11-26T15:00:00Z', '2026-11-26T17:00:00Z'), item('Bun', 3, '2026-11-26T15:00:00Z', '2026-11-26T17:00:00Z')]);
      expect(packLines(x).map((l) => '${l.quantity}x ${l.title}'), ['2x Sourdough', '3x Bun']);
      expect(unitsOf(x), 5);
    });

    test('payment words', () {
      expect(paymentMethodWord(o()), 'Mobile Money');
      expect(paymentMethodWord(o(method: 'cash')), 'Pay in person');
    });
  });

  group('pickup code', () {
    test('typed codes are cleaned and capped', () {
      expect(cleanPickupCode('kgl-482'), 'KGL482');
      expect(cleanPickupCode(' a1 b2 c3 d4 '), 'A1B2C3');
      expect(cleanPickupCode(''), '');
    });

    test('a scanned QR is a code only when it is exactly six characters', () {
      expect(pickupCodeFromScan('a1b2c3'), 'A1B2C3');
      expect(pickupCodeFromScan('KGL-482'), 'KGL482');
      expect(pickupCodeFromScan('https://example.com/menu'), isNull, reason: 'never cut a web address down to a code');
      expect(pickupCodeFromScan('A1B2C'), isNull);
      expect(pickupCodeFromScan(''), isNull);
    });

    test('complete only at six letters or digits', () {
      expect(isCompletePickupCode('A1B2C3'), isTrue);
      expect(isCompletePickupCode('A1B2C'), isFalse);
      expect(isCompletePickupCode('A1B2C3D'), isFalse);
    });

    test('the code on an order', () {
      expect(pickupCodeOf(o(extra: {'pickupDetails': {'pickupCode': 'A1B2C3'}})), 'A1B2C3');
      expect(pickupCodeOf(o()), isNull);
    });
  });
}
