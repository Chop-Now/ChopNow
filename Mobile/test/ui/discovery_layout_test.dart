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
import 'package:flutter_test/flutter_test.dart';

import '../helpers/discovery_kit.dart';
import '../helpers/fake_secure_storage.dart';
import '../helpers/load_fonts.dart';
import '../helpers/screen_harness.dart';

/// Flow 3 (discovery) screens at every supported phone size and at the largest
/// text size the app allows (130%), in the states most likely to overflow.
class _Case {
  const _Case(
    this.name,
    this.build, {
    this.listings,
    this.error,
    this.signedIn = false,
    this.position,
    this.act,
    this.favs = const [],
    this.longShop = false,
  });

  final String name;
  final Widget Function() build;
  final List<Map<String, dynamic>>? listings;
  final Object? error;
  final bool signedIn;
  final UserPosition? position;
  final Future<void> Function(WidgetTester t)? act;
  final List<Map<String, dynamic>> favs;
  final bool longShop;
}

Future<void> _settle(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
  await t.pump(const Duration(milliseconds: 50));
}

final _cases = <_Case>[
  _Case(
    'home',
    () => HomeScreen(clock: () => kNow),
    signedIn: true,
    position: const UserPosition(-1.95, 30.09),
  ),
  _Case('home as guest, location off', () => HomeScreen(clock: () => kNow)),
  _Case(
    'home with long names',
    () => HomeScreen(clock: () => kNow),
    listings: [
      listingJson(
        'a',
        'Artisanal Sourdough Loaf and Butter Croissant Surprise Box With Extras',
        shop: 'The Very Long Named Brioche Bakery & Cafe Kigali Heights',
        street: 'Nyarutarama Extension Sector, KG 9 Ave Plot 1234',
      ),
    ],
  ),
  _Case('home empty', () => HomeScreen(clock: () => kNow), listings: const []),
  _Case('home error', () => HomeScreen(clock: () => kNow), error: 'offline'),
  _Case('search suggestions', () => SearchScreen(clock: () => kNow)),
  _Case(
    'search results',
    () => SearchScreen(clock: () => kNow),
    act: (t) async {
      await t.enterText(find.byType(TextField), 'bread');
      await _settle(t);
    },
  ),
  _Case(
    'search with a long query',
    () => SearchScreen(clock: () => kNow),
    act: (t) async {
      await t.enterText(find.byType(TextField),
          'gluten free croissants from the bakery near kimironko market kigali');
      await _settle(t);
    },
  ),
  _Case(
    'search no matches',
    () => SearchScreen(clock: () => kNow),
    act: (t) async {
      await t.enterText(find.byType(TextField), 'zzzz');
      await _settle(t);
    },
  ),
  _Case('search filters sheet',
      () => SearchScreen(openFilters: true, clock: () => kNow)),
  _Case('browse', () => const BrowseScreen()),
  _Case('category',
      () => CategoryScreen(category: 'Bakery & Breads', clock: () => kNow)),
  _Case('category empty',
      () => CategoryScreen(category: 'Grains & Cereals', clock: () => kNow)),
  _Case('favourites empty', () => FavoritesScreen(clock: () => kNow),
      signedIn: true),
  _Case(
    'favourites',
    () => FavoritesScreen(clock: () => kNow),
    signedIn: true,
    favs: [
      {'_id': 'f1', 'listing': listingJson('a', 'Artisanal Sourdough')},
      {
        '_id': 'f2',
        'listing': listingJson('c', 'Milk & Yogurt Pack',
            category: 'dairy', shopId: 'b3')
      },
    ],
  ),
  _Case('favourites as guest', () => FavoritesScreen(clock: () => kNow)),
  _Case('vendor store',
      () => BusinessProfileScreen(businessId: 'b1', clock: () => kNow)),
  _Case('vendor store long names',
      () => BusinessProfileScreen(businessId: 'b1', clock: () => kNow),
      longShop: true),
  _Case(
    'vendor store about',
    () => BusinessProfileScreen(businessId: 'b1', clock: () => kNow),
    act: (t) async {
      await t.scrollUntilVisible(find.text('About'), 200,
          scrollable: find.byType(Scrollable).first);
      await t.tap(find.text('About'));
    },
  ),
  _Case(
    'vendor store reviews',
    () => BusinessProfileScreen(businessId: 'b1', clock: () => kNow),
    longShop: true,
    act: (t) async {
      await t.scrollUntilVisible(find.textContaining('Reviews'), 200,
          scrollable: find.byType(Scrollable).first);
      await t.tap(find.textContaining('Reviews'));
    },
  ),
];

