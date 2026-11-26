import 'package:chopnow/core/utils/delivery_spot.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Server order: [longitude, latitude]. Kimironko, Kigali.
  const kigali = <double>[30.1260, -1.9500];

  group('deliverySpotProblem', () {
    test('a real Kigali point is fine', () {
      expect(deliverySpotProblem(kigali), isNull);
      expect(deliverySpotFrom(kigali), isNotNull);
    });

    test('no coordinates at all is refused', () {
      expect(deliverySpotProblem(null), isNotNull);
      expect(deliverySpotProblem(const []), isNotNull);
      expect(deliverySpotProblem(const [30.1]), isNotNull);
      expect(deliverySpotFrom(null), isNull);
    });

    test('0,0 and non-numbers are refused', () {
      expect(deliverySpotProblem(const [0, 0]), isNotNull);
      expect(deliverySpotProblem(const [double.nan, -1.9]), isNotNull);
      expect(deliverySpotProblem(const [30.1, double.infinity]), isNotNull);
    });

    test('the old "pretend it is Kigali" fallback point is never treated as a real address', () {
      // The app used to save exactly this point when an address could not be found.
      expect(deliverySpotProblem(legacyFallbackCoordinates), contains('never located'));
      expect(deliverySpotFrom(legacyFallbackCoordinates), isNull);
    });

    test('a point outside Rwanda is refused', () {
      expect(deliverySpotProblem(const [36.8219, -1.2921]), contains('outside Rwanda')); // Nairobi
      expect(deliverySpotProblem(const [-0.1276, 51.5072]), contains('outside Rwanda')); // London
    });

    test('the edges of Rwanda are inside', () {
      expect(deliverySpotProblem(const [29.0, -2.5]), isNull);
      expect(deliverySpotProblem(const [30.9, -1.1]), isNull);
    });
  });

  group('buildDeliveryDetails (the shape the server reads)', () {
    test('a courier note is sent trimmed, capped at 200 characters, and only when given', () {
      final withNote = buildDeliveryDetails(
        addressText: 'x',
        coordinates: kigali,
        instructions: '  Blue gate, call on arrival  ',
      )!;
      expect(withNote['instructions'], 'Blue gate, call on arrival');

      final long = buildDeliveryDetails(
        addressText: 'x',
        coordinates: kigali,
        instructions: 'a' * 500,
      )!;
      expect((long['instructions'] as String).length, 200);

      for (final blank in [null, '', '   ']) {
        final d = buildDeliveryDetails(addressText: 'x', coordinates: kigali, instructions: blank)!;
        expect(d.containsKey('instructions'), isFalse);
      }
    });

    test('builds address, a lat/lng spot and the rider phone in +250 form', () {
      final d = buildDeliveryDetails(
        addressText: 'KG 11 Ave, Kigali',
        coordinates: kigali,
        recipientPhone: '0788 123 456',
        recipientName: ' Amina Uwase ',
      )!;
      expect(d['address'], 'KG 11 Ave, Kigali');
      expect(d['location'], {'lat': -1.95, 'lng': 30.126});
      expect(d['recipientPhone'], '+250788123456');
      expect(d['recipientName'], 'Amina Uwase');
    });

    test('a quote needs no phone, and none is sent', () {
      final d = buildDeliveryDetails(addressText: 'x', coordinates: kigali)!;
      expect(d.containsKey('recipientPhone'), isFalse);
      expect(d.containsKey('recipientName'), isFalse);
    });

    test('an invalid phone is left out rather than sent as junk', () {
      final d = buildDeliveryDetails(
          addressText: 'x', coordinates: kigali, recipientPhone: '12345')!;
      expect(d.containsKey('recipientPhone'), isFalse);
    });

    test('returns null (so nothing is sent) when there is no real spot', () {
      expect(buildDeliveryDetails(addressText: 'x', coordinates: null), isNull);
      expect(
          buildDeliveryDetails(
              addressText: 'x', coordinates: legacyFallbackCoordinates),
          isNull);
    });
  });

  group('recipientPhoneProblem', () {
    test('asks for a number when empty', () {
      expect(recipientPhoneProblem(''), contains('add a phone number'));
      expect(recipientPhoneProblem(null), contains('add a phone number'));
    });
    test('explains a number that is not a Rwandan mobile', () {
      expect(recipientPhoneProblem('12345'), contains('Rwandan mobile'));
      expect(recipientPhoneProblem('+254788123456'), contains('Rwandan mobile'));
    });
    test('accepts a good number', () {
      expect(recipientPhoneProblem('0788 123 456'), isNull);
      expect(recipientPhoneProblem('+250 788 123 456'), isNull);
    });
  });

  group('shopLocationProblem (the shop pin: the courier collects from it)', () {
    test('a real Kigali point is fine', () {
      expect(shopLocationProblem(kigali), isNull);
    });

    test('nothing, zero or non-numbers: asks the shop to set it, in the same words as the server', () {
      const message =
          'Please set your shop location on the map (or tap "Use my current location").';
      expect(shopLocationProblem(null), message);
      expect(shopLocationProblem(const []), message);
      expect(shopLocationProblem(const [0, 0]), message);
      expect(shopLocationProblem(const [double.nan, -1.9]), message);
    });

    test('the old made-up shop point is never accepted (a courier would go to the wrong place)', () {
      expect(shopLocationProblem(legacyShopFallbackCoordinates), contains('never set'));
      // The customer-address fallback is just as fake.
      expect(shopLocationProblem(legacyFallbackCoordinates), contains('never set'));
    });

    test('outside Rwanda is refused with the same wording as the server', () {
      expect(shopLocationProblem(const [36.8219, -1.2921]),
          'That location is outside Rwanda. Please set where your shop really is.');
    });

    test('the old made-up shop point also stops a customer address', () {
      expect(deliverySpotProblem(legacyShopFallbackCoordinates), contains('never located'));
    });
  });

  group('pickShopLocation (never a stale or guessed pin)', () {
    Future<List<double>?> neverCalled(String _) async =>
        throw StateError('lookup must not run');

    test('keeps the GPS/on-file point while the address text is unchanged', () async {
      final got = await pickShopLocation(
        current: kigali,
        currentFor: 'KG 11 Ave',
        typedAddress: ' KG 11 Ave ',
        lookup: neverCalled,
      );
      expect(got, kigali);
    });

    test('a point with no recorded address is kept too', () async {
      final got = await pickShopLocation(
          current: kigali, currentFor: null, typedAddress: 'anything', lookup: neverCalled);
      expect(got, kigali);
    });

    test('an edited address is looked up again; the old pin is dropped', () async {
      String? asked;
      final got = await pickShopLocation(
        current: kigali,
        currentFor: 'KG 11 Ave',
        typedAddress: 'KN 3 Rd',
        lookup: (a) async {
          asked = a;
          return const [29.74, -2.60];
        },
      );
      expect(asked, 'KN 3 Rd');
      expect(got, const [29.74, -2.60]);
    });

    test('an address that cannot be found gives null, not a default', () async {
      final got = await pickShopLocation(
        current: null,
        currentFor: null,
        typedAddress: 'Nowhere Street',
        lookup: (_) async => null,
      );
      expect(got, isNull);
      expect(shopLocationProblem(got), isNotNull);
    });

    test('no point and no address: nothing to look up', () async {
      final got = await pickShopLocation(
          current: null, currentFor: null, typedAddress: '   ', lookup: neverCalled);
      expect(got, isNull);
    });

    test('an edited address that cannot be found does NOT fall back to the old pin', () async {
      final got = await pickShopLocation(
        current: kigali,
        currentFor: 'KG 11 Ave',
        typedAddress: 'Somewhere else',
        lookup: (_) async => null,
      );
      expect(got, isNull);
    });
  });
}
