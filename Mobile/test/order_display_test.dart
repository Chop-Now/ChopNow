import 'package:chopnow/core/models/listing_model.dart';
import 'package:chopnow/core/utils/order_display.dart';
import 'package:chopnow/core/utils/order_filters.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/discovery_kit.dart';
import 'helpers/orders_kit.dart';

void main() {
  group('times and money', () {
    test('rwf puts the currency after the number', () {
      expect(rwf(4200), '4,200 RWF');
      expect(rwf(0), '0 RWF');
      expect(rwf(1234567.4), '1,234,567 RWF');
    });

    test('clockLabel is 12-hour and lower-case', () {
      expect(clockLabel(DateTime(2026, 11, 22, 17, 35)), '5:35 pm');
      expect(clockLabel(DateTime(2026, 11, 22, 0, 5)), '12:05 am');
      expect(clockLabel(DateTime(2026, 11, 22, 12, 0)), '12:00 pm');
      expect(clockLabel(DateTime(2026, 11, 22, 9, 0)), '9:00 am');
    });

    test('whenLabel says Today, Yesterday, then the date', () {
      final now = DateTime(2026, 11, 22, 14);
      expect(whenLabel(DateTime(2026, 11, 22, 17, 35), now), 'Today, 5:35 pm');
      expect(whenLabel(DateTime(2026, 11, 21, 18, 45), now), 'Yesterday, 6:45 pm');
      expect(whenLabel(DateTime(2026, 10, 12, 17, 15), now), '12 Oct, 5:15 pm');
      expect(whenLabel(DateTime(2025, 10, 12, 17, 15), now), '12 Oct 2025, 5:15 pm');
    });

    test('whenLabel counts days by calendar, not by 24 hours', () {
      final now = DateTime(2026, 11, 22, 0, 30);
      expect(whenLabel(DateTime(2026, 11, 21, 23, 50), now), 'Yesterday, 11:50 pm');
    });

    test('windowLabel and closesInLabel', () {
      final from = DateTime(2026, 11, 22, 18, 30);
      final until = DateTime(2026, 11, 22, 19, 30);
      expect(windowLabel((from: from, until: until)), '6:30 pm – 7:30 pm');
      expect(windowLabel((from: null, until: until)), 'until 7:30 pm');
      expect(windowLabel((from: from, until: null)), isNull);
      expect(windowLabel(null), isNull);
      expect(
          windowLabel((
            from: DateTime(2026, 12, 10, 15, 6),
            until: DateTime(2026, 12, 13, 16, 6)
          )),
          '10 Dec, 3:06 pm – 13 Dec, 4:06 pm');

      final now = DateTime(2026, 11, 22, 18, 5);
      expect(closesInLabel((from: from, until: until), now), 'Closes in 1h 25m');
      expect(closesInLabel((from: from, until: until), DateTime(2026, 11, 22, 18, 30)),
          'Closes in 1h');
      expect(closesInLabel((from: from, until: until), DateTime(2026, 11, 22, 19, 5)),
          'Closes in 25m');
      expect(closesInLabel((from: from, until: until), DateTime(2026, 11, 22, 19, 30)),
          isNull);
      expect(closesInLabel((from: from, until: until), DateTime(2026, 11, 22, 21)),
          isNull);
      expect(closesInLabel(null, now), isNull);
    });

    test('closesInLabel never says 0m', () {
      final until = DateTime(2026, 11, 22, 19, 30);
      expect(closesInLabel((from: null, until: until), until.subtract(const Duration(seconds: 20))),
          'Closes in 1m');
    });

    test('overlapOf takes the latest start and earliest end', () {
      final w = overlapOf([
        (from: DateTime(2026, 11, 22, 17), until: DateTime(2026, 11, 22, 20)),
        (from: DateTime(2026, 11, 22, 18), until: DateTime(2026, 11, 22, 19, 30)),
      ]);
      expect(w!.from, DateTime(2026, 11, 22, 18));
      expect(w.until, DateTime(2026, 11, 22, 19, 30));
      expect(overlapOf(const []), isNull);
      expect(overlapOf([(from: null, until: null)]), isNull);
    });

    test('kgLabel shows one decimal and never 0.0', () {
      expect(kgLabel(1.84), '1.8 kg');
      expect(kgLabel(0.02), '0.1 kg');
    });
  });

  group('reading an order', () {
    test('number falls back to the end of the id', () {
      expect(order(orderJson()).number, 'ORD-20261122-AB12CD34');
      expect(order(orderJson()).reference, '#ORD-20261122-AB12CD34');
      expect((order({...orderJson(), 'orderNumber': null, '_id': 'abcdef0123456789'})).number,
          '23456789');
    });

    test('shop details', () {
      final o = order();
      expect(o.shopName, 'Brioche Bakery Kigali');
      expect(o.shopKind, 'Bakery');
      expect(o.shopArea, 'KG 9 Ave');
      expect(o.shopAddress, 'KG 9 Ave, Nyarutarama, Kigali');
      expect(o.shopPoint, isNull);
    });

    test('a shop point is read as lat/lng from [lng, lat], and 0,0 is ignored', () {
      final p = order(orderJson(shopPoint: [30.0619, -1.9441])).shopPoint!;
      expect(p.lat, -1.9441);
      expect(p.lng, 30.0619);
      expect(order(orderJson(shopPoint: [0, 0])).shopPoint, isNull);
    });

    test('items summary and count', () {
      final o = order();
      expect(o.itemsSummary, '1x Artisanal Sourdough Loaf, 1x Butter Croissants Box');
      expect(o.itemCount, 2);
      expect(o.items.first.originalPrice, 4500);
    });

    test('pickup code and listing ids', () {
      final o = order();
      expect(o.pickupCode, 'KGL482');
      expect(o.listingIdsKey, 'l1,l2');
      expect(order(orderJson(code: null)).pickupCode, isNull);
    });

    test('payment wording', () {
      expect(order().paymentLabel, 'Mobile Money');
      expect(order().paidByMobileMoney, isTrue);
      expect(order().totalLabel, 'Total Paid');
      final cash = order(orderJson(method: 'cash', paymentStatus: 'pending'));
      expect(cash.paymentLabel, 'Cash on pickup');
      expect(cash.paidByMobileMoney, isFalse);
      expect(cash.totalLabel, 'Total');
      final cashDelivery = order(orderJson(
          method: 'cash', paymentStatus: 'pending', fulfillment: 'delivery'));
      expect(cashDelivery.paymentLabel, 'Cash on delivery');
    });

    test('refund wording only when the server says so', () {
      final refunded = order(orderJson(status: 'cancelled', paymentStatus: 'refunded'));
      expect(refunded.refundLabel, 'Refunded 4,000 RWF to Mobile Money');
      expect(order(orderJson(status: 'cancelled', paymentStatus: 'refund_pending')).refundLabel,
          'Refund on its way');
      expect(order(orderJson(status: 'cancelled')).refundLabel, isNull);
    });

    test('a part refund is read from refundedAmount and never claims the full total', () {
      final part = order(orderJson(refundedAmount: 1000));
      expect(part.isPartlyRefunded, isTrue);
      expect(part.refundedAmount, 1000);
      // Nothing paid back yet, or everything paid back, is not a part refund.
      expect(order(orderJson()).isPartlyRefunded, isFalse);
      expect(order(orderJson(refundedAmount: 4000)).isPartlyRefunded, isFalse);
      expect(order(orderJson(status: 'cancelled', paymentStatus: 'refunded')).isPartlyRefunded,
          isFalse);
    });

    test('delivery details', () {
      final eta = DateTime.utc(2026, 11, 22, 16, 30);
      final o = order(deliveryOrderJson(eta: eta));
      expect(o.estimatedDelivery, eta);
      expect(o.deliveryNote, 'Ring gate bell, 2nd compound on the left');
      expect(order(deliveryOrderJson(note: null)).deliveryNote, isNull);
      expect(o.isDelivery, isTrue);
    });

    test('courier minutes come from the quote', () {
      expect(order(deliveryOrderJson(courier: {'estMinutes': 18})).courierMinutes, 18);
      expect(order(deliveryOrderJson()).courierMinutes, isNull);
    });

    test('handedOverAt prefers delivery, then pickup, then completion', () {
      final delivered = order({
        ...deliveryOrderJson(status: 'completed'),
        'deliveryDetails': {'deliveredAt': '2026-11-22T16:38:00.000Z'},
      });
      expect(delivered.handedOverAt, DateTime.utc(2026, 11, 22, 16, 38));
      final picked = order(orderJson(
          status: 'completed', pickedUp: {'pickedUpAt': '2026-11-22T15:41:00.000Z'}));
      expect(picked.handedOverAt, DateTime.utc(2026, 11, 22, 15, 41));
      final stamped = order(orderJson(
          status: 'completed', timestamps: {'completedAt': '2026-11-22T15:50:00.000Z'}));
      expect(stamped.handedOverAt, DateTime.utc(2026, 11, 22, 15, 50));
      expect(order().handedOverAt, isNull);
    });
  });

  group('status', () {
    test('every status the server can send has a name and counts as active or past', () {
      const names = {
        'pending_payment': 'Awaiting payment',
        'paid': 'Paid',
        'confirmed': 'Confirmed',
        'preparing': 'Preparing',
        'ready_for_pickup': 'Ready for pickup',
        'out_for_delivery': 'On the way',
        'completed': 'Completed',
        'cancelled': 'Cancelled',
      };
      names.forEach((status, label) {
        final o = order(orderJson(status: status));
        expect(o.statusLabel, label, reason: status);
        expect(o.isPast, status == 'completed' || status == 'cancelled', reason: status);
        expect(o.statusMessage, isNotEmpty, reason: status);
      });
    });

    test('a preparing order is active (it used to be in no tab)', () {
      expect(order(orderJson(status: 'preparing')).isActive, isTrue);
    });

    test('a cash order waiting for the shop is not "awaiting payment"', () {
      final o = order(orderJson(status: 'pending_payment', method: 'cash', paymentStatus: 'pending'));
      expect(o.statusLabel, 'Waiting for shop');
      expect(o.statusMessage, contains('shop to accept'));
    });
  });

  group('stepper', () {
    OrderSteps steps(String status, {String fulfillment = 'pickup', String method = 'mobile_money'}) =>
        order(orderJson(status: status, fulfillment: fulfillment, method: method)).steps;

    test('pickup: current is the latest step reached', () {
      expect(steps('paid').labels, ['Paid', 'Confirmed', 'Prep', 'Ready', 'Picked up']);
      expect(steps('paid').current, 0);
      expect(steps('confirmed').current, 1);
      expect(steps('preparing').current, 2);
      expect(steps('ready_for_pickup').current, 3);
      expect(steps('completed').finished, isTrue);
    });

    test('ready_for_pickup matches the design: three done, Ready current', () {
      final s = steps('ready_for_pickup');
      expect([for (var i = 0; i < 5; i++) s.isDone(i)], [true, true, true, false, false]);
      expect(s.isCurrent(3), isTrue);
      expect(s.progress, closeTo(0.75, 0.001));
    });

    test('completed has every step done and none current', () {
      final s = steps('completed');
      expect([for (var i = 0; i < 5; i++) s.isDone(i)], everyElement(isTrue));
      expect([for (var i = 0; i < 5; i++) s.isCurrent(i)], everyElement(isFalse));
      expect(s.progress, 1);
    });

    test('awaiting payment: nothing reached yet', () {
      final s = steps('pending_payment');
      expect(s.current, -1);
      expect(s.progress, 0);
      expect([for (var i = 0; i < 5; i++) s.isDone(i)], everyElement(isFalse));
    });

    test('a cash order starts at Placed', () {
      final s = steps('pending_payment', method: 'cash');
      expect(s.labels.first, 'Placed');
      expect(s.current, 0);
    });

    test('delivery names the last two steps differently', () {
      final s = steps('out_for_delivery', fulfillment: 'delivery');
      expect(s.labels.sublist(3), ['On the way', 'Delivered']);
      expect(s.current, 3);
    });

    test('tracking stepper has four steps', () {
      final o = order(deliveryOrderJson());
      expect(o.trackingSteps.labels, ['Confirmed', 'Preparing', 'On The Way', 'Delivered']);
      expect(o.trackingSteps.current, 2);
      expect(order(deliveryOrderJson(status: 'confirmed')).trackingSteps.current, 0);
      expect(order(deliveryOrderJson(status: 'paid')).trackingSteps.current, -1);
      expect(order(deliveryOrderJson(status: 'completed')).trackingSteps.finished, isTrue);
    });
  });

  group('impact', () {
    test('is net of what was reversed by a refund', () {
      final o = order(orderJson(
          status: 'completed',
          impact: {'kg': 2.0, 'co2e': 4.0, 'meals': 4, 'reversedFraction': 0.5}));
      expect(o.rescuedKg, 1.0);
      expect(o.co2eKg, 2.0);
      expect(o.rescuedMeals, 2);
    });

    test('is null until the server has written it', () {
      expect(order().rescuedKg, isNull);
      expect(order(orderJson(status: 'completed', impact: {'kg': 0, 'co2e': 0})).co2eKg, isNull);
    });
  });

  group('history filters', () {
    final now = DateTime(2026, 11, 22, 14);
    final past = [
      order(orderJson(
          id: 'a', status: 'completed', shop: 'Inzora Rooftop Cafe', number: 'ORD-1',
          createdAt: DateTime(2026, 11, 21, 18))),
      order(orderJson(
          id: 'b', status: 'completed', shop: 'Brioche Bakery Kigali', number: 'ORD-2',
          createdAt: DateTime(2026, 10, 12, 17))),
      order(orderJson(
          id: 'c', status: 'cancelled', shop: 'Simba Supermarket', number: 'ORD-3',
          createdAt: DateTime(2026, 10, 8, 16))),
    ];

    test('search matches the shop name or order number, ignoring case', () {
      expect(matchingQuery(past, 'inzora').map((o) => o.id), ['a']);
      expect(matchingQuery(past, 'ORD-3').map((o) => o.id), ['c']);
      expect(matchingQuery(past, '  ').length, 3);
      expect(matchingQuery(past, 'nothing'), isEmpty);
    });

    test('status chips', () {
      expect(filterPast(past, status: PastStatus.completed, now: now).map((o) => o.id), ['a', 'b']);
      expect(filterPast(past, status: PastStatus.cancelled, now: now).map((o) => o.id), ['c']);
      expect(filterPast(past, now: now).length, 3);
    });

    test('date range chips', () {
      expect(filterPast(past, range: DateRange.week, now: now).map((o) => o.id), ['a']);
      // 12 Oct and 8 Oct are 41 and 45 days before 22 Nov.
      expect(filterPast(past, range: DateRange.month, now: now).map((o) => o.id), ['a']);
      expect(filterPast(past, range: DateRange.quarter, now: now).map((o) => o.id), ['a', 'b', 'c']);
      expect(filterPast(past, range: DateRange.any, now: now).length, 3);
    });

    test('an order with no date is kept by a date range', () {
      final undated = order({...orderJson(status: 'completed'), 'createdAt': null});
      expect(filterPast([undated], range: DateRange.week, now: now), hasLength(1));
    });

    test('meals rescued add up and round', () {
      final a = order(orderJson(status: 'completed', impact: {'meals': 3.4}));
      final b = order(orderJson(status: 'completed', impact: {'meals': 2.4}));
      expect(mealsRescued([a, b, order()]), 6);
      expect(mealsRescued([order()]), 0);
    });
  });

  group('reorder', () {
    final now = kNow;
    Listing live(String id, {int quantity = 5, Duration endsIn = const Duration(hours: 2)}) =>
        Listing.fromJson(listingJson(id, 'Item $id', quantity: quantity, endsIn: endsIn));

    test('adds what is still on offer and counts what is gone', () {
      final plan = planReorder(order(), [live('l1')], now);
      expect(plan.available.map((l) => l.listing.id), ['l1']);
      expect(plan.available.single.quantity, 1);
      expect(plan.missing, 1);
      expect(plan.isEmpty, isFalse);
    });

    test('never asks for more than the shop has left', () {
      final o = order(orderJson(items: [orderItem('l1', 'Loaf', 1800, 4)]));
      final plan = planReorder(o, [live('l1', quantity: 2)], now);
      expect(plan.available.single.quantity, 2);
    });

    test('a sold-out or ended deal is missing', () {
      final plan = planReorder(
        order(),
        [live('l1', quantity: 0), live('l2', endsIn: const Duration(minutes: -5))],
        now,
      );
      expect(plan.isEmpty, isTrue);
      expect(plan.missing, 2);
    });
  });

  group('Listing extras (dietary, ingredients, limit, delivery)', () {
    Listing parse(Map<String, dynamic> extra) =>
        Listing.fromJson({...listingJson('l1', 'Loaf'), ...extra});

    test('read from the server', () {
      final l = parse({
        'dietary': ['vegan', 'halal'],
        'ingredients': '  Flour, water  ',
        'limitPerCustomer': 3,
        'fulfillment': 'delivery',
      });
      expect(l.dietary, ['vegan', 'halal']);
      expect(l.ingredients, 'Flour, water');
      expect(l.limitPerCustomer, 3);
      expect(l.offersDelivery, isTrue);
      expect(l.isVegetarian, isTrue); // vegan is vegetarian
    });

    test('an old listing has none of them', () {
      final l = parse({});
      expect(l.dietary, isEmpty);
      expect(l.ingredients, isNull);
      expect(l.limitPerCustomer, isNull);
      expect(l.offersDelivery, isFalse);
      expect(l.isVegetarian, isFalse);
    });

    test('odd values are ignored, not trusted', () {
      final l = parse({'dietary': 'vegan', 'ingredients': '   ', 'limitPerCustomer': 0});
      expect(l.dietary, isEmpty);
      expect(l.ingredients, isNull);
      expect(l.limitPerCustomer, isNull);
    });

    test('the most per cart is the stock, or the limit when lower', () {
      expect(parse({'limitPerCustomer': 2}).maxPerCart, 2);
      expect(parse({'limitPerCustomer': 50}).maxPerCart, 5);
      expect(parse({}).maxPerCart, 5);
      expect(parse({'inventory': {'quantity': 0}, 'limitPerCustomer': 2}).maxPerCart, 0);
    });

    test('survive a round trip through the saved cart', () {
      final l = parse({
        'dietary': ['halal'],
        'ingredients': 'Rice',
        'limitPerCustomer': 4,
        'fulfillment': 'delivery',
      });
      final back = Listing.fromJson(l.toJson());
      expect(back.dietary, ['halal']);
      expect(back.ingredients, 'Rice');
      expect(back.limitPerCustomer, 4);
      expect(back.fulfillment, 'delivery');
    });
  });
}
