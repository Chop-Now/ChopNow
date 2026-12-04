import 'dart:async';

import 'package:chopnow/core/api/api_endpoints.dart';
import 'package:chopnow/features/home/browse_map_screen.dart';
import 'package:chopnow/features/home/browse_screen.dart';
import 'package:chopnow/features/home/discovery_providers.dart';
import 'package:chopnow/ui/widgets/cn_shop_pin.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/discovery_kit.dart';
import '../helpers/fake_dio_adapter.dart';
import '../helpers/fake_secure_storage.dart';
import '../helpers/load_fonts.dart';
import '../helpers/orders_host.dart';

/// The Browse map view (Stitch flow 3): a pin and a card for each shop that has
/// a real map point.

late List<Map<String, dynamic>> _deals;
FutureOr<FakeResponse?> Function(RequestOptions)? _override;
late List<RequestOptions> _calls;
late Nav _nav;

List<Map<String, dynamic>> _shops() => [
      listingJson('a1', 'Artisanal Sourdough',
          shop: 'Brioche Bakery', shopId: 'b1', price: 2400, original: 6000,
          shopPoint: const [30.0900, -1.9500], shopType: 'bakery',
          shopRating: 4.8, shopReviews: 140, distance: 1.2),
      listingJson('a2', 'Butter Croissants',
          shop: 'Brioche Bakery', shopId: 'b1', price: 1800, original: 3600,
          shopPoint: const [30.0900, -1.9500], shopType: 'bakery',
          shopRating: 4.8, shopReviews: 140, distance: 1.2),
      listingJson('v1', 'Hass Avocados',
          shop: 'Kimironko Farmers Market', shopId: 'b2', category: 'fruit-veg',
          price: 1500, original: 4500, street: 'Kimironko, KG 11 Ave',
          shopPoint: const [30.1260, -1.9380], shopType: 'grocery', distance: 3.4),
      // No map point: never drawn.
      listingJson('x1', 'Mystery Meal', shop: 'Unlocated Cafe', shopId: 'b3',
          category: 'meals', distance: 2.0),
    ];

/// The shop's name on its card (the swipeable strip), not on the map.
Finder inCard(String s) => find.descendant(of: find.byType(PageView), matching: find.text(s));

