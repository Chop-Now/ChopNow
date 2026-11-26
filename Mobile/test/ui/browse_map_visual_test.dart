@Tags(['golden'])
library;

import 'package:chopnow/core/api/api_endpoints.dart';
import 'package:chopnow/features/home/browse_map_screen.dart';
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

/// A picture of the Browse map, to put next to the Stitch design. The map
/// pictures (tiles) come from the internet, so the background is plain here.
///
///   flutter test --run-skipped --tags golden --update-goldens test/ui/browse_map_visual_test.dart
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBrandFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    installFakeApi(extra: (o) {
      if (o.method == 'GET' && o.path == AppEndpoints.listings) {
        return FakeResponse(200, {
          'listings': [
            listingJson('a1', 'Artisanal Sourdough', shop: 'Brioche Bakery', shopId: 'b1', price: 1800, original: 3300, distance: 1.2, shopPoint: const [30.0900, -1.9500], shopType: 'bakery', shopRating: 4.8, shopReviews: 140),
            listingJson('b1', 'Pastries', shop: 'Baso Patissier', shopId: 'b2', street: 'Kiyovu', price: 2500, original: 5000, distance: 0.9, shopPoint: const [30.0610, -1.9420], shopType: 'bakery', shopRating: 4.9, shopReviews: 98),
            listingJson('c1', 'Coffee', shop: 'Inzora Cafe', shopId: 'b3', street: 'Kacyiru', price: 1200, original: 2400, distance: 2.1, shopPoint: const [30.0700, -1.9300], shopType: 'cafe'),
          ],
        });
      }
      return null;
    });
  });
  tearDown(FakeSecureStorage.uninstall);

  testWidgets('map', (t) async {
    await pumpOrderScreen(t, BrowseMapScreen(showTiles: false, clock: () => kNow), Nav(),
        signedIn: false,
        size: const Size(390, 844),
        overrides: [currentPositionProvider.overrideWith((ref) async => null)],
        extraMarks: const ['/browse']);
    await settle(t);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/flow3_browse_map.png'));
    await closeOrderSocket(t);
  });
}
