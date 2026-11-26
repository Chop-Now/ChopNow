import 'package:chopnow/core/api/api_endpoints.dart';
import 'package:chopnow/features/home/browse_map_screen.dart';
import 'package:chopnow/features/home/browse_screen.dart';
import 'package:chopnow/features/home/discovery_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/discovery_kit.dart';
import '../helpers/fake_dio_adapter.dart';
import '../helpers/fake_secure_storage.dart';
import '../helpers/load_fonts.dart';
import '../helpers/orders_host.dart';
import '../helpers/orders_kit.dart';
import '../helpers/screen_harness.dart';

/// The Browse map at every supported phone size and at 130% text, with long
/// shop names. The map does not scroll, so these use the phone's real height.

late List<Map<String, dynamic>> _deals;
bool _fail = false;

List<Map<String, dynamic>> _longShops() => [
      for (var i = 0; i < 4; i++)
        listingJson('l$i', 'Artisanal Sourdough Loaf with Rosemary and Sea Salt',
            shop: 'The Very Long Named Brioche Bakery & Patisserie Cafe Kigali Heights $i',
            shopId: 'b$i',
            street: 'Nyarutarama Extension Sector, KG 9 Ave Plot 1234',
            price: 1800,
            original: 12000,
            distance: 12.5 + i,
            shopPoint: [30.05 + i * 0.01, -1.95 + i * 0.005],
            shopType: 'juice_bar',
            shopRating: 4.9,
            shopReviews: 12345),
    ];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBrandFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    _deals = [];
    _fail = false;
    installFakeApi(extra: (o) {
      if (o.method == 'GET' && o.path == AppEndpoints.listings) {
        return _fail
            ? const FakeResponse(500, {'message': 'down'})
            : FakeResponse(200, {'listings': _deals});
      }
      return null;
    });
  });
  tearDown(FakeSecureStorage.uninstall);

  final cases = <String, void Function()>{
    'two shops': () => _deals = [
          listingJson('a', 'Sourdough', shopPoint: const [30.09, -1.95], shopType: 'bakery', shopRating: 4.8, shopReviews: 140),
          listingJson('v', 'Avocados', shop: 'Kimironko Farmers Market', shopId: 'b2', category: 'fruit-veg', shopPoint: const [30.126, -1.938], shopType: 'grocery'),
        ],
    'long names and big numbers': () => _deals = _longShops(),
    'one shop': () => _deals = [
          listingJson('a', 'Sourdough', shopPoint: const [30.09, -1.95], shopType: 'bakery'),
        ],
    'nothing on the map': () => _deals = [listingJson('a', 'Sourdough')],
    'error': () => _fail = true,
  };

  for (final c in cases.entries) {
    for (final size in phoneSizes.entries) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets('map ${c.key} @ ${size.key} text x$scale', (t) async {
          c.value();
          await pumpOrderScreen(t, const BrowseMapScreen(showTiles: false), Nav(),
              signedIn: false,
              size: size.value,
              scale: scale,
              overrides: [currentPositionProvider.overrideWith((ref) async => null)],
              extraMarks: const ['/browse']);
          await settle(t);
          expect(t.takeException(), isNull);
          await closeOrderSocket(t);
        });
      }
    }
  }

  for (final size in phoneSizes.entries) {
    for (final scale in const [1.0, 1.3]) {
      testWidgets('browse with the Map switch @ ${size.key} text x$scale', (t) async {
        await pumpOrderScreen(t, const BrowseScreen(), Nav(),
            signedIn: false,
            size: Size(size.value.width, 3200),
            scale: scale,
            overrides: [currentPositionProvider.overrideWith((ref) async => null)],
            extraMarks: const ['/browse/map', '/browse/category']);
        await settle(t);
        expect(t.takeException(), isNull);
        await closeOrderSocket(t);
      });
    }
  }
}
