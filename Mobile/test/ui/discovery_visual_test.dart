@Tags(['golden'])
library;

import 'package:chopnow/core/services/auth_service.dart';
import 'package:chopnow/features/home/home_screen.dart';
import 'package:chopnow/core/api/api_endpoints.dart';
import 'package:chopnow/features/home/browse_screen.dart';
import 'package:chopnow/features/home/category_screen.dart';
import 'package:chopnow/features/home/search_screen.dart';
import 'package:chopnow/features/listings/business_profile_screen.dart';
import 'package:chopnow/features/profile/favorites_screen.dart';
import '../helpers/fake_dio_adapter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/discovery_kit.dart';
import '../helpers/fake_secure_storage.dart';
import '../helpers/load_fonts.dart';
import '../helpers/precache.dart';
import '../helpers/screen_harness.dart';

/// Visual snapshots of flow 3 (discovery) at the Stitch frame width (390).
/// Run with:
///   flutter test --run-skipped --tags golden --update-goldens test/ui/discovery_visual_test.dart
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBrandFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'chopnow_recent_searches': ['Brioche croissants', 'Fresh milk', 'Baguette', 'Kimironko mangoes'],
    });
    installFakeApi(extra: (o) {
      if (o.path == AppEndpoints.businessById('b1')) {
        return const FakeResponse(200, {
          '_id': 'b1',
          'name': 'Brioche Bakery Kigali',
          'type': 'bakery',
          'description': 'Naturally leavened loaves baked every morning.',
          'address': {'street': 'KG 9 Ave, Nyarutarama, Kigali'},
          'phone': '+250788450120',
          'rating': {'average': 4.8, 'count': 142},
          'verification': {'status': 'verified'},
        });
      }
      if (o.path == AppEndpoints.listingsByBusiness('b1')) {
        return FakeResponse(200, [
          listingJson('a', 'Artisanal Sourdough Boule (800g)', quantity: 2, endsIn: const Duration(hours: 1, minutes: 45)),
          listingJson('b', 'Butter Croissants (Box 4)', price: 2200, original: 5000, endsIn: const Duration(hours: 2)),
        ]);
      }
      if (o.path == AppEndpoints.favorites) {
        return FakeResponse(200, [
          {'_id': 'f1', 'listing': sampleDeals()[0]},
          {'_id': 'f2', 'listing': sampleDeals()[1]},
          {'_id': 'f3', 'listing': sampleDeals()[2]},
        ]);
      }
      return null;
    });
  });
  tearDown(FakeSecureStorage.uninstall);

  Future<void> settle(WidgetTester t) async {
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 50));
  }

  void snap(
    String name,
    Widget Function() screen, {
    double height = 844,
    bool signedIn = true,
    List<Override> overrides = const [],
    Future<void> Function(WidgetTester t)? act,
  }) {
    testWidgets(name, (tester) async {
      if (signedIn) await AuthService.saveAccessToken('t');
      useSurface(tester, Size(390, height));
      await tester.pumpWidget(
        hostScreen(
          initial: '/screen',
          screens: {'/screen': screen()},
          marks: const ['/search', '/impact', '/browse'],
          overrides: overrides,
        ),
      );
      await settle(tester);
      await precacheBrandImages(tester);
      await act?.call(tester);
      await settle(tester);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/discovery_$name.png'),
      );
      await closeSocket(tester);
    });
  }

  final homeOverrides = [
    listingsProvider.overrideWith((ref) async => [
          ...sampleDeals(),
          listingJson('d', 'Fresh Salad & Roasted Veggie Bowl',
              shop: 'Meze Fresh Kigali',
              shopId: 'b4',
              category: 'meals',
              price: 2800,
              original: 6000,
              distance: 1.4,
              street: 'Kimihurura',
              rating: 4.7,
              endsIn: const Duration(hours: 9)),
        ]),
    currentPositionProvider
        .overrideWith((ref) async => const UserPosition(-1.95, 30.09)),
  ];

  snap('01_home', () => HomeScreen(clock: () => kNow),
      height: 1500, overrides: homeOverrides);
  snap('01c_home_grid', () => HomeScreen(clock: () => kNow),
      height: 1900,
      overrides: homeOverrides, act: (t) async {
    await t.tap(find.bySemanticsLabel('Grid view'));
  });
  snap('01b_home_guest', () => HomeScreen(clock: () => kNow),
      height: 844, signedIn: false, overrides: homeOverrides);

  final searchOverrides = [
    listingsProvider.overrideWith((ref) async => [
          ...sampleDeals(),
          listingJson('d', 'Whole Wheat Farm Bread',
              shop: 'Farm Bread Co', shopId: 'b5', price: 1200, original: 2500,
              endsIn: const Duration(hours: 3), distance: 4.8),
          listingJson('e', 'Brioche Loaf',
              shop: 'Baso Patissier', shopId: 'b6', price: 2000, original: 4000,
              endsIn: const Duration(hours: 2), distance: 2.1),
        ]),
    currentPositionProvider
        .overrideWith((ref) async => const UserPosition(-1.95, 30.09)),
  ];

  snap('02_search_start', () => SearchScreen(clock: () => kNow),
      height: 1200, overrides: searchOverrides);
  snap('03_search_results', () => SearchScreen(clock: () => kNow),
      height: 1250, overrides: searchOverrides, act: (t) async {
    await t.enterText(find.byType(TextField), 'bread');
  });
  snap('04_search_filters', () => SearchScreen(openFilters: true, clock: () => kNow),
      height: 1000, overrides: searchOverrides);
  snap('05_search_none', () => SearchScreen(clock: () => kNow),
      height: 1250, overrides: searchOverrides, act: (t) async {
    await t.enterText(find.byType(TextField), 'gluten free croissants kigali');
  });

  snap('06_browse', () => const BrowseScreen(), height: 1100, signedIn: true, overrides: homeOverrides);
  snap('07_category', () => CategoryScreen(category: 'Bakery & Breads', clock: () => kNow),
      height: 900, signedIn: true, overrides: homeOverrides);
  snap('08_favourites', () => FavoritesScreen(clock: () => kNow),
      height: 1250, signedIn: true, overrides: homeOverrides);
  snap('09_vendor', () => BusinessProfileScreen(businessId: 'b1', clock: () => kNow),
      height: 1300, signedIn: true, overrides: homeOverrides);
}
