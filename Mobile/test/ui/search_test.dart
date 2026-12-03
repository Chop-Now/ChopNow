import 'package:chopnow/core/api/api_endpoints.dart';
import 'package:chopnow/core/providers/auth_provider.dart';
import 'package:chopnow/core/services/auth_service.dart';
import 'package:chopnow/features/home/discovery_providers.dart';
import 'package:chopnow/features/home/search_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/discovery_kit.dart';
import '../helpers/fake_secure_storage.dart';
import '../helpers/load_fonts.dart';
import '../helpers/screen_harness.dart';

Map<String, dynamic> _withAllergens(Map<String, dynamic> l, List<String> a) =>
    {...l, 'nutritionalInfo': {'allergens': a}};

Map<String, dynamic> _with(Map<String, dynamic> l, Map<String, dynamic> extra) => {...l, ...extra};

List<Map<String, dynamic>> _catalogue() => [
      _with(
        listingJson('a', 'French Sourdough Bread',
            price: 1800, original: 4500, endsIn: const Duration(minutes: 45), distance: 1.2),
        {'dietary': ['vegetarian'], 'fulfillment': 'delivery'},
      ),
      _with(
        listingJson('b', 'Butter Croissants',
            shop: 'Baso Patissier', shopId: 'b2', price: 2200, original: 5000,
            endsIn: const Duration(hours: 1, minutes: 10), distance: 0.9),
        {'dietary': ['vegan', 'halal'], 'fulfillment': 'pickup'},
      ),
      _withAllergens(
        listingJson('c', 'Whole Wheat Bread Loaf',
            shop: 'Farm Bread Co', shopId: 'b3', price: 1200, original: 2500,
            endsIn: const Duration(hours: 3), distance: 4.8),
        ['Gluten'],
      ),
      listingJson('d', 'Avocado Box',
          shop: 'Kimironko Market', shopId: 'b4', category: 'fruit-veg',
          price: 3000, original: 6000, endsIn: const Duration(hours: 5), distance: 7.5),
    ];

// ── Pure filtering rules ──────────────────────────────────────────────────────
List<String> _ids(List<dynamic> raw) =>
    raw.map((e) => (e as Map)['_id'] as String).toList();

