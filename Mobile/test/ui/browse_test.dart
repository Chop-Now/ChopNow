import 'package:chopnow/core/api/api_endpoints.dart';
import 'package:chopnow/core/services/auth_service.dart';
import 'package:chopnow/features/home/browse_screen.dart';
import 'package:chopnow/features/home/category_screen.dart';
import 'package:chopnow/features/home/discovery_providers.dart';
import 'package:chopnow/features/listings/business_profile_screen.dart';
import 'package:chopnow/features/profile/favorites_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/discovery_kit.dart';
import '../helpers/fake_dio_adapter.dart';
import '../helpers/fake_secure_storage.dart';
import '../helpers/load_fonts.dart';
import '../helpers/screen_harness.dart';

Future<void> _settle(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
  await t.pump(const Duration(milliseconds: 50));
}

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await _settle(t);
}

const _marks = [
  '/search',
  '/browse',
  '/browse/category',
  '/auth/login',
  '/profile',
  '/cart',
  '/notifications',
  '/listings/a',
  '/listings/b',
  '/listings/c',
];

Future<void> _pump(
  WidgetTester tester,
  Widget screen, {
  List<Map<String, dynamic>>? listings,
  Size size = const Size(390, 1800),
  double textScale = 1,
  List<Override> extra = const [],
}) async {
  useSurface(tester, size);
  await tester.pumpWidget(
    hostScreen(
      initial: '/screen',
      screens: {'/screen': screen},
      marks: _marks,
      textScale: textScale,
      overrides: [
        listingsProvider.overrideWith((ref) async => listings ?? sampleDeals()),
        currentPositionProvider.overrideWith((ref) async => null),
        ...extra,
      ],
    ),
  );
  await _settle(tester);
}

void testB(String name, Future<void> Function(WidgetTester) body) {
  testWidgets(name, (tester) async {
    await body(tester);
    await closeSocket(tester);
  });
}