/// The shop's name drawn under its pin on the map.
Finder onMap(String s) => find.descendant(of: find.byType(CnShopPin), matching: find.text(s));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBrandFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    _deals = _shops();
    _override = null;
    _nav = Nav();
    _calls = installFakeApi(extra: (o) async {
      final custom = await _override?.call(o);
      if (custom != null) return custom;
      if (o.method == 'GET' && o.path == AppEndpoints.listings) {
        return FakeResponse(200, {'listings': _deals});
      }
      return null;
    });
  });
  tearDown(FakeSecureStorage.uninstall);

  Future<void> open(WidgetTester t, {Size size = const Size(390, 844)}) async {
    await pumpOrderScreen(t, BrowseMapScreen(showTiles: false, clock: () => kNow), _nav,
        signedIn: false,
        size: size,
        overrides: [currentPositionProvider.overrideWith((ref) async => null)],
        extraMarks: const ['/browse']);
    await settle(t);
  }

  testWidgets('a pin for each shop with a real point, and a card for the nearest', (t) async {
    await open(t);
    expect(find.byType(FlutterMap), findsOneWidget);
    // Two shops have a real point; the one with none is never drawn.
    expect(find.byType(CnShopPin), findsNWidgets(2));
    expect(find.text('Unlocated Cafe'), findsNothing);
    // At the opening zoom only the chosen shop is named, the others are bare pins.
    expect(onMap('Brioche Bakery'), findsOneWidget);
    expect(onMap('Kimironko Farmers Market'), findsNothing);
    expect(inCard('Brioche Bakery'), findsOneWidget);
    expect(inCard('Kimironko Farmers Market'), findsNothing);
    expect(find.text('View Store'), findsOneWidget);
    await closeOrderSocket(t);
  });

  testWidgets('the card says what the shop is, how far, how many deals and the pickup', (t) async {
    await open(t);
    expect(find.text('BAKERY · 1.2 KM'), findsOneWidget);
    expect(find.textContaining('2 deals · Pickup'), findsOneWidget);
    expect(find.text('BB'), findsOneWidget); // the round badge
    await closeOrderSocket(t);
  });

  testWidgets('tapping a pin moves the card to that shop', (t) async {
    final h = t.ensureSemantics();
    await open(t);
    await t.tap(find.bySemanticsLabel(RegExp('^Kimironko Farmers Market, from')));
    await settle(t);
    expect(inCard('Kimironko Farmers Market'), findsOneWidget);
    expect(inCard('Brioche Bakery'), findsNothing);
    // The chosen pin takes the name.
    expect(onMap('Kimironko Farmers Market'), findsOneWidget);
    expect(onMap('Brioche Bakery'), findsNothing);
    expect(find.textContaining('1 deal · Pickup'), findsOneWidget);
    h.dispose();
    await closeOrderSocket(t);
  });

  testWidgets('swiping the card moves to the next shop', (t) async {
    await open(t);
    await t.fling(inCard('Brioche Bakery'), const Offset(-400, 0), 1500);
    await settle(t);
    expect(inCard('Kimironko Farmers Market'), findsOneWidget);
    expect(inCard('Brioche Bakery'), findsNothing);
    await closeOrderSocket(t);
  });

  testWidgets('View Store opens the store', (t) async {
    await open(t);
    await t.tap(find.text('View Store'));
    await settle(t);
    expect(_nav.last, '/business/b1/profile');
    await closeOrderSocket(t);
  });

  testWidgets('a category chip narrows the shops', (t) async {
    await open(t);
    await tapIt(t, find.text('Organic Veggies'));
    expect(inCard('Kimironko Farmers Market'), findsOneWidget);
    expect(inCard('Brioche Bakery'), findsNothing);
    await tapIt(t, find.text('All'));
    expect(inCard('Brioche Bakery'), findsOneWidget);
    await closeOrderSocket(t);
  });

  testWidgets('List goes back to Browse, the search pill opens Search', (t) async {
    await open(t);
    await tapIt(t, find.text('Search vendors or food...'));
    expect(_nav.last, '/search');
    await open(t);
    await tapIt(t, find.text('List'));
    expect(_nav.last, '/browse');
    await closeOrderSocket(t);
  });

  testWidgets('without location, the locate buttons say so', (t) async {
    final h = t.ensureSemantics();
    await open(t);
    await t.tap(find.bySemanticsLabel('Center on my location'));
    await t.pump();
    expect(find.text('Turn on location to see where you are.'), findsOneWidget);
    h.dispose();
    await closeOrderSocket(t);
  });

  testWidgets('no shop with a map point: says so and points to List', (t) async {
    _deals = [listingJson('x1', 'Mystery Meal', shopId: 'b3', distance: 2.0)];
    await open(t);
    expect(find.text('No vendors on the map yet'), findsOneWidget);
    expect(find.textContaining('switch to List'), findsOneWidget);
    await closeOrderSocket(t);
  });

  testWidgets('a failed load can be retried', (t) async {
    var fail = true;
    _override = (o) => (o.path == AppEndpoints.listings && fail)
        ? const FakeResponse(500, {'message': 'down'})
        : null;
    await open(t);
    expect(find.text("We couldn't load vendors"), findsOneWidget);

    fail = false;
    await tapIt(t, find.text('Try again'));
    expect(inCard('Brioche Bakery'), findsOneWidget);
    expect(_calls.where((c) => c.path == AppEndpoints.listings).length, greaterThanOrEqualTo(2));
    await closeOrderSocket(t);
  });

  testWidgets('Browse has a Map switch that opens the map', (t) async {
    await pumpOrderScreen(t, const BrowseScreen(), _nav,
        signedIn: false,
        overrides: [currentPositionProvider.overrideWith((ref) async => null)],
        extraMarks: const ['/browse/map', '/browse/category']);
    await settle(t);
    expect(find.text('Map'), findsOneWidget);
    await tapIt(t, find.text('Map'));
    expect(_nav.last, '/browse/map');
    await closeOrderSocket(t);
  });

  group('text helpers', () {

    test('the badge has two letters', () {
      expect(shopInitials('Kimihurura Bakehouse'), 'KB');
      expect(shopInitials('inzozi'), 'I');
      expect(shopInitials('  '), '?');
    });

    test('the pickup summary is short and reads naturally', () {
      DateTime at(int h, [int m = 0]) => DateTime(2026, 12, 3, h, m);
      expect(pickupSummary(at(18), at(20)), 'Pickup 6 to 8pm');
      expect(pickupSummary(at(11), at(14)), 'Pickup 11am to 2pm');
      expect(pickupSummary(at(17, 30), at(19, 45)), 'Pickup 5:30 to 7:45pm');
      expect(pickupSummary(null, at(20)), 'Pickup until 8pm');
      expect(pickupSummary(at(18), null), isNull);
      // A window that spans days names its days instead of reading like one evening.
      expect(
        pickupSummary(DateTime(2026, 12, 3, 19, 49), DateTime(2026, 12, 30, 19, 49),
            now: DateTime(2026, 12, 4, 14)),
        'Pickup until Wed 30 Dec, 7:49pm',
      );
    });
  });
}