void filteringTests() {
  group('filterListings', () {
    final raw = _catalogue();
    List<String> run({String q = '', String cat = 'All', ListingFilters f = const ListingFilters()}) =>
        _ids(filterListings(raw, category: cat, query: q, filters: f));

    test('default order is ending soonest', () {
      expect(run(), ['a', 'b', 'c', 'd']);
    });
    test('search matches title, description and shop, any case', () {
      expect(run(q: 'BREAD'), ['a', 'c']);
      expect(run(q: 'baso'), ['b']);
      expect(run(q: 'zzz'), isEmpty);
    });
    test('a category chip keeps only that category', () {
      expect(run(cat: 'Organic Veggies'), ['d']);
      expect(run(cat: 'Bakery & Breads'), ['a', 'b', 'c']);
    });
    test('dietary keeps deals with every chosen tag, and vegan counts as vegetarian', () {
      expect(run(f: const ListingFilters(dietary: ['vegetarian'])), ['a', 'b']);
      expect(run(f: const ListingFilters(dietary: ['vegan'])), ['b']);
      expect(run(f: const ListingFilters(dietary: ['halal'])), ['b']);
      expect(run(f: const ListingFilters(dietary: ['vegetarian', 'halal'])), ['b']);
      expect(run(f: const ListingFilters(dietary: ['gluten-free'])), isEmpty);
    });
    test('delivery keeps only deals the shop offers delivery for; pickup keeps everything', () {
      expect(run(f: const ListingFilters(fulfillment: 'delivery')), ['a']);
      expect(run(f: const ListingFilters(fulfillment: 'pickup')), ['a', 'b', 'c', 'd']);
      expect(run(f: const ListingFilters()), ['a', 'b', 'c', 'd']);
    });
    test('dietary, delivery and the other filters combine', () {
      expect(run(f: const ListingFilters(dietary: ['vegetarian'], fulfillment: 'delivery')), ['a']);
      expect(run(cat: 'Bakery & Breads', f: const ListingFilters(dietary: ['halal'])), ['b']);
    });
    test('the new filters count as narrowing, and copyWith can clear delivery', () {
      expect(const ListingFilters(dietary: ['vegan']).narrows, isTrue);
      expect(const ListingFilters(fulfillment: 'delivery').narrows, isTrue);
      expect(const ListingFilters(fulfillment: 'pickup').narrows, isFalse);
      final f = const ListingFilters(fulfillment: 'delivery').copyWith(fulfillment: null);
      expect(f.fulfillment, isNull);
      expect(const ListingFilters(fulfillment: 'delivery').copyWith(sort: ListingSort.priceAsc).fulfillment,
          'delivery');
    });
    test('distance excludes far deals', () {
      expect(run(f: const ListingFilters(maxDistance: 5)), ['a', 'b', 'c']);
      expect(run(f: const ListingFilters(maxDistance: 1)), ['b']);
    });
    test('price range is inclusive at both ends', () {
      expect(run(f: const ListingFilters(minPrice: 1800, maxPrice: 2200)), ['a', 'b']);
    });
    test('allergens listed by the shop hide the deal', () {
      expect(run(f: const ListingFilters(selectedAllergens: ['Gluten'])), ['a', 'b', 'd']);
    });
    test('sort orders', () {
      expect(run(f: const ListingFilters(sort: ListingSort.priceAsc)), ['c', 'a', 'b', 'd']);
      expect(run(f: const ListingFilters(sort: ListingSort.priceDesc)), ['d', 'b', 'a', 'c']);
      expect(run(f: const ListingFilters(sort: ListingSort.distance)), ['b', 'a', 'c', 'd']);
    });
    test('unknown distance sorts last and is excluded by a distance limit', () {
      final withUnknown = [
        ...raw,
        listingJson('e', 'No location deal', distance: null),
      ];
      final sorted = _ids(filterListings(withUnknown,
          category: 'All', query: '', filters: const ListingFilters(sort: ListingSort.distance)));
      expect(sorted.last, 'e');
      final limited = _ids(filterListings(withUnknown,
          category: 'All', query: '', filters: const ListingFilters(maxDistance: 10)));
      expect(limited, isNot(contains('e')));
    });
    test('narrows says when a limit is set', () {
      expect(const ListingFilters().narrows, isFalse);
      expect(const ListingFilters(sort: ListingSort.priceAsc).narrows, isFalse);
      expect(const ListingFilters(maxDistance: 5).narrows, isTrue);
      expect(const ListingFilters(minPrice: 500).narrows, isTrue);
      expect(const ListingFilters(selectedAllergens: ['Soy']).narrows, isTrue);
    });
  });
}

// ── The screen ────────────────────────────────────────────────────────────────
Future<void> _settle(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
  await t.pump(const Duration(milliseconds: 50));
}

Future<void> _pump(
  WidgetTester tester, {
  List<Map<String, dynamic>>? listings,
  bool openFilters = false,
  List<String> trending = const [],
  double textScale = 1,
  Size size = const Size(390, 1800),
}) async {
  useSurface(tester, size);
  await tester.pumpWidget(
    hostScreen(
      initial: '/search',
      screens: {'/search': SearchScreen(openFilters: openFilters, clock: () => kNow)},
      marks: const ['/home', '/profile', '/auth/login', '/listings/a', '/listings/b'],
      textScale: textScale,
      overrides: [
        listingsProvider.overrideWith((ref) async => listings ?? _catalogue()),
        currentPositionProvider.overrideWith((ref) async => null),
        trendingSearchesProvider.overrideWith((ref) async => trending),
      ],
    ),
  );
  await _settle(tester);
}

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await _settle(t);
}

Future<void> _type(WidgetTester t, String text) async {
  await t.enterText(find.byType(TextField), text);
  await _settle(t);
}

