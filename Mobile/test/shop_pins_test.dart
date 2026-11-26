import 'package:chopnow/core/models/listing_model.dart';
import 'package:chopnow/core/utils/shop_pins.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/discovery_kit.dart';

Listing deal(
  String id, {
  String shopId = 'b1',
  String shop = 'Brioche Bakery',
  double price = 2400,
  double original = 6000,
  double? distance = 0.8,
  List<double>? point = const [30.0900, -1.9500],
  String? type = 'bakery',
  double? rating = 4.8,
  int reviews = 140,
  Duration endsIn = const Duration(hours: 1),
}) =>
    Listing.fromJson(listingJson(
      id,
      'Deal $id',
      shop: shop,
      shopId: shopId,
      price: price,
      original: original,
      distance: distance,
      shopPoint: point,
      shopType: type,
      shopRating: rating,
      shopReviews: reviews,
      endsIn: endsIn,
    ));

void main() {
  group('which shops get a pin', () {
    test('a shop with a real point in Rwanda does', () {
      final pins = shopPins([deal('a')]);
      expect(pins, hasLength(1));
      expect(pins.single.lat, -1.95);
      expect(pins.single.lng, 30.09);
      expect(pins.single.name, 'Brioche Bakery');
      expect(pins.single.type, 'bakery');
    });

    test('no point, a malformed point, or one outside Rwanda: no pin', () {
      expect(shopPins([deal('a', point: null)]), isEmpty);
      expect(shopPins([deal('a', point: const [30.09])]), isEmpty);
      expect(shopPins([deal('a', point: const [0, 0])]), isEmpty);
      expect(shopPins([deal('a', point: const [3.38, 6.52])]), isEmpty); // Lagos
    });

    test('the made-up fallback the app once saved is not a place', () {
      expect(shopPins([deal('a', point: const [30.0619, -1.9403])]), isEmpty);
      expect(shopPins([deal('a', point: const [30.0619, -1.9441])]), isEmpty);
    });

    test('a listing with no shop id is skipped', () {
      expect(shopPins([deal('a', shopId: '')]), isEmpty);
    });
  });

  group('one pin per shop', () {
    final pins = shopPins([
      deal('a', price: 2400, original: 6000, endsIn: const Duration(hours: 1)),
      deal('b', price: 1800, original: 2000, endsIn: const Duration(hours: 3)),
      deal('c', price: 3000, original: 6000, endsIn: const Duration(minutes: 30)),
    ]);

    test('deals are counted together', () {
      expect(pins, hasLength(1));
      expect(pins.single.deals, 3);
    });

    test('the cheapest price and the biggest discount win', () {
      expect(pins.single.fromPrice, 1800);
      expect(pins.single.maxDiscount, 60); // 2400 of 6000 = 60% off
    });

    test('the window runs from the earliest start to the latest end', () {
      final p = pins.single;
      expect(p.until!.difference(p.from!).inHours, greaterThanOrEqualTo(3));
    });
  });

  group('rating, order and labels', () {
    test('no reviews means no rating is shown', () {
      expect(shopPins([deal('a', rating: 0, reviews: 0)]).single.rating, isNull);
      expect(shopPins([deal('a', rating: null)]).single.rating, isNull);
      final p = shopPins([deal('a', rating: 4.8, reviews: 140)]).single;
      expect(p.rating, 4.8);
      expect(p.ratingCount, 140);
    });

    test('nearest first, then by name when there is no distance', () {
      final pins = shopPins([
        deal('a', shopId: 'far', shop: 'Far Shop', distance: 5.0),
        deal('b', shopId: 'near', shop: 'Near Shop', distance: 0.9),
        deal('c', shopId: 'nodist', shop: 'A Shop', distance: null),
      ]);
      expect(pins.map((p) => p.businessId), ['near', 'far', 'nodist']);

      final unknown = shopPins([
        deal('a', shopId: 'z', shop: 'Zed', distance: null),
        deal('b', shopId: 'a', shop: 'Alpha', distance: null),
      ]);
      expect(unknown.map((p) => p.name), ['Alpha', 'Zed']);
    });

    test('words on the card', () {
      expect(shopTypeLabel('bakery'), 'Bakery');
      expect(shopTypeLabel('juice_bar'), 'Juice Bar');
      expect(shopTypeLabel(''), 'Shop');
      expect(distanceLabel(1.24), '1.2 km');
      expect(distanceLabel(0.85), '850 m');
      expect(dealsLabel(1), '1 surplus deal');
      expect(dealsLabel(4), '4 surplus deals');
    });
  });
}
