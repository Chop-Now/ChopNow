import 'package:chopnow/core/models/listing_model.dart';
import 'package:chopnow/core/utils/listing_display.dart';
import 'package:flutter_test/flutter_test.dart';

Listing _listing({
  DateTime? from,
  DateTime? until,
  double? distance,
  Map<String, dynamic>? business,
  String? category,
}) =>
    Listing(
      id: 'l1',
      title: 'Sourdough',
      description: '',
      price: 6000,
      offerPrice: 2400,
      quantity: 4,
      photos: const [],
      availableFrom: from,
      availableUntil: until,
      distance: distance,
      business: business,
      category: category,
    );

void main() {
  final now = DateTime(2026, 11, 22, 14, 0);

  group('formatRwf', () {
    test('groups thousands', () {
      expect(formatRwf(2400), 'RWF 2,400');
      expect(formatRwf(1250000), 'RWF 1,250,000');
      expect(formatRwf(0), 'RWF 0');
    });
  });

  group('endsInLabel', () {
    test('hours and minutes', () {
      final l = _listing(until: now.add(const Duration(hours: 1, minutes: 20)));
      expect(l.endsInLabel(now), 'Ends in 1h 20m');
    });
    test('whole hours drop the minutes', () {
      expect(_listing(until: now.add(const Duration(hours: 2))).endsInLabel(now),
          'Ends in 2h');
    });
    test('under an hour is minutes only', () {
      expect(_listing(until: now.add(const Duration(minutes: 45))).endsInLabel(now),
          'Ends in 45m');
    });
    test('days for far deadlines', () {
      expect(_listing(until: now.add(const Duration(days: 2, hours: 3))).endsInLabel(now),
          'Ends in 2d');
    });
    test('null when over or unknown', () {
      expect(_listing(until: now.subtract(const Duration(minutes: 1))).endsInLabel(now), isNull);
      expect(_listing().endsInLabel(now), isNull);
    });
  });

  group('endsSoon', () {
    test('within 6 hours counts, later does not', () {
      expect(_listing(until: now.add(const Duration(hours: 5))).endsSoon(now), isTrue);
      expect(_listing(until: now.add(const Duration(hours: 7))).endsSoon(now), isFalse);
      expect(_listing(until: now.subtract(const Duration(hours: 1))).endsSoon(now), isFalse);
      expect(_listing().endsSoon(now), isFalse);
    });
  });

  group('pickupLabel', () {
    test('a window reads as local 12-hour times', () {
      final from = DateTime(2026, 11, 22, 17, 0);
      final until = DateTime(2026, 11, 22, 19, 0);
      expect(_listing(from: from, until: until).pickupLabel,
          'Pickup 5:00 pm – 7:00 pm');
    });
    test('only an end time still reads well', () {
      expect(_listing(until: DateTime(2026, 11, 22, 19, 30)).pickupLabel,
          'Pickup until 7:30 pm');
    });
    test('null when there is no end', () {
      expect(_listing().pickupLabel, isNull);
    });
  });

  group('distanceLabel and whereLabel', () {
    test('metres under a kilometre, km above', () {
      expect(_listing(distance: 0.35).distanceLabel, '350 m');
      expect(_listing(distance: 0.8).distanceLabel, '800 m');
      expect(_listing(distance: 1.44).distanceLabel, '1.4 km');
      expect(_listing().distanceLabel, isNull);
    });
    test('area and distance join with a bullet', () {
      final l = _listing(
        distance: 2.1,
        business: {'name': 'Q', 'address': {'street': 'Gishushu, KG 7 Ave'}},
      );
      expect(l.areaLabel, 'Gishushu');
      expect(l.whereLabel, 'Gishushu • 2.1 km');
    });
    test('missing parts are left out, not faked', () {
      expect(_listing(distance: 2.1).whereLabel, '2.1 km');
      expect(
        _listing(business: {'name': 'Q', 'address': 'Kiyovu, Kigali'}).whereLabel,
        'Kiyovu',
      );
      expect(_listing().whereLabel, isNull);
    });
  });

  group('pickupSentence', () {
    test('a same-day window keeps the short form', () {
      final l = _listing(from: DateTime(2026, 11, 22, 17), until: DateTime(2026, 11, 22, 19));
      expect(l.pickupSentence(now), 'Pickup today, 5 to 7pm');
    });
    test('no start reads "until"', () {
      expect(_listing(until: DateTime(2026, 11, 23, 19)).pickupSentence(now), 'Pickup tomorrow until 7pm');
    });
    test('a window spanning days that is already open says "until" with the last day', () {
      final l = _listing(from: DateTime(2026, 11, 21, 19, 49), until: DateTime(2026, 12, 30, 19, 49));
      expect(l.pickupSentence(now), 'Pickup until Wed 30 Dec, 7:49pm');
    });
    test('a window spanning days that has not opened names both ends', () {
      final l = _listing(from: DateTime(2026, 11, 23, 9), until: DateTime(2026, 11, 25, 17));
      expect(l.pickupSentence(now), 'Pickup tomorrow, 9am to Wed 25 Nov, 5pm');
    });
  });

  group('pickupLabelAt', () {
    test('same-day window is unchanged', () {
      final l = _listing(from: DateTime(2026, 11, 22, 17), until: DateTime(2026, 11, 22, 19));
      expect(l.pickupLabelAt(now), 'Pickup 5:00 pm – 7:00 pm');
      expect(l.windowSpansDays, isFalse);
    });
    test('an open window spanning days names the last day', () {
      final l = _listing(from: DateTime(2026, 11, 21, 19, 49), until: DateTime(2026, 12, 30, 19, 49));
      expect(l.pickupLabelAt(now), 'Pickup until Wed 30 Dec, 7:49 pm');
      expect(l.windowSpansDays, isTrue);
    });
    test('a window that has not opened names both ends', () {
      final l = _listing(from: DateTime(2026, 11, 23, 9), until: DateTime(2026, 11, 25, 17));
      expect(l.pickupLabelAt(now), 'Pickup Mon 23 Nov, 9:00 am – Wed 25 Nov, 5:00 pm');
    });
  });

  group('categoryLabel', () {
    test('known keys and a safe default', () {
      expect(_listing(category: 'baked-goods').categoryLabel, 'Bakery');
      expect(_listing(category: 'fruit-veg').categoryLabel, 'Produce');
      expect(_listing(category: 'nonsense').categoryLabel, 'Surplus');
      expect(_listing().categoryLabel, 'Surplus');
    });
  });
}