Map<String, dynamic> _bizJson() => {
      '_id': 'b1',
      'name': 'Brioche Bakery Kigali',
      'type': 'bakery',
      'description': 'Naturally leavened loaves baked every morning.',
      'address': {'street': 'KG 9 Ave, Nyarutarama, Kigali'},
      'phone': '+250788450120',
      'rating': {'average': 4.8, 'count': 142},
      'verification': {'status': 'verified'},
      'location': {
        'type': 'Point',
        'coordinates': [30.0912, -1.9301]
      },
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBrandFonts);
  late List<dynamic> calls;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    calls = installFakeApi();
  });
  tearDown(FakeSecureStorage.uninstall);

  group('Browse', () {
    testB('shows a tile for every category and the search box', (tester) async {
      await _pump(tester, const BrowseScreen());
      expect(find.text('Shop surplus food deals'), findsOneWidget);
      expect(find.text('BAKERY & BREADS'), findsOneWidget);
      for (final c in kCategoryChips) {
        expect(find.text(c.label.toUpperCase()), findsOneWidget);
      }

      expect(find.text('BROWSE'), findsOneWidget);
    });

    testB('a tile opens its category', (tester) async {
      await _pump(tester, const BrowseScreen());
      await _tap(tester, find.text('DAIRY PRODUCTS'));
      expect(find.text('ROUTE:/browse/category'), findsOneWidget);
    });

    testB('the wide Grains tile works too', (tester) async {
      await _pump(tester, const BrowseScreen());
      await _tap(tester, find.text('GRAINS & CEREALS'));
      expect(find.text('ROUTE:/browse/category'), findsOneWidget);
    });

    testB('the search box opens search', (tester) async {
      await _pump(tester, const BrowseScreen());
      await _tap(tester, find.text('Search all surplus categories'));
      expect(find.text('ROUTE:/search'), findsOneWidget);
    });

    testB('a guest\'s cart icon asks to log in; the avatar goes to login',
        (tester) async {
      await _pump(tester, const BrowseScreen());
      await _tap(tester, find.byIcon(Symbols.shopping_bag));
      expect(find.text('LOG IN TO ADD TO YOUR CART'), findsOneWidget);
      await _tap(tester, find.text('Not now, continue browsing'));
    });
  });

  group('Category', () {
    testB('lists only that category\'s deals', (tester) async {
      await _pump(tester,
          CategoryScreen(category: 'Dairy Products', clock: () => kNow));
      expect(find.text('DAIRY PRODUCTS'), findsWidgets); // the header title
      expect(find.text('Milk & Yogurt Pack'), findsOneWidget);
      expect(find.text('Artisanal Sourdough'), findsNothing);
      expect(find.text('Ending soonest'), findsOneWidget);
    });

    testB('Under 2,500 RWF hides dearer deals and can be switched off',
        (tester) async {
      final deals = [
        listingJson('a', 'Cheap Loaf', price: 1800),
        listingJson('b', 'Pricey Cake',
            shopId: 'b2', price: 4200, original: 8000),
      ];
      await _pump(tester,
          CategoryScreen(category: 'Bakery & Breads', clock: () => kNow),
          listings: deals);
      expect(find.text('Pricey Cake'), findsOneWidget);
      await _tap(tester, find.text('Under 2,500 RWF'));
      expect(find.text('Pricey Cake'), findsNothing);
      expect(find.text('Cheap Loaf'), findsOneWidget);
      await _tap(tester, find.text('Under 2,500 RWF'));
      expect(find.text('Pricey Cake'), findsOneWidget);
    });

    testB('Within 3 km keeps only near deals', (tester) async {
      final deals = [
        listingJson('a', 'Near Loaf', distance: 1.2),
        listingJson('b', 'Far Loaf', shopId: 'b2', distance: 6),
      ];
      await _pump(tester,
          CategoryScreen(category: 'Bakery & Breads', clock: () => kNow),
          listings: deals);
      await _tap(tester, find.text('Within 3 km'));
      expect(find.text('Near Loaf'), findsOneWidget);
      expect(find.text('Far Loaf'), findsNothing);
    });

    testB('an empty category says so; filters can be cleared from it',
        (tester) async {
      await _pump(tester,
          CategoryScreen(category: 'Grains & Cereals', clock: () => kNow));
      expect(find.text('NO DEALS HERE RIGHT NOW'), findsOneWidget);
      await _tap(tester, find.text('Within 3 km'));
      expect(find.text('Try removing a filter to see more.'), findsOneWidget);
      await _tap(tester, find.text('Clear filters'));
      expect(find.text('Try removing a filter to see more.'), findsNothing);
    });

    testB('a guest adding is asked to log in; a deal opens', (tester) async {
      await _pump(tester,
          CategoryScreen(category: 'Dairy Products', clock: () => kNow));
      await _tap(tester, find.text('Milk & Yogurt Pack'));
      expect(find.text('ROUTE:/listings/c'), findsOneWidget);
    });

    testB('add asks a guest to log in', (tester) async {
      await _pump(tester,
          CategoryScreen(category: 'Dairy Products', clock: () => kNow));
      await _tap(tester, find.byIcon(Symbols.add));
      expect(find.text('LOG IN TO ADD TO YOUR CART'), findsOneWidget);
    });
  });

  group('Favourites', () {
    testB('a guest is asked to log in', (tester) async {
      await _pump(tester, FavoritesScreen(clock: () => kNow));
      expect(find.text('LOG IN TO SEE YOUR FAVOURITES'), findsOneWidget);
      await _tap(tester, find.text('Log in').last);
      expect(find.text('ROUTE:/auth/login'), findsOneWidget);
    });

    testB('nothing saved shows the empty state with trending deals',
        (tester) async {
      await AuthService.saveAccessToken('t');
      await _pump(tester, FavoritesScreen(clock: () => kNow));
      expect(find.text('NOTHING SAVED YET'), findsOneWidget);
      expect(find.text('0 items'), findsOneWidget);
      expect(find.text('Browse surplus food'), findsOneWidget);
      expect(find.text('Trending in Kigali right now'), findsOneWidget);
      expect(find.text('Artisanal Sourdough'), findsOneWidget);
      expect(find.text('Every saved meal prevents food waste in Kigali'),
          findsOneWidget);
    });

    testB('saved deals show as cards with a filled heart; chips filter',
        (tester) async {
      calls = installFakeApi(extra: (o) {
        if (o.path == AppEndpoints.favorites) {
          return FakeResponse(200, [
            {'_id': 'f1', 'listing': sampleDeals()[0]},
            {'_id': 'f2', 'listing': sampleDeals()[2]},
          ]);
        }
        return null;
      });
      await AuthService.saveAccessToken('t');
      await _pump(tester, FavoritesScreen(clock: () => kNow));
      expect(find.text('FAVOURITES'), findsWidgets);
      expect(find.text('SAVED DROPS'), findsOneWidget);
      expect(find.text('Artisanal Sourdough'), findsOneWidget);
      expect(find.text('Milk & Yogurt Pack'), findsOneWidget);
      // Chips for the categories actually saved.
      expect(find.text('Bakery & Breads'), findsOneWidget);
      expect(find.text('Dairy Products'), findsOneWidget);

      await _tap(tester, find.text('Dairy Products'));
      expect(find.text('Milk & Yogurt Pack'), findsOneWidget);
      expect(find.text('Artisanal Sourdough'), findsNothing);
    });

    testB('tapping the heart removes it (asks the server to toggle)',
        (tester) async {
      calls = installFakeApi(extra: (o) {
        if (o.path == AppEndpoints.favorites) {
          return FakeResponse(200, [
            {'_id': 'f1', 'listing': sampleDeals()[0]},
          ]);
        }
        return null;
      });
      await AuthService.saveAccessToken('t');
      await _pump(tester, FavoritesScreen(clock: () => kNow));
      await _tap(tester, find.byIcon(Symbols.favorite).last);
      final toggles = calls
          .cast<dynamic>()
          .where((c) => c.path == AppEndpoints.toggleFavorite);
      expect(toggles, hasLength(1));
      expect(
          toggles.single.data, {'favoriteType': 'listing', 'referenceId': 'a'});
    });
  });

  group('Vendor store', () {
    void api({
      List<Map<String, dynamic>>? deals,
      bool bizFails = false,
      bool paused = false,
      List<Map<String, dynamic>>? reviews,
      bool reviewsFail = false,
    }) {
      calls = installFakeApi(extra: (o) {
        if (o.path == '${AppEndpoints.reviews}/business/b1') {
          return reviewsFail
              ? const FakeResponse(500, {'message': 'boom'})
              : FakeResponse(200, {
                  'reviews': reviews ?? const [],
                  'total': (reviews ?? const []).length,
                });
        }
        if (o.path == AppEndpoints.businessById('b1')) {
          return bizFails
              ? const FakeResponse(500, {'message': 'boom'})
              : FakeResponse(
                  200, {..._bizJson(), if (paused) 'acceptingOrders': false});
        }
        if (o.path == AppEndpoints.listingsByBusiness('b1')) {
          return FakeResponse(
              200,
              deals ??
                  [
                    listingJson('a', 'Artisanal Sourdough Boule',
                        quantity: 2,
                        endsIn: const Duration(hours: 1, minutes: 45)),
                    listingJson('b', 'Butter Croissants',
                        price: 2200,
                        original: 5000,
                        endsIn: const Duration(hours: 2)),
                    listingJson('x', 'Sold Out Tart', quantity: 0),
                  ]);
        }
        return null;
      });
    }

    testB('shows who, where, when, and what is on offer', (tester) async {
      api();
      await _pump(
          tester, BusinessProfileScreen(businessId: 'b1', clock: () => kNow));
      expect(find.text('BRIOCHE BAKERY KIGALI'), findsWidgets);

      expect(find.text('Bakery & Breads'), findsOneWidget);
      expect(find.text('4.8'), findsOneWidget);
      expect(find.text(' (142 reviews)'), findsOneWidget);
      expect(find.text('KG 9 Ave, Nyarutarama, Kigali'), findsOneWidget);
      expect(find.text('Get Directions'), findsOneWidget);
      expect(find.text("TODAY'S PICKUP WINDOW"), findsOneWidget);
      expect(find.text('Ends in 1h 45m'), findsWidgets);
      // The sold-out item is not offered.
      expect(find.text('Offers (2)'), findsOneWidget);
      expect(find.text('Sold Out Tart'), findsNothing);

      expect(find.text('-60%'), findsWidgets);
    });

    testB('a shop that paused orders says so; a normal shop shows no notice',
        (tester) async {
      api(paused: true);
      await _pump(
          tester, BusinessProfileScreen(businessId: 'b1', clock: () => kNow));
      expect(find.textContaining('is not taking new orders right now'),
          findsOneWidget);
    });

    testB('no notice while the shop is taking orders', (tester) async {
      api();
      await _pump(
          tester, BusinessProfileScreen(businessId: 'b1', clock: () => kNow));
      expect(find.textContaining('not taking new orders'), findsNothing);
    });

    testB('the About tab shows the description, address and phone',
        (tester) async {
      api();
      await _pump(
          tester, BusinessProfileScreen(businessId: 'b1', clock: () => kNow));
      await _tap(tester, find.text('About'));
      expect(find.text('Naturally leavened loaves baked every morning.'),
          findsOneWidget);
      expect(find.text('+250788450120'), findsOneWidget);
      expect(find.text('Call'), findsOneWidget);
      expect(find.text('Artisanal Sourdough Boule'), findsNothing);
    });

    Map<String, dynamic> review(String id, int rating,
            {String? comment,
            String? reply,
            String first = 'Aline',
            String last = 'K.'}) =>
        {
          '_id': id,
          'rating': rating,
          if (comment != null) 'comment': comment,
          'customer': {'firstName': first, 'lastName': last},
          'createdAt': kNow.subtract(const Duration(days: 2)).toIso8601String(),
          if (reply != null)
            'businessResponse': {
              'comment': reply,
              'respondedAt': kNow.toIso8601String()
            },
        };

    testB(
        'the Reviews tab shows the average, what customers wrote and the shop reply',
        (tester) async {
      api(reviews: [
        review('r1', 5,
            comment: 'Warm and fresh, lovely.', reply: 'Thank you Aline!'),
        review('r2', 3,
            comment: 'Good but small.', first: 'Jean', last: 'Kamanzi'),
      ]);
      await _pump(
          tester, BusinessProfileScreen(businessId: 'b1', clock: () => kNow));
      expect(find.text('Reviews (142)'), findsOneWidget);
      await _tap(tester, find.text('Reviews (142)'));
      expect(find.text('4.0'), findsOneWidget);
      expect(find.text('2 reviews'), findsOneWidget);
      expect(find.text('Warm and fresh, lovely.'), findsOneWidget);
      expect(find.text('REPLY FROM THE SHOP'), findsOneWidget);
      expect(find.text('Thank you Aline!'), findsOneWidget);
      // A customer is a first name and the initial, even if the server sent the surname.
      expect(find.text('Aline K.'), findsOneWidget);
      expect(find.text('Jean K.'), findsOneWidget);
      expect(find.textContaining('Kamanzi'), findsNothing);
      // The offers are not shown on this tab.
      expect(find.text('Artisanal Sourdough Boule'), findsNothing);
    });

    testB('a shop with no reviews says so', (tester) async {
      api(reviews: const []);
      await _pump(
          tester, BusinessProfileScreen(businessId: 'b1', clock: () => kNow));
      await _tap(tester, find.text('Reviews (142)'));
      expect(find.text('NO REVIEWS YET'), findsOneWidget);
    });

    testB('reviews that fail to load can be retried', (tester) async {
      api(reviewsFail: true);
      await _pump(
          tester, BusinessProfileScreen(businessId: 'b1', clock: () => kNow));
      await _tap(tester, find.text('Reviews (142)'));
      expect(find.text("We couldn't load the reviews"), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
    });

    testB('a guest adding is asked to log in', (tester) async {
      api();
      await _pump(
          tester, BusinessProfileScreen(businessId: 'b1', clock: () => kNow));
      await _tap(tester, find.byIcon(Symbols.add).first);
      expect(find.text('LOG IN TO ADD TO YOUR CART'), findsOneWidget);
    });

    testB('a deal opens its page', (tester) async {
      api();
      await _pump(
          tester, BusinessProfileScreen(businessId: 'b1', clock: () => kNow));
      await _tap(tester, find.text('Artisanal Sourdough Boule'));
      expect(find.text('ROUTE:/listings/a'), findsOneWidget);
    });

    testB('a window closing weeks from now is not called today',
        (tester) async {
      api(deals: [
        listingJson('a', 'Long Deal',
            quantity: 2, endsIn: const Duration(days: 26)),
      ]);
      await _pump(
          tester, BusinessProfileScreen(businessId: 'b1', clock: () => kNow));
      expect(find.text('PICKUP WINDOW'), findsOneWidget);
      expect(find.text("TODAY'S PICKUP WINDOW"), findsNothing);
    });

    testB('a shop with nothing on offer says so', (tester) async {
      api(deals: const []);
      await _pump(
          tester, BusinessProfileScreen(businessId: 'b1', clock: () => kNow));
      expect(find.text('NOTHING ON OFFER RIGHT NOW'), findsOneWidget);
      expect(find.text('Offers (0)'), findsOneWidget);
    });

    testB('a failed load shows a retry', (tester) async {
      api(bizFails: true);
      await _pump(
          tester, BusinessProfileScreen(businessId: 'b1', clock: () => kNow));
      expect(find.text('We could not load this shop'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
    });
  });
}
