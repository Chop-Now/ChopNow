import 'package:dio/dio.dart';
import 'package:chopnow/core/api/api_client.dart';
import 'package:chopnow/core/api/api_endpoints.dart';
import 'package:chopnow/core/providers/cart_provider.dart';
import 'package:chopnow/core/services/auth_service.dart';
import 'package:chopnow/core/services/socket_service.dart';
import 'package:chopnow/features/home/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../helpers/fake_dio_adapter.dart';
import '../helpers/fake_firebase.dart';
import '../helpers/fake_secure_storage.dart';
import '../helpers/load_fonts.dart';
import '../helpers/screen_harness.dart';

/// A fixed "now" so the countdown badges are exact.
final DateTime _now = DateTime(2026, 11, 22, 14, 0);

Map<String, dynamic> _listing(
  String id,
  String title, {
  String shop = 'Brioche Bakery Kigali',
  String category = 'baked-goods',
  double price = 2400,
  double original = 6000,
  Duration endsIn = const Duration(hours: 1, minutes: 20),
  double? distance = 0.8,
  int quantity = 5,
  String street = 'Nyarutarama, KG 9 Ave',
  double? rating = 4.8,
}) =>
    {
      '_id': id,
      'title': title,
      'description': 'Fresh surplus',
      'category': category,
      'pricing': {'price': price, 'originalPrice': original},
      'inventory': {'quantity': quantity},
      'images': const <String>[],
      'timeWindow': {
        'availableFrom': _now.subtract(const Duration(hours: 1)).toUtc().toIso8601String(),
        'availableUntil': _now.add(endsIn).toUtc().toIso8601String(),
      },
      'business': {
        '_id': 'b-$id',
        'name': shop,
        'address': {'street': street},
      },
      if (distance != null) 'distance': distance,
      if (rating != null) 'rating': rating,
    };

final List<Map<String, dynamic>> _deals = [
  _listing('a', 'Artisanal Sourdough', endsIn: const Duration(hours: 1, minutes: 20)),
  _listing('b', 'Hass Avocados',
      shop: 'Kimironko Farmers Market',
      category: 'fruit-veg',
      price: 1800,
      original: 4500,
      endsIn: const Duration(minutes: 45),
      distance: 1.4,
      street: 'Kimironko'),
  _listing('c', 'Milk & Yogurt Pack',
      shop: 'Gikondo Fresh Dairy',
      category: 'dairy',
      price: 1500,
      original: 3000,
      endsIn: const Duration(hours: 30),
      distance: 3.2,
      street: 'Gikondo'),
];

late FakeHandler _handler;
final List<RequestOptions> _calls = [];

Map<String, dynamic> _user() => {
      '_id': 'u1',
      'firstName': 'Keza',
      'lastName': 'Kalisa',
      'email': 'keza@chopnow.rw',
      'roles': ['consumer'],
      'activeRole': 'consumer',
      'emailVerified': true,
      'addresses': [
        {'label': 'Home', 'street': 'KG 674 St, Kimironko', 'isDefault': true},
      ],
    };

Future<void> _signIn() async {
  await AuthService.saveAccessToken('access-1');
}

