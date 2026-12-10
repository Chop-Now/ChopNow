import 'package:flutter_test/flutter_test.dart';

import 'package:chopnow/core/utils/vendor_dashboard.dart' show kigaliTime;
import 'package:chopnow/core/utils/vendor_listing.dart';

Map<String, dynamic> l({
  String status = 'active',
  int qty = 4,
  String unit = 'loaves',
  String? from,
  String? until,
  String title = 'Sourdough Loaf',
  String category = 'baked-goods',
  String created = '2026-11-26T08:00:00Z',
}) =>
    {
      '_id': 'abc1234567890def',
      'title': title,
      'category': category,
      'status': status,
      'createdAt': created,
      'pricing': {'price': 1800, 'originalPrice': 4500},
      'inventory': {'quantity': qty, 'unit': unit},
      'timeWindow': {
        'availableFrom': from ?? '2026-11-26T08:00:00Z',
        'availableUntil': until ?? '2026-11-26T17:00:00Z',
      },
    };

void main() {
  // 12:00 UTC = 14:00 in Kigali.
  final now = DateTime.utc(2026, 11, 26, 12);

  group('tabs', () {
    test('each status lands under its chip', () {
      expect(tabOf(l(status: 'draft'), now), ListingTab.draft);
      expect(tabOf(l(status: 'inactive'), now), ListingTab.paused);
      expect(tabOf(l(status: 'sold_out'), now), ListingTab.soldOut);
      expect(tabOf(l(status: 'expired'), now), ListingTab.expired);
      expect(tabOf(l(), now), ListingTab.active);
      expect(tabOf(l(status: 'deleted'), now), isNull);
    });

    test('an active listing past its window, or with no stock, is not Active', () {
      expect(tabOf(l(until: '2026-11-26T11:00:00Z'), now), ListingTab.expired);
      expect(tabOf(l(qty: 0), now), ListingTab.soldOut);
    });

    test('counts cover every chip and All', () {
      final c = tabCounts([l(), l(), l(status: 'draft'), l(qty: 0), l(status: 'deleted')], now);
      expect(c[ListingTab.all], 4);
      expect(c[ListingTab.active], 2);
      expect(c[ListingTab.draft], 1);
      expect(c[ListingTab.soldOut], 1);
      expect(c[ListingTab.expired], 0);
    });

    test('visibleListings filters by chip and search words, newest first', () {
      final a = l(title: 'Butter Croissant Box', created: '2026-11-25T08:00:00Z');
      final b = l(title: 'Sourdough Loaf', created: '2026-11-26T08:00:00Z');
      final c = l(title: 'Mango Juice', category: 'beverages', status: 'sold_out', created: '2026-11-26T09:00:00Z');
      final all = [a, b, c];
      expect(visibleListings(all, ListingTab.all, '', now).map((e) => e['title']),
          ['Mango Juice', 'Sourdough Loaf', 'Butter Croissant Box']);
      expect(visibleListings(all, ListingTab.active, '', now).length, 2);
      expect(visibleListings(all, ListingTab.all, 'box butter', now).single['title'], 'Butter Croissant Box');
      // Search matches the category words too.
      expect(visibleListings(all, ListingTab.all, 'drinks', now).single['title'], 'Mango Juice');
      expect(visibleListings(all, ListingTab.all, 'zzz', now), isEmpty);
    });

    test('sorting by closing time and by stock', () {
      final a = l(title: 'A', qty: 9, until: '2026-11-26T20:00:00Z');
      final b = l(title: 'B', qty: 2, until: '2026-11-26T14:00:00Z');
      final c = l(title: 'C', qty: 5, until: '2026-11-26T16:00:00Z');
      List<Object?> titles(ListingSort s) =>
          visibleListings([a, b, c], ListingTab.all, '', now, sort: s).map((e) => e['title']).toList();
      expect(titles(ListingSort.closingSoon), ['B', 'C', 'A']);
      expect(titles(ListingSort.lowestStock), ['B', 'C', 'A']);
    });
  });

  group('card words', () {
    test('discount percent', () {
      expect(discountPercent(4500, 1800), 60);
      expect(discountPercent(5000, 2200), 56);
      expect(discountPercent(1000, 1000), isNull);
      expect(discountPercent(0, 0), isNull);
    });

    test('left label uses the unit unless it is a plain item', () {
      expect(leftLabel(l()), '4 loaves left');
      expect(leftLabel(l(unit: 'item')), '4 left');
      expect(leftLabel(l(qty: 0)), '0 left');
    });

    test('timing label reads Kigali time', () {
      // Closes 17:00 UTC = 19:00 Kigali, 3h from now.
      expect(timingLabel(l(), now), 'Closes in 5h (7:00 pm)');
      expect(timingLabel(l(until: '2026-11-26T14:15:00Z'), now), 'Closes in 2h 15m (4:15 pm)');
      expect(timingLabel(l(until: '2026-11-26T12:45:00Z'), now), 'Closes in 45m (2:45 pm)');
      expect(timingLabel(l(qty: 0), now), 'Sold out today');
      expect(timingLabel(l(from: '2026-11-26T13:05:00Z'), now), startsWith('Opens in 1h 5m'));
      expect(timingLabel(l(status: 'draft'), now), 'Not published yet');
      expect(timingLabel(l(status: 'inactive'), now), contains('Paused'));
    });

    test('clock edges: midnight and noon', () {
      expect(kigaliClock(DateTime.utc(2026, 11, 26, 22)), '12:00 am');
      expect(kigaliClock(DateTime.utc(2026, 11, 26, 10)), '12:00 pm');
    });
  });

  group('form', () {
    ListingFormProblems check({
      bool photo = true,
      String name = 'Sourdough Loaf',
      String? category = 'baked-goods',
      String description = 'Fresh from the oven this morning',
      String original = '4500',
      String offer = '1800',
      String stock = '10',
    }) =>
        step1Problems(
          hasPhoto: photo,
          name: name,
          category: category,
          description: description,
          original: original,
          offer: offer,
          stock: stock,
        );

    test('a complete form has no problems', () => expect(check().any, isFalse));

    test('each missing piece is named', () {
      final p = check(photo: false, name: '', category: null, description: '', original: '', offer: '', stock: '');
      expect(p.photo, isNotNull);
      expect(p.name, isNotNull);
      expect(p.category, isNotNull);
      expect(p.description, isNotNull);
      expect(p.original, isNotNull);
      expect(p.offer, isNotNull);
      expect(p.stock, isNotNull);
    });

    test('the offer must be below the normal price', () {
      expect(check(offer: '4500').offer, isNotNull);
      expect(check(offer: '5000').offer, isNotNull);
      expect(check(offer: '0').offer, isNull);
      expect(check(original: '4,500', offer: '1,800').any, isFalse);
    });

    test('server limits: name 3-200, description 10-500, stock >= 1', () {
      expect(check(name: 'ab').name, isNotNull);
      expect(check(name: 'a' * 201).name, isNotNull);
      expect(check(description: 'too short').description, isNotNull);
      expect(check(description: 'x' * 501).description, isNotNull);
      expect(check(stock: '0').stock, isNotNull);
      expect(check(stock: 'abc').stock, isNotNull);
    });
  });

  group('pickup window', () {
    test('window instants are Kigali wall-clock times', () {
      final w = pickupWindowFor(now, const TimeOfDayLite(17, 0), const TimeOfDayLite(19, 0));
      expect(w.from, DateTime.utc(2026, 11, 26, 15));
      expect(w.until, DateTime.utc(2026, 11, 26, 17));
    });

    test('a window from a late UTC moment still lands on the Kigali day', () {
      // 23:30 UTC is 01:30 the next day in Kigali.
      final w = pickupWindowFor(DateTime.utc(2026, 11, 26, 23, 30), const TimeOfDayLite(8, 0), const TimeOfDayLite(10, 0));
      expect(w.from, DateTime.utc(2026, 11, 27, 6));
    });

    test('a start day and a later end day make a multi-day window', () {
      final w = pickupWindowFor(
        DateTime.utc(2026, 12, 11, 10),
        const TimeOfDayLite(17, 0),
        const TimeOfDayLite(22, 0),
        endDay: DateTime.utc(2026, 12, 15, 10),
      );
      expect(w.from, DateTime.utc(2026, 12, 11, 15));
      expect(w.until, DateTime.utc(2026, 12, 15, 20));
    });

    test('day and live-for labels', () {
      final n = DateTime.utc(2026, 12, 11, 10);
      expect(dayLabel(DateTime.utc(2026, 12, 11, 15), n), 'Today, 11 Dec');
      expect(dayLabel(DateTime.utc(2026, 12, 12, 15), n), 'Tomorrow, 12 Dec');
      expect(dayLabel(DateTime.utc(2026, 12, 15, 15), n), 'Tue 15 Dec');
      expect(liveForLabel(DateTime.utc(2026, 12, 11, 15), DateTime.utc(2026, 12, 11, 20)), '5-hour window');
      expect(liveForLabel(DateTime.utc(2026, 12, 11, 15), DateTime.utc(2026, 12, 15, 20)), 'Live for 4 days, 5 hours');
      expect(liveForLabel(DateTime.utc(2026, 12, 11, 15), DateTime.utc(2026, 12, 11, 15)), '');
    });

    test('window line names both ends when the window runs for days', () {
      final n = DateTime.utc(2026, 12, 11, 8);
      expect(windowLine(DateTime.utc(2026, 12, 11, 15), DateTime.utc(2026, 12, 11, 17), n),
          'Pickup today, 5:00 PM – 7:00 PM');
      expect(windowLine(DateTime.utc(2026, 12, 10, 22), DateTime.utc(2026, 12, 15, 17), n),
          'Live today, 12:00 AM until Tue 15 Dec, 7:00 PM');
      expect(windowLine(DateTime.utc(2026, 12, 12, 7), DateTime.utc(2026, 12, 12, 10), n),
          'Pickup tomorrow, 9:00 AM – 12:00 PM');
    });

    test('a new listing starts tomorrow once todays closing time has passed', () {
      // 23:30 Kigali, default closing 19:00: start tomorrow.
      final late = DateTime.utc(2026, 12, 11, 21, 30);
      final d = defaultStartDay(late, const TimeOfDayLite(19, 0));
      expect(kigaliTime(d).day, 12);
      // 10:00 Kigali: today.
      final morning = DateTime.utc(2026, 12, 11, 8);
      expect(kigaliTime(defaultStartDay(morning, const TimeOfDayLite(19, 0))).day, 11);
    });

    test('problems: end before start, or already over', () {
      expect(windowProblem(DateTime.utc(2026, 11, 26, 15), DateTime.utc(2026, 11, 26, 15), now), isNotNull);
      expect(windowProblem(DateTime.utc(2026, 11, 26, 8), DateTime.utc(2026, 11, 26, 10), now), contains('ended'));
      expect(windowProblem(DateTime.utc(2026, 11, 26, 15), DateTime.utc(2026, 11, 26, 17), now), isNull);
    });

    test('default window follows the time of day', () {
      expect(defaultWindow(now).from, const TimeOfDayLite(17, 0));
      // 18:30 Kigali: an hour on.
      final late = defaultWindow(DateTime.utc(2026, 11, 26, 16, 30));
      expect(late.from, const TimeOfDayLite(19, 0));
      expect(late.to, const TimeOfDayLite(21, 0));
    });

    test('time labels', () {
      expect(const TimeOfDayLite(17, 0).label, '5:00 PM');
      expect(const TimeOfDayLite(0, 5).label, '12:05 AM');
      expect(untilLabel(DateTime.utc(2026, 11, 26, 17), now), 'Today, 26 Nov 2026 at 7:00 PM');
      expect(untilLabel(DateTime.utc(2026, 11, 27, 17), now), 'Tomorrow, 27 Nov 2026 at 7:00 PM');
      expect(untilLabel(DateTime.utc(2026, 11, 30, 17), now), '30 Nov 2026 at 7:00 PM');
    });
  });

  group('payload', () {
    final from = DateTime.utc(2026, 11, 26, 15), until = DateTime.utc(2026, 11, 26, 17);
    test('create body has the business and the server field names', () {
      final p = listingPayload(
        businessId: 'b1',
        name: ' Sourdough ',
        description: ' Fresh ',
        category: 'baked-goods',
        original: 4500,
        offer: 1800,
        stock: 10,
        unit: 'loaves',
        from: from,
        until: until,
        allergens: ['Gluten'],
        dietary: ['vegetarian'],
      );
      expect(p['business'], 'b1');
      expect(p['title'], 'Sourdough');
      expect(p['pricing'], {'price': 1800, 'originalPrice': 4500, 'currency': 'RWF'});
      expect(p['inventory'], {'quantity': 10, 'unit': 'loaves'});
      expect((p['timeWindow'] as Map)['availableUntil'], '2026-11-26T17:00:00.000Z');
      expect((p['nutritionalInfo'] as Map)['allergens'], ['Gluten']);
      expect(p.containsKey('status'), isFalse);
      expect(p['fulfillment'], 'pickup');
    });

    test('delivery switch sends fulfillment delivery', () {
      final p = listingPayload(
        businessId: 'b1', name: 'Sourdough', description: 'Fresh', category: 'baked-goods',
        original: 4500, offer: 1800, stock: 10, unit: 'loaves', from: from, until: until,
        allergens: const [], dietary: const [], delivery: true,
      );
      expect(p['fulfillment'], 'delivery');
    });

    test('draft adds the status; update leaves out business and status', () {
      Map<String, dynamic> build({bool draft = false, bool forUpdate = false}) => listingPayload(
            businessId: 'b1',
            name: 'Sourdough',
            description: 'Fresh bread',
            category: 'baked-goods',
            original: 4500,
            offer: 1800,
            stock: 10,
            unit: 'items',
            from: from,
            until: until,
            allergens: const [],
            dietary: const [],
            draft: draft,
            forUpdate: forUpdate,
          );
      expect(build(draft: true)['status'], 'draft');
      final u = build(draft: true, forUpdate: true);
      expect(u.containsKey('business'), isFalse);
      expect(u.containsKey('status'), isFalse);
    });
  });

  test('listing reference is the last four characters', () {
    expect(listingReference('abc1234567890def'), '#LST-0DEF');
  });
}