Map<String, dynamic> _bizJson(bool long) => {
      '_id': 'b1',
      'name': long
          ? 'The Very Long Named Brioche Bakery & Patisserie Cafe Kigali Heights'
          : 'Brioche Bakery Kigali',
      'type': 'bakery',
      'description':
          'Naturally leavened loaves, croissants and pastries baked every morning in Nyarutarama.',
      'address': {
        'street': long
            ? 'Nyarutarama Extension Sector, KG 9 Ave Plot 1234, Kigali'
            : 'KG 9 Ave, Nyarutarama, Kigali'
      },
      'phone': '+250788450120',
      'rating': {'average': 4.8, 'count': 142},
      'verification': {'status': 'verified'},
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBrandFonts);
  var currentCase = _cases.first;
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'chopnow_recent_searches': [
        'Brioche croissants',
        'Fresh milk',
        'Baguette',
        'Kimironko mangoes'
      ],
    });
    installFakeApi(extra: (o) {
      if (o.path == '${AppEndpoints.reviews}/business/b1') {
        return FakeResponse(200, {
          'reviews': [
            {
              '_id': 'r1',
              'rating': 5,
              'comment':
                  'Absolutely wonderful, the bread was still warm and the staff were so kind. ' *
                      3,
              'tags': ['fresh_delicious', 'great_value', 'great_packaging'],
              'customer': {
                'firstName': 'Maximilienne-Clementine',
                'lastName': 'N.'
              },
              'createdAt':
                  kNow.subtract(const Duration(days: 3)).toIso8601String(),
              'businessResponse': {
                'comment':
                    'Thank you so much for the kind words, we hope to see you again soon! ' *
                        3,
              },
            },
            {
              '_id': 'r2',
              'rating': 2,
              'customer': {'firstName': 'Jo', 'lastName': 'K.'},
              'createdAt':
                  kNow.subtract(const Duration(days: 30)).toIso8601String(),
            },
          ],
          'total': 2,
        });
      }
      if (o.path == AppEndpoints.businessById('b1')) {
        return FakeResponse(200, _bizJson(currentCase.longShop));
      }
      if (o.path == AppEndpoints.listingsByBusiness('b1')) {
        return FakeResponse(200, [
          listingJson(
              'a', 'Artisanal Sourdough Boule (800g) with a very long name',
              quantity: 2),
          listingJson('b', 'Butter Croissants', price: 2200, original: 5000),
        ]);
      }
      if (o.path == AppEndpoints.favorites) {
        return FakeResponse(200, currentCase.favs);
      }
      return null;
    });
  });
  tearDown(FakeSecureStorage.uninstall);

  for (final c in _cases) {
    for (final size in phoneSizes.entries) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets('${c.name} @ ${size.key} text x$scale', (tester) async {
          currentCase = c;
          if (c.signedIn) await AuthService.saveAccessToken('t');
          useSurface(tester, size.value);
          await tester.pumpWidget(
            hostScreen(
              initial: '/screen',
              screens: {'/screen': c.build()},
              marks: const ['/search', '/impact', '/browse'],
              textScale: scale,
              overrides: [
                listingsProvider.overrideWith((ref) async {
                  if (c.error != null) throw c.error!;
                  return c.listings ?? sampleDeals();
                }),
                currentPositionProvider.overrideWith((ref) async => c.position),
              ],
            ),
          );
          await _settle(tester);
          await c.act?.call(tester);
          await _settle(tester);
          final ex = tester.takeException();
          if (ex != null) {
            fail(ex is FlutterError
                ? ex.diagnostics.map((d) => d.toStringDeep()).join('\n')
                : '$ex');
          }
          // SNAP=true: one picture per screen at 390 wide, for comparing with the designs.
          if (const bool.fromEnvironment('SNAP') &&
              size.key == 'stitch_390x844' &&
              scale == 1.0) {
            await expectLater(
                find.byType(MaterialApp),
                matchesGoldenFile(
                    'goldens/snap/discovery_${c.name.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')}.png'));
          }
          await closeSocket(tester);
        });
      }
    }
  }
}