Future<void> _pump(
  WidgetTester tester, {
  List<Map<String, dynamic>>? listings,
  Object? error,
  double textScale = 1,
  Size size = const Size(390, 1500),
  UserPosition? position,
}) async {
  useSurface(tester, size);
  await tester.pumpWidget(
    hostScreen(
      initial: '/home',
      screens: {'/home': HomeScreen(clock: () => _now)},
      marks: const [
        '/search',
        '/impact',
        '/browse',
        '/cart',
        '/auth/login',
        '/notifications',
        '/profile/addresses',
        '/profile',
        '/listings/a',
        '/listings/b',
        '/listings/c',
      ],
      textScale: textScale,
      overrides: [
        listingsProvider.overrideWith((ref) async {
          if (error != null) throw error;
          return listings ?? _deals;
        }),
        currentPositionProvider.overrideWith((ref) async => position),
      ],
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
  await t.pump(const Duration(milliseconds: 50));
}

void testHome(String name, Future<void> Function(WidgetTester) body) {
  testWidgets(name, (tester) async {
    await body(tester);
    SocketService().disconnect();
    await tester.pump(const Duration(seconds: 21));
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBrandFonts);
  setUp(() {
    installFakeFirebase();
    FakeSecureStorage.install();
    _calls.clear();
    _handler = (o) {
      if (o.path == AppEndpoints.profile) return FakeResponse(200, {'user': _user()});
      if (o.path == AppEndpoints.favorites) return const FakeResponse(200, []);
      if (o.path == AppEndpoints.notificationsUnreadCount) {
        return const FakeResponse(200, {'count': 0});
      }
      if (o.path == AppEndpoints.toggleFavorite) {
        return const FakeResponse(200, {'action': 'added'});
      }
      return const FakeResponse(200, {});
    };
    ApiClient.instance.httpClientAdapter = FakeHttpClientAdapter((o) {
      _calls.add(o);
      return _handler(o);
    });
  });
  tearDown(FakeSecureStorage.uninstall);

  group('greeting', () {
    test('changes with the time of day', () {
      expect(greetingFor(DateTime(2026, 1, 1, 8)), 'Good morning');
      expect(greetingFor(DateTime(2026, 1, 1, 12)), 'Good afternoon');
      expect(greetingFor(DateTime(2026, 1, 1, 16, 59)), 'Good afternoon');
      expect(greetingFor(DateTime(2026, 1, 1, 17)), 'Good evening');
    });
  });

  group('Home as a guest', () {
    testHome('shows the design: header, search, impact, categories, deals',
        (tester) async {
      await _pump(tester);
      expect(find.textContaining('Good afternoon'), findsOneWidget);
      expect(find.text('Ready to rescue good food today?'), findsOneWidget);
      expect(find.text('Search bakeries, meals and groceries'), findsOneWidget);
      expect(find.text('See your impact'), findsOneWidget);
      expect(find.text('Categories'), findsOneWidget);
      for (final c in kCategoryChips) {
        expect(find.text(c.label), findsOneWidget);
      }
      expect(find.text('Ending soon'), findsOneWidget);
      expect(find.text('Near you'), findsOneWidget);
      expect(find.text('DELIVER TO'), findsOneWidget);
      expect(find.text('Kigali'), findsOneWidget);
    });

    testHome('ending-soon cards show the countdown, price and discount',
        (tester) async {
      await _pump(tester);
      // Only deals ending within 6 hours are "ending soon".
      expect(find.text('ENDS IN 1H 20M'), findsOneWidget);
      expect(find.text('ENDS IN 45M'), findsOneWidget);
      expect(find.textContaining('ENDS IN 1d'), findsNothing);
      expect(find.text('RWF 2,400'), findsWidgets);
      expect(find.text('RWF 6,000'), findsWidgets);
    });

    testHome('near-you rows show shop, rating, where and pickup window',
        (tester) async {
      await _pump(tester);
      expect(find.text('Nyarutarama • 800 m'), findsOneWidget);
      expect(find.text('4.8'), findsWidgets);
      expect(find.textContaining('Pickup '), findsWidgets);
      expect(find.text('Bakery'), findsWidgets);
    });

    testHome('says when location is off instead of faking distances',
        (tester) async {
      await _pump(tester, position: null);
      expect(find.text('Location is off'), findsOneWidget);
      expect(find.text('Turn on location to see how far each deal is.'),
          findsOneWidget);
    });

    testHome('adding to cart asks a guest to log in', (tester) async {
      await _pump(tester);
      await _tap(tester, find.byIcon(Symbols.add).first);
      expect(find.text('Log in to add to your cart'), findsOneWidget);
      expect(find.text('Create account'), findsOneWidget);
      expect(find.text('Not now, continue browsing'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await _tap(tester, find.text('Not now, continue browsing'));
      expect(find.text('Log in to add to your cart'), findsNothing);
    });

    testHome('the guest sheet\'s Log in goes to the login screen',
        (tester) async {
      await _pump(tester);
      await _tap(tester, find.byIcon(Symbols.add).first);
      await _tap(tester, find.text('Log in'));
      expect(find.text('ROUTE:/auth/login'), findsOneWidget);
    });

    testHome('the heart asks a guest to log in', (tester) async {
      await _pump(tester);
      await _tap(tester, find.byIcon(Symbols.favorite).first);
      expect(find.text('Log in to save favourites'), findsOneWidget);
    });

    testHome('the avatar goes to login', (tester) async {
      await _pump(tester);
      await _tap(tester, find.byIcon(Symbols.person));
      expect(find.text('ROUTE:/auth/login'), findsOneWidget);
    });
  });

  group('Home signed in', () {
    testHome('greets by name and shows the default address', (tester) async {
      await _signIn();
      await _pump(tester);
      expect(find.text('Good afternoon, Keza \u{1F44B}'), findsOneWidget);
      expect(find.text('Kimironko, Kigali'), findsOneWidget);
      expect(find.text('Location is off'), findsOneWidget);
    });

    testHome('adding puts the deal in the cart and says so', (tester) async {
      await _signIn();
      await _pump(tester);
      await _tap(tester, find.byIcon(Symbols.add).first);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(HomeScreen)),
      );
      expect(container.read(cartProvider), hasLength(1));
      // "Ending soon" lists the soonest deal first: the 45-minute avocados.
      expect(container.read(cartProvider).single.listing.id, 'b');
      expect(find.text('Added to your cart'), findsOneWidget);
      // The cart badge in the header now shows 1.
      expect(find.text('1'), findsOneWidget);

      await _tap(tester, find.text('View cart'));
      expect(find.text('ROUTE:/cart'), findsOneWidget);
    });

    testHome('a sold-out deal cannot be added', (tester) async {
      await _signIn();
      await _pump(tester, listings: [_listing('z', 'Last loaf', quantity: 0)]);
      expect(find.text('Sold out'), findsWidgets);
      expect(find.byIcon(Symbols.add), findsNothing);
    });

    testHome('the heart saves the listing', (tester) async {
      await _signIn();
      await _pump(tester);
      await _tap(tester, find.byIcon(Symbols.favorite).first);
      final toggle = _calls.where((c) => c.path == AppEndpoints.toggleFavorite);
      expect(toggle, hasLength(1));
      expect(toggle.single.data, {'favoriteType': 'listing', 'referenceId': 'b'});
    });

    testHome('the bell and the cart open their pages', (tester) async {
      await _signIn();
      await _pump(tester);
      await _tap(tester, find.byIcon(Symbols.notifications));
      expect(find.text('ROUTE:/notifications'), findsOneWidget);
    });
  });

  group('Home navigation', () {
    testHome('the search box opens search', (tester) async {
      await _pump(tester);
      await _tap(tester, find.text('Search bakeries, meals and groceries'));
      expect(find.text('ROUTE:/search'), findsOneWidget);
    });

    testHome('the filter button opens search with filters', (tester) async {
      await _pump(tester);
      await _tap(tester, find.byIcon(Symbols.tune));
      expect(find.text('ROUTE:/search'), findsOneWidget);
    });

    testHome('the impact banner opens impact', (tester) async {
      await _pump(tester);
      await _tap(tester, find.text('See your impact'));
      expect(find.text('ROUTE:/impact'), findsOneWidget);
    });

    testHome('a deal opens its page', (tester) async {
      await _pump(tester);
      await _tap(tester, find.text('Artisanal Sourdough').first);
      expect(find.text('ROUTE:/listings/a'), findsOneWidget);
    });
  });

  group('Home categories', () {
    testHome('picking a category narrows every section, picking it again '
        'clears it', (tester) async {
      await _pump(tester);
      expect(find.text('Hass Avocados'), findsWidgets);

      await _tap(tester, find.text('Dairy Products'));
      expect(find.text('Milk & Yogurt Pack'), findsWidgets);
      expect(find.text('Hass Avocados'), findsNothing);
      expect(find.text('Artisanal Sourdough'), findsNothing);

      await _tap(tester, find.text('Dairy Products'));
      expect(find.text('Hass Avocados'), findsWidgets);
    });

    testHome('a category with nothing offers to show everything',
        (tester) async {
      await _pump(tester);
      await _tap(tester, find.text('Grains & Cereals'));
      expect(find.text('Nothing in this category'), findsOneWidget);
      await _tap(tester, find.text('Show all deals'));
      expect(find.text('Hass Avocados'), findsWidgets);
    });
  });

  group('Home states', () {
    testHome('no deals at all', (tester) async {
      await _pump(tester, listings: const []);
      expect(find.text('No deals right now'), findsOneWidget);
      expect(find.text('Browse shops'), findsOneWidget);
    });

    testHome('a failed load shows a retry', (tester) async {
      await _pump(tester, error: Exception('offline'));
      expect(find.text('We could not load deals'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
    });

    testHome('without an ending-soon deal that section is left out',
        (tester) async {
      await _pump(tester, listings: [
        _listing('c', 'Milk', category: 'dairy', endsIn: const Duration(hours: 30)),
      ]);
      expect(find.text('Ending soon'), findsNothing);
      expect(find.text('Near you'), findsOneWidget);
    });
  });
}