void testSearch(String name, Future<void> Function(WidgetTester) body) {
  testWidgets(name, (tester) async {
    await body(tester);
    await closeSocket(tester);
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBrandFonts);
  late List<dynamic> calls;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    calls = installFakeApi();
  });
  tearDown(FakeSecureStorage.uninstall);

  filteringTests();

  group('Search suggestions', () {
    testSearch('shows popular categories with pack counts and what people really search for',
        (tester) async {
      await _pump(tester, trending: ['french sourdough bread', 'avocado']);
      expect(find.text('POPULAR CATEGORIES'), findsOneWidget);
      expect(find.text('BAKERY & BREADS'), findsOneWidget);
      expect(find.text('TRENDING SEARCHES IN KIGALI'), findsOneWidget);
      expect(find.text('french sourdough bread'), findsOneWidget);
      expect(find.text('avocado'), findsOneWidget);
      expect(find.text('RECENT SEARCHES'), findsNothing);
    });

    testSearch('no trending section until the server has searches to show', (tester) async {
      await _pump(tester);
      expect(find.text('POPULAR CATEGORIES'), findsOneWidget);
      expect(find.text('TRENDING SEARCHES IN KIGALI'), findsNothing);
      // The deals on offer are not passed off as "trending".
      expect(find.text('French Sourdough Bread'), findsNothing);
    });

    testSearch('a category tile opens its results', (tester) async {
      await _pump(tester);
      await _tap(tester, find.text('ORGANIC VEGGIES'));
      expect(find.text('1 RESULT'), findsOneWidget);
      expect(find.text('Avocado Box'), findsOneWidget);
      expect(find.text('French Sourdough Bread'), findsNothing);
    });

    testSearch('a trending idea fills the box and searches', (tester) async {
      await _pump(tester, trending: ['Butter Croissants']);
      await _tap(tester, find.text('Butter Croissants'));
      expect(find.text('1 RESULT'), findsOneWidget);
      expect(find.text('Butter Croissants'), findsWidgets);
    });

    testSearch('the back button leaves the screen', (tester) async {
      await _pump(tester);
      await _tap(tester, find.byIcon(Symbols.chevron_left).first);
      expect(find.text('ROUTE:/home'), findsOneWidget);
    });
  });

  group('Search results', () {
    testSearch('typing narrows to matches and counts them', (tester) async {
      await _pump(tester);
      await _type(tester, 'bread');
      expect(find.text('2 RESULTS'), findsOneWidget);
      expect(find.text('French Sourdough Bread'), findsOneWidget);
      expect(find.text('Whole Wheat Bread Loaf'), findsOneWidget);
      expect(find.text('Avocado Box'), findsNothing);
      expect(find.textContaining('Sort by:'), findsOneWidget);
    });

    testSearch('result cards show countdown, price and discount', (tester) async {
      await _pump(tester);
      await _type(tester, 'sourdough');
      expect(find.textContaining('Pickup'), findsWidgets);
      expect(find.text('RWF 1,800'), findsOneWidget);
      expect(find.text('4,500'), findsOneWidget);
      expect(find.textContaining('1.2 KM'), findsWidgets);
    });

    testSearch('the clear button empties the box and returns to suggestions',
        (tester) async {
      await _pump(tester);
      await _type(tester, 'bread');
      await _tap(tester, find.byIcon(Symbols.close).first);
      expect(find.text('POPULAR CATEGORIES'), findsOneWidget);
    });

    testSearch('submitting remembers the search; it shows next time',
        (tester) async {
      await _pump(tester);
      await tester.enterText(find.byType(TextField), 'croissant');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await _settle(tester);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('chopnow_recent_searches'), ['croissant']);

      // A fresh screen reads it back.
      await _pump(tester);
      expect(find.text('RECENT SEARCHES'), findsOneWidget);
      expect(find.text('croissant'), findsOneWidget);

      await _tap(tester, find.text('croissant'));
      expect(find.textContaining('RESULT'), findsWidgets);
    });

    testSearch('recent searches can be removed one by one and cleared',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        'chopnow_recent_searches': ['bread', 'milk', 'mango'],
      });
      await _pump(tester);
      expect(find.text('bread'), findsOneWidget);
      // The second chip's x removes "milk".
      await _tap(tester, find.byIcon(Symbols.close).at(1));
      expect(find.text('milk'), findsNothing);
      expect(find.text('bread'), findsOneWidget);
      expect(find.text('mango'), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('chopnow_recent_searches'), ['bread', 'mango']);
    });

    testSearch('Clear all wipes the recent searches', (tester) async {
      SharedPreferences.setMockInitialValues({
        'chopnow_recent_searches': ['bread', 'milk'],
      });
      await _pump(tester);
      await _tap(tester, find.text('Clear all'));
      expect(find.text('RECENT SEARCHES'), findsNothing);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('chopnow_recent_searches'), isNull);
    });

    testSearch('the sort menu reorders results', (tester) async {
      await _pump(tester);
      await _type(tester, 'bread');
      double y(String t) => tester.getTopLeft(find.text(t)).dy;
      // Ending soonest: sourdough (45m) before whole wheat (3h).
      expect(y('French Sourdough Bread') <= y('Whole Wheat Bread Loaf'), isTrue);

      await _tap(tester, find.textContaining('Sort by:'));
      await _tap(tester, find.text('Lowest price').last);
      // Lowest price: whole wheat (1,200) first now.
      expect(find.text('Sort by: Lowest price'), findsOneWidget);
      expect(y('Whole Wheat Bread Loaf') <= y('French Sourdough Bread'), isTrue);
    });

    testSearch('no matches shows the empty state and clears everything',
        (tester) async {
      await _pump(tester);
      await _type(tester, 'zzzz');
      expect(find.text('NO MATCHES YET'), findsOneWidget);
      await _tap(tester, find.text('Clear all filters'));
      expect(find.text('POPULAR CATEGORIES'), findsOneWidget);
    });

    testSearch('a guest adding from results is asked to log in', (tester) async {
      await _pump(tester);
      await _type(tester, 'bread');
      await _tap(tester, find.byIcon(Symbols.add).first);
      expect(find.text('LOG IN TO ADD TO YOUR CART'), findsOneWidget);
    });

    testSearch('a signed in person saves a result', (tester) async {
      await AuthService.saveAccessToken('t');
      await _pump(tester);
      // The app has already checked the saved login by the time Search opens.
      ProviderScope.containerOf(tester.element(find.byType(SearchScreen))).read(authProvider);
      await _settle(tester);
      await _type(tester, 'bread');
      await _tap(tester, find.byIcon(Symbols.favorite).first);
      expect(calls.cast<dynamic>().where((c) => c.path == AppEndpoints.toggleFavorite), isNotEmpty);
    });

    testSearch('tapping a result opens it', (tester) async {
      await _pump(tester);
      await _type(tester, 'sourdough');
      await _tap(tester, find.text('French Sourdough Bread'));
      expect(find.text('ROUTE:/listings/a'), findsOneWidget);
    });
  });

  group('Filters sheet', () {
    testSearch('opens from the tune button and from Home\'s filter button',
        (tester) async {
      await _pump(tester);
      // The filter button sits with the results.
      await _type(tester, 'bread');
      await _tap(tester, find.byIcon(Symbols.filter_list).first);
      expect(find.text('FILTERS'), findsOneWidget);
      expect(find.text('SORT BY'), findsOneWidget);
      expect(find.text('CATEGORY'), findsOneWidget);
      expect(find.text('DIETARY PREFERENCES'), findsOneWidget);
      for (final d in ['Vegetarian', 'Vegan', 'Halal', 'Gluten-free']) {
        expect(find.text(d), findsOneWidget, reason: d);
      }
      expect(find.text('AVOID ALLERGENS'), findsOneWidget);
      expect(find.text('MAXIMUM DISTANCE'), findsOneWidget);
      expect(find.text('PRICE RANGE (RWF)'), findsOneWidget);
      expect(find.text('FULFILLMENT TYPE'), findsOneWidget);
      expect(find.text('Pickup'), findsOneWidget);
      expect(find.text('Delivery'), findsOneWidget);
      expect(find.text('Show 2 results'), findsOneWidget); // the two bread deals
    });

    testSearch('dietary choices narrow the live count, and Apply shows them as chips', (tester) async {
      await _pump(tester, openFilters: true);
      await _tap(tester, find.text('Halal'));
      expect(find.text('Show 1 result'), findsOneWidget);
      await _tap(tester, find.text('Vegetarian'));
      expect(find.text('Show 1 result'), findsOneWidget);
      await _tap(tester, find.text('Gluten-free'));
      expect(find.text('Show 0 results'), findsOneWidget);
      await _tap(tester, find.text('Gluten-free'));
      await _tap(tester, find.text('Show 1 result'));
      expect(find.text('FILTERS'), findsNothing);
      expect(find.text('Butter Croissants'), findsOneWidget);
      expect(find.text('French Sourdough Bread'), findsNothing);
      // The choices are chips that can be removed.
      expect(find.text('Halal'), findsOneWidget);
      await _tap(tester, find.text('Halal'));
      expect(find.text('Halal'), findsNothing);
      expect(find.text('Butter Croissants'), findsOneWidget);
    });

    testSearch('Delivery narrows to deals with delivery; tapping it again clears it', (tester) async {
      await _pump(tester, openFilters: true);
      await _tap(tester, find.text('Delivery'));
      expect(find.text('Show 1 result'), findsOneWidget);
      await _tap(tester, find.text('Delivery'));
      expect(find.text('Show 4 results'), findsOneWidget);
      await _tap(tester, find.text('Delivery'));
      await _tap(tester, find.text('Show 1 result'));
      expect(find.text('French Sourdough Bread'), findsOneWidget);
      expect(find.text('Butter Croissants'), findsNothing);
      expect(find.text('Delivery'), findsOneWidget);
    });

    testSearch('the price boxes narrow the live count and Reset empties them',
        (tester) async {
      await _pump(tester, openFilters: true);
      await tester.ensureVisible(find.text('PRICE RANGE (RWF)'));
      await tester.pump();
      final fields = find.descendant(
          of: find.byType(BottomSheet), matching: find.byType(TextField));
      expect(fields, findsNWidgets(2));
      await tester.enterText(fields.at(0), '2000');
      await tester.pump();
      expect(find.text('Show 2 results'), findsOneWidget); // 2,200 and 3,000
      await tester.enterText(fields.at(0), '');
      await tester.enterText(fields.at(1), '2000');
      await tester.pump();
      expect(find.text('Show 2 results'), findsOneWidget); // 1,800 and 1,200
      await _tap(tester, find.text('Reset').last);
      expect(find.text('Show 4 results'), findsOneWidget);
      expect(tester.widget<TextField>(fields.at(1)).controller!.text, isEmpty);
    });

    testSearch('all five sorts are chips, and the chosen one applies',
        (tester) async {
      await _pump(tester, openFilters: true);
      for (final l in [
        'Ending soonest',
        'Nearest',
        'Lowest price',
        'Highest price',
        'Top rated'
      ]) {
        expect(find.text(l), findsOneWidget, reason: l);
      }
      await _tap(tester, find.text('Highest price'));
      await _tap(tester, find.textContaining('Show '));
      await _type(tester, 'bread');
      expect(find.text('Sort by: Highest price'), findsOneWidget);
    });

    testSearch('Pickup shows every deal (every deal can be collected)', (tester) async {
      await _pump(tester, openFilters: true);
      await _tap(tester, find.text('Pickup'));
      expect(find.text('Show 4 results'), findsOneWidget);
    });

    testSearch('Reset clears dietary and delivery too', (tester) async {
      await _pump(tester, openFilters: true);
      await _tap(tester, find.text('Vegan'));
      await _tap(tester, find.text('Delivery'));
      expect(find.text('Show 0 results'), findsOneWidget);
      await _tap(tester, find.text('Reset').last);
      expect(find.text('Show 4 results'), findsOneWidget);
    });

    testSearch('openFilters opens it straight away', (tester) async {
      await _pump(tester, openFilters: true);
      expect(find.text('FILTERS'), findsOneWidget);
    });

    testSearch('choices update the live count and Apply keeps them',
        (tester) async {
      await _pump(tester, openFilters: true);
      await _tap(tester, find.text('Gluten'));
      expect(find.text('Show 3 results'), findsOneWidget);
      await _tap(tester, find.text('Bakery & Breads').last);
      expect(find.text('Show 2 results'), findsOneWidget);

      await _tap(tester, find.text('Show 2 results'));
      expect(find.text('FILTERS'), findsNothing);
      expect(find.text('2 RESULTS'), findsOneWidget);
      expect(find.text('Bakery & Breads'), findsWidgets);
      expect(find.text('No Gluten'), findsOneWidget);
      expect(find.text('Whole Wheat Bread Loaf'), findsNothing);
    });

    testSearch('Reset in the sheet clears the choices', (tester) async {
      await _pump(tester, openFilters: true);
      await _tap(tester, find.text('Gluten'));
      expect(find.text('Show 3 results'), findsOneWidget);
      await _tap(tester, find.text('Reset').last);
      expect(find.text('Show 4 results'), findsOneWidget);
    });

    testSearch('a filter chip can be removed from the results', (tester) async {
      await _pump(tester, openFilters: true);
      await _tap(tester, find.text('Gluten'));
      await _tap(tester, find.text('Show 3 results'));
      expect(find.text('No Gluten'), findsOneWidget);
      await _tap(tester, find.text('No Gluten'));
      expect(find.text('No Gluten'), findsNothing);
    });

    testSearch('close dismisses without changing anything', (tester) async {
      await _pump(tester, openFilters: true);
      await _tap(tester, find.text('Gluten'));
      await _tap(tester, find.byIcon(Symbols.close).first);
      expect(find.text('FILTERS'), findsNothing);
      expect(find.text('POPULAR CATEGORIES'), findsOneWidget);
    });
  });
}
