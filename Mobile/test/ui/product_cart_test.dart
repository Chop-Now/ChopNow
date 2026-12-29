import 'package:chopnow/core/api/api_endpoints.dart';
import 'package:chopnow/core/models/listing_model.dart';
import 'package:chopnow/core/providers/auth_provider.dart';
import 'package:chopnow/core/providers/cart_provider.dart';
import 'package:chopnow/core/providers/fulfillment_provider.dart';
import 'package:chopnow/core/services/auth_service.dart';
import 'package:chopnow/features/cart/cart_screen.dart';
import 'package:chopnow/features/home/discovery_providers.dart';
import 'package:chopnow/features/listings/listing_detail_screen.dart';
import 'package:chopnow/ui/widgets/cn_button.dart';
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
  '/cart',
  '/checkout',
  '/auth/login',
  '/profile/addresses',
  '/browse',
  '/browse/category',
  '/listings/b',
  '/listings/c',
  '/business/b1/profile',
];

/// A full product, the way GET /listings/:id returns it.
Map<String, dynamic> _product({
  int quantity = 4,
  Duration endsIn = const Duration(hours: 1, minutes: 45),
  List<String> allergens = const ['Gluten'],
  String? status,
}) =>
    {
      ...listingJson(
        'a',
        'Artisanal Sourdough Loaf',
        price: 1800,
        original: 4500,
        quantity: quantity,
        endsIn: endsIn,
        distance: 1.2,
      ),
      'description': 'Naturally leavened rustic country loaf baked fresh this morning.',
      'co2Saved': 2,
      if (status != null) 'status': status,
      'nutritionalInfo': {'allergens': allergens},
      'business': {
        '_id': 'b1',
        'name': 'Brioche Bakery Kigali',
        'address': {'street': 'KG 9 Ave, Nyarutarama'},
        'rating': {'average': 4.8, 'count': 142},
        'verification': {'status': 'verified'},
      },
    };

late List<dynamic> _calls;
Map<String, dynamic>? _next;
bool _waiting = false;
FakeResponse? _notifyFails;

Future<void> _pumpProduct(
  WidgetTester tester, {
  Map<String, dynamic>? product,
  Size size = const Size(390, 2200),
  double textScale = 1,
}) async {
  _next = product ?? _product();
  useSurface(tester, size);
  await tester.pumpWidget(
    hostScreen(
      initial: '/screen',
      screens: {'/screen': ListingDetailScreen(listingId: 'a', clock: () => kNow)},
      marks: _marks,
      textScale: textScale,
      overrides: [
        listingsProvider.overrideWith((ref) async => [
              ...sampleDeals(),
              listingJson('d', 'Butter Croissants (Box 4)',
                  shop: 'Baso Patissier', shopId: 'b4', price: 2200, original: 5000),
            ]),
        currentPositionProvider.overrideWith((ref) async => null),
      ],
    ),
  );
  await _settle(tester);
  // The real app creates the auth state at start-up; do the same here.
  ProviderScope.containerOf(tester.element(find.byType(ListingDetailScreen)))
      .read(authProvider);
  await _settle(tester);
}

Future<void> _pumpCart(
  WidgetTester tester, {
  List<Map<String, dynamic>> items = const [],
  List<int> quantities = const [],
  Size size = const Size(390, 2200),
  double textScale = 1,
}) async {
  useSurface(tester, size);
  await tester.pumpWidget(
    hostScreen(
      initial: '/screen',
      screens: {'/screen': CartScreen(clock: () => kNow)},
      marks: _marks,
      textScale: textScale,
    ),
  );
  await _settle(tester);
  final container = ProviderScope.containerOf(tester.element(find.byType(CartScreen)));
  for (var i = 0; i < items.length; i++) {
    final l = Listing.fromJson(items[i]);
    final q = i < quantities.length ? quantities[i] : 1;
    for (var n = 0; n < q; n++) {
      container.read(cartProvider.notifier).addItem(l);
    }
  }
  await _settle(tester);
}

void testP(String name, Future<void> Function(WidgetTester) body) {
  testWidgets(name, (tester) async {
    await body(tester);
    await closeSocket(tester);
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBrandFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    _next = null;
    _waiting = false;
    _notifyFails = null;
    _calls = installFakeApi(extra: (o) {
      if (o.path == AppEndpoints.notifyMe('a')) {
        if (o.method == 'GET') return FakeResponse(200, {'subscribed': _waiting});
        if (_notifyFails != null) return _notifyFails;
        _waiting = o.method == 'POST';
        return FakeResponse(o.method == 'POST' ? 201 : 200, {'subscribed': _waiting});
      }
      if (o.path == AppEndpoints.listingById('a')) {
        return _next == null
            ? const FakeResponse(500, {'message': 'boom'})
            : FakeResponse(200, {'listing': _next});
      }
      return null;
    });
  });
  tearDown(FakeSecureStorage.uninstall);

  // ───────────────────────── Product ─────────────────────────
  group('Product', () {
    testP('shows the shop, price, pickup, distance, stock and allergens',
        (tester) async {
      await _pumpProduct(tester);
      expect(find.text('ARTISANAL SOURDOUGH LOAF'), findsOneWidget);
      expect(find.text('Brioche Bakery Kigali'), findsOneWidget);
      expect(find.text('4.8'), findsOneWidget);
      expect(find.text(' (142)'), findsOneWidget);
      expect(find.text('RWF 1,800'), findsWidgets);
      expect(find.text('RWF 4,500'), findsOneWidget);
      expect(find.text('-60%'), findsWidgets);
      expect(find.text('PICKUP WINDOW'), findsOneWidget);
      expect(find.text('1.2 km'), findsOneWidget);
      expect(find.text('Saves about 2 kg CO2e'), findsOneWidget);
      expect(find.text('Only 4 left'), findsOneWidget);
      expect(find.text('ABOUT THIS RESCUE'), findsOneWidget);
      expect(find.textContaining('Allergen notice: contains Gluten'), findsOneWidget);
      expect(find.text('PRODUCT DETAILS'), findsOneWidget);
      expect(find.text('HOW IT WORKS'), findsOneWidget);
      expect(find.text('You save RWF 2,700'), findsOneWidget);
      expect(find.text('TOTAL PRICE'), findsOneWidget);
      expect(find.text('Add to cart'), findsOneWidget);
      expect(find.text('Buy now'), findsOneWidget);
    });

    testP('the photo controls sit at the top of the photo, not the middle',
        (tester) async {
      await _pumpProduct(tester);
      final back = tester.getTopLeft(find.bySemanticsLabel('Go back'));
      final heart = tester.getTopLeft(find.bySemanticsLabel('Save to favourites'));
      // Within the first 120 px of the screen (status bar + one row).
      expect(back.dy, lessThan(120));
      expect(heart.dy, lessThan(120));
      expect(find.bySemanticsLabel('Share this deal'), findsOneWidget);
    });

    testP('a shop that paused orders is said so and cannot be ordered from', (tester) async {
      final product = _product();
      (product['business'] as Map<String, dynamic>)['acceptingOrders'] = false;
      await _pumpProduct(tester, product: product);
      expect(find.textContaining('is not taking new orders right now'), findsOneWidget);
      for (final label in ['Add to cart', 'Buy now']) {
        final button = tester.widget<CnButton>(find.widgetWithText(CnButton, label));
        expect(button.onPressed, isNull, reason: '$label must be off while the shop is paused');
      }
    });

    testP('a shop taking orders shows no notice', (tester) async {
      await _pumpProduct(tester);
      expect(find.textContaining('not taking new orders'), findsNothing);
    });

    testP('leaves out what the server did not send', (tester) async {
      await _pumpProduct(
        tester,
        product: {
          ..._product(quantity: 20, allergens: const []),
          'co2Saved': null,
        },
      );
      expect(find.text('Allergen Notice'), findsNothing);
      expect(find.textContaining('Only '), findsNothing);
      expect(find.text('Impact'), findsNothing);
    });

    testP('the stepper changes quantity and total, within stock',
        (tester) async {
      await _pumpProduct(tester, product: _product(quantity: 3));
      expect(find.text('3 left'), findsOneWidget);
      await _tap(tester, find.byKey(const Key('qty-plus')));
      await _tap(tester, find.byKey(const Key('qty-plus')));
      expect(find.text('RWF 5,400'), findsOneWidget); // 3 x 1,800
      // At the stock limit the + does nothing more.
      await _tap(tester, find.byKey(const Key('qty-plus')));
      expect(find.text('RWF 5,400'), findsOneWidget);
      await _tap(tester, find.byKey(const Key('qty-minus')));
      expect(find.text('RWF 3,600'), findsOneWidget);
    });

    testP('a guest adding is asked to log in', (tester) async {
      await _pumpProduct(tester);
      await _tap(tester, find.text('Add to cart'));
      expect(find.text('LOG IN TO ADD TO YOUR CART'), findsOneWidget);
      expect(
        ProviderScope.containerOf(tester.element(find.byType(ListingDetailScreen)))
            .read(cartProvider),
        isEmpty,
      );
    });

    testP('adding puts the chosen quantity in the cart and shows the sheet',
        (tester) async {
      await AuthService.saveAccessToken('t');
      await _pumpProduct(tester);
      await _tap(tester, find.byKey(const Key('qty-plus')));
      await _tap(tester, find.text('Add to cart'));

      final cart = ProviderScope.containerOf(tester.element(find.byType(ListingDetailScreen)))
          .read(cartProvider);
      expect(cart.single.quantity, 2);
      expect(find.text('ADDED TO YOUR CART!'), findsOneWidget);
      expect(find.text('2 items in your cart'), findsOneWidget);
      expect(find.text('Qty: 2 • RWF 3,600'), findsOneWidget);
      expect(find.textContaining('Pickup note:'), findsOneWidget);
      expect(find.text('View cart (2 items • RWF 3,600)'), findsOneWidget);
    });

    testP('food that can be delivered is never said to need picking up',
        (tester) async {
      await AuthService.saveAccessToken('t');
      await _pumpProduct(tester,
          product: {..._product(), 'fulfillment': 'delivery'});
      await _tap(tester, find.text('Add to cart'));
      expect(find.textContaining('must be picked up'), findsNothing);
      expect(find.textContaining('have it delivered'), findsOneWidget);
    });

    testP('View cart opens the cart; Keep browsing closes the sheet',
        (tester) async {
      await AuthService.saveAccessToken('t');
      await _pumpProduct(tester);
      await _tap(tester, find.text('Add to cart'));
      await _tap(tester, find.text('Keep browsing surplus food'));
      expect(find.text('ADDED TO YOUR CART!'), findsNothing);

      await _tap(tester, find.text('Add to cart'));
      await _tap(tester, find.textContaining('View cart ('));
      expect(find.text('ROUTE:/cart'), findsOneWidget);
    });

    testP('Buy now puts it in the cart and opens the cart', (tester) async {
      await AuthService.saveAccessToken('t');
      await _pumpProduct(tester);
      final container =
          ProviderScope.containerOf(tester.element(find.byType(ListingDetailScreen)));
      await _tap(tester, find.byKey(const Key('qty-plus')));
      await _tap(tester, find.text('Buy now'));
      final cart = container.read(cartProvider);
      expect(cart.single.quantity, 2);
      expect(find.text('ROUTE:/cart'), findsOneWidget);
    });

    testP('a guest tapping Buy now is asked to log in', (tester) async {
      await _pumpProduct(tester);
      await _tap(tester, find.text('Buy now'));
      expect(find.text('LOG IN TO ADD TO YOUR CART'), findsOneWidget);
      expect(find.text('ROUTE:/cart'), findsNothing);
    });

    testP('the heart saves it (signed in)', (tester) async {
      await AuthService.saveAccessToken('t');
      await _pumpProduct(tester);
      await _tap(tester, find.byIcon(Symbols.favorite));
      final toggles = _calls.cast<dynamic>().where((c) => c.path == AppEndpoints.toggleFavorite);
      expect(toggles.single.data, {'favoriteType': 'listing', 'referenceId': 'a'});
    });

    testP('the shop row opens the shop', (tester) async {
      await _pumpProduct(tester);
      await _tap(tester, find.text('Brioche Bakery Kigali'));
      expect(find.text('ROUTE:/business/b1/profile'), findsOneWidget);
    });

    testP('sold out: no Add bar, a clear message, similar deals',
        (tester) async {
      await _pumpProduct(tester, product: _product(quantity: 0));
      expect(find.text('SOLD OUT TODAY'), findsOneWidget);
      expect(find.text('This surplus item is no longer available'), findsOneWidget);
      expect(find.text('This item is sold out for today.'), findsOneWidget);
      expect(find.text('All rescued'), findsOneWidget);
      expect(find.text('Add to cart'), findsNothing);
      expect(find.text('Total Price'), findsNothing);
      // Other bakery deals on offer, not this one.
      expect(find.text('Butter Croissants (Box 4)'), findsOneWidget);
      expect(find.text('Browse more deals'), findsOneWidget);
    });

    // ── The shop's extra details ──
    testP('shows dietary badges and the ingredients when the shop gave them', (tester) async {
      await _pumpProduct(
        tester,
        product: {
          ..._product(),
          'dietary': ['vegetarian', 'halal'],
          'ingredients': 'Unbleached wheat flour, water, rye starter, sea salt.',
        },
      );
      expect(find.text('Vegetarian'), findsOneWidget);
      expect(find.text('Halal'), findsOneWidget);
      expect(find.text('Vegan'), findsNothing);
      expect(find.text('Ingredients'), findsOneWidget);
      expect(find.text('Unbleached wheat flour, water, rye starter, sea salt.'), findsOneWidget);
    });

    testP('shows neither badges nor ingredients when the shop left them out', (tester) async {
      await _pumpProduct(tester);
      expect(find.text('Ingredients'), findsNothing);
      expect(find.text('Vegetarian'), findsNothing);
      expect(find.text('Gluten-free'), findsNothing);
    });

    testP('nutrition left at zero by the shop is not shown as a claim', (tester) async {
      await _pumpProduct(tester, product: {
        ..._product(),
        'nutritionalInfo': {'calories': 0, 'protein': 0, 'carbs': 0, 'fats': 0},
      });
      expect(find.text('PRODUCT DETAILS'), findsOneWidget);
      expect(find.text('Nutrition'), findsNothing);
      expect(find.textContaining('0 kcal'), findsNothing);
    });

    testP('real nutrition values are shown and zero ones are left out', (tester) async {
      await _pumpProduct(tester, product: {
        ..._product(),
        'nutritionalInfo': {'calories': 250, 'protein': 0, 'carbs': 30, 'fats': 0},
      });
      await tester.scrollUntilVisible(find.text('Nutrition'), 200,
          scrollable: find.byType(Scrollable).first);
      expect(find.text('250 kcal · 30 g carbs'), findsOneWidget);
    });

    testP('a limit per customer shows on the stepper and caps it', (tester) async {
      await _pumpProduct(tester, product: {..._product(quantity: 10), 'limitPerCustomer': 2});
      expect(find.text('Limit 2 per customer'), findsWidgets);
      expect(find.text('10 available'), findsNothing);
      await _tap(tester, find.byKey(const Key('qty-plus')));
      await _tap(tester, find.byKey(const Key('qty-plus')));
      // Stuck at the limit even though 10 are in stock.
      expect(find.text('2'), findsOneWidget);
      await _tap(tester, find.byKey(const Key('qty-plus')));
      expect(find.text('2'), findsOneWidget);
      expect(find.text('3'), findsNothing);
    });

    testP('a limit above the stock changes nothing', (tester) async {
      await _pumpProduct(tester, product: {..._product(quantity: 3), 'limitPerCustomer': 50});
      expect(find.text('3 left'), findsOneWidget);
      expect(find.textContaining('Limit'), findsNothing);
    });

    testP('the cart stops at the limit too', (tester) async {
      await _pumpCart(
        tester,
        items: [
          {...listingJson('l1', 'Loaf', quantity: 10), 'limitPerCustomer': 2},
        ],
        quantities: [5],
      );
      expect(find.text('2'), findsWidgets);
      expect(find.text('5'), findsNothing);
    });

    // ── Notify me ──
    testP('sold out: offers Notify me, and tells you when you are on the list', (tester) async {
      await AuthService.saveAccessToken('t');
      await _pumpProduct(tester, product: _product(quantity: 0));
      expect(find.text('Notify me when it is back'), findsOneWidget);
      await _tap(tester, find.text('Notify me when it is back'));
      expect(_calls.where((c) => c.method == 'POST' && c.path == AppEndpoints.notifyMe('a')), hasLength(1));
      expect(find.text('We will notify you'), findsOneWidget);
      expect(find.text('Tap again to stop waiting.'), findsOneWidget);
    });

    testP('tapping again stops waiting', (tester) async {
      await AuthService.saveAccessToken('t');
      _waiting = true;
      await _pumpProduct(tester, product: _product(quantity: 0));
      expect(find.text('We will notify you'), findsOneWidget);
      await _tap(tester, find.text('We will notify you'));
      expect(_calls.where((c) => c.method == 'DELETE' && c.path == AppEndpoints.notifyMe('a')), hasLength(1));
      expect(find.text('Notify me when it is back'), findsOneWidget);
    });

    testP("shows the server's words when it refuses", (tester) async {
      await AuthService.saveAccessToken('t');
      _notifyFails = const FakeResponse(409, {'message': 'This deal has ended.'});
      await _pumpProduct(tester, product: _product(quantity: 0));
      await _tap(tester, find.text('Notify me when it is back'));
      expect(find.text('This deal has ended.'), findsOneWidget);
      expect(find.text('Notify me when it is back'), findsOneWidget);
    });

    testP('not offered once the pickup window has ended', (tester) async {
      await _pumpProduct(tester, product: _product(quantity: 0, endsIn: const Duration(minutes: -5)));
      expect(find.text('Notify me when it is back'), findsNothing);
    });

    testP('a signed-out visitor is asked to log in, and nothing is sent', (tester) async {
      await _pumpProduct(tester, product: _product(quantity: 0));
      await _tap(tester, find.text('Notify me when it is back'));
      expect(find.textContaining('LOG IN TO GET NOTIFIED'), findsOneWidget);
      expect(_calls.where((c) => c.method == 'POST' && c.path == AppEndpoints.notifyMe('a')), isEmpty);
    });

    testP('over: says the window ended', (tester) async {
      await _pumpProduct(tester, product: _product(endsIn: const Duration(minutes: -5)));
      expect(find.text('NO LONGER AVAILABLE'), findsOneWidget);
      expect(find.textContaining('The pickup window for this item has ended'), findsOneWidget);
      expect(find.text('Pickup ended'), findsOneWidget);
      expect(find.text('Add to cart'), findsNothing);
      expect(find.text('Buy now'), findsNothing);
    });

    testP('Browse more opens the category', (tester) async {
      await _pumpProduct(tester, product: _product(quantity: 0));
      await _tap(tester, find.text('Browse more deals'));
      expect(find.text('ROUTE:/browse/category'), findsOneWidget);
    });

    testP('a failed load shows a retry', (tester) async {
      _next = null;
      useSurface(tester, const Size(390, 900));
      await tester.pumpWidget(hostScreen(
        initial: '/screen',
        screens: {'/screen': ListingDetailScreen(listingId: 'a', clock: () => kNow)},
        marks: _marks,
      ));
      await _settle(tester);
      expect(find.text('We could not load this deal'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
    });
  });

  // ───────────────────────── Cart ─────────────────────────
  group('Cart', () {
    final sourdough = listingJson('a', 'Artisanal Sourdough',
        quantity: 5, fulfillment: 'delivery');
    final croissants = listingJson('b', 'Butter Croissants Box', price: 2200, original: 5000, quantity: 3);
    final avocados = listingJson('c', 'Hass Avocados',
        shop: 'Kimironko Farmers Market', shopId: 'b2', category: 'fruit-veg', price: 1800, original: 4500);

    testP('an empty cart invites you to browse', (tester) async {
      await _pumpCart(tester);
      expect(find.text('YOUR CART IS EMPTY'), findsOneWidget);
      await _tap(tester, find.text('Browse deals'));
      expect(find.text('ROUTE:/browse'), findsOneWidget);
    });

    testP('shows items grouped by shop with the order summary', (tester) async {
      await _pumpCart(tester, items: [sourdough, croissants, avocados]);
      expect(find.text('YOUR CART'), findsWidgets);
      expect(find.text('3 items'), findsOneWidget);
      expect(find.text('Brioche Bakery Kigali'), findsOneWidget); // once: grouped
      expect(find.text('Kimironko Farmers Market'), findsOneWidget);
      expect(find.text('ORDER SUMMARY'), findsOneWidget);
      // 6,000 + 5,000 + 4,500 originals; 2,400 + 2,200 + 1,800 to pay.
      expect(find.text('Subtotal (3 items)'), findsOneWidget);
      expect(find.text('RWF 15,500'), findsOneWidget);
      expect(find.text('-RWF 9,100'), findsOneWidget);
      expect(find.text('Free'), findsOneWidget);
      expect(find.text('RWF 6,400'), findsWidgets); // total (summary and bar)
    });

    testP('pickup shows where and when for each shop', (tester) async {
      await _pumpCart(tester, items: [sourdough, avocados]);
      expect(find.text('Brioche Bakery Kigali Pickup Counter'), findsOneWidget);
      expect(find.text('Kimironko Farmers Market Pickup Counter'), findsOneWidget);
      expect(find.textContaining('Closes in'), findsWidgets);
      expect(find.textContaining('Today, '), findsWidgets);
      expect(find.text('View directions on map'), findsWidgets);
    });

    testP('the steppers add, remove and delete', (tester) async {
      await _pumpCart(tester, items: [sourdough], quantities: [2]);
      final container = ProviderScope.containerOf(tester.element(find.byType(CartScreen)));
      expect(find.text('2'), findsOneWidget);
      await _tap(tester, find.byIcon(Symbols.add));
      expect(container.read(cartProvider).single.quantity, 3);
      await _tap(tester, find.byIcon(Symbols.remove));
      await _tap(tester, find.byIcon(Symbols.remove));
      // At 1 the minus becomes a bin; pressing it removes the item.
      expect(find.byIcon(Symbols.delete), findsOneWidget);
      await _tap(tester, find.byIcon(Symbols.delete));
      expect(container.read(cartProvider), isEmpty);
      expect(find.text('YOUR CART IS EMPTY'), findsOneWidget);
    });

    testP('the + stops at the shop\'s stock and says so', (tester) async {
      await _pumpCart(tester, items: [croissants], quantities: [3]);
      expect(find.text('That is all they have'), findsOneWidget);
      final container = ProviderScope.containerOf(tester.element(find.byType(CartScreen)));
      await _tap(tester, find.byIcon(Symbols.add));
      expect(container.read(cartProvider).single.quantity, 3);
    });

    testP('Clear asks first, then empties the cart', (tester) async {
      await _pumpCart(tester, items: [sourdough]);
      await _tap(tester, find.text('Clear cart'));
      expect(find.text('CLEAR CART?'), findsOneWidget);
      await _tap(tester, find.text('Keep items'));
      expect(find.text('YOUR CART'), findsWidgets);
      await _tap(tester, find.text('Clear cart'));
      await _tap(tester, find.text('Clear').last);
      expect(find.text('YOUR CART IS EMPTY'), findsOneWidget);
    });

    testP('Delivery shows the courier, the saved address, notes and a '
        'checkout-time fee', (tester) async {
      await AuthService.saveAccessToken('t');
      await _pumpCart(tester, items: [sourdough]);
      await _tap(tester, find.text('Delivery'));
      final container = ProviderScope.containerOf(tester.element(find.byType(CartScreen)));
      expect(container.read(fulfillmentProvider), 'delivery');
      expect(find.text('CHOPNOW COURIER'), findsOneWidget);
      expect(find.text('Delivery address'), findsOneWidget);
      expect(find.text('KG 674 St, Kimironko'), findsOneWidget);
      expect(find.text('ORDER BREAKDOWN'), findsOneWidget);
      expect(find.text('Delivery fee'), findsOneWidget);
      expect(find.text('Confirmed at checkout'), findsOneWidget);
      expect(find.text('Items total'), findsWidgets);
      expect(find.text('Brioche Bakery Kigali Pickup Counter'), findsNothing);

      await tester.enterText(find.byType(TextField), 'Blue gate, call on arrival');
      await _settle(tester);
      expect(container.read(deliveryNotesProvider), 'Blue gate, call on arrival');

      await _tap(tester, find.text('Pickup'));
      expect(container.read(fulfillmentProvider), 'pickup');
      expect(find.text('CHOPNOW COURIER'), findsNothing);
    });

    testP('Delivery with no saved address asks for one', (tester) async {
      _calls = installFakeApi(extra: (o) {
        if (o.path == AppEndpoints.profile) {
          return FakeResponse(200, {
            'user': {...userJson(), 'addresses': <dynamic>[]},
          });
        }
        return null;
      });
      await AuthService.saveAccessToken('t');
      await _pumpCart(tester, items: [sourdough]);
      await _tap(tester, find.text('Delivery'));
      expect(find.text('Add where we should deliver'), findsOneWidget);
      expect(find.text('Add a delivery address to continue.'), findsOneWidget);
      // Checkout without an address opens the add-address form right here
      // (no detour through the My addresses page).
      await _tap(tester, find.text('Checkout'));
      expect(find.text('ADD ADDRESS'), findsOneWidget);
      expect(find.text('ROUTE:/profile/addresses'), findsNothing);
    });

    testP('a pickup-only shop greys out Delivery and says why', (tester) async {
      await AuthService.saveAccessToken('t');
      final pie = listingJson('p', 'Pickup Pie', shop: 'Corner Bakery', shopId: 'b9');
      await _pumpCart(tester, items: [sourdough, pie]);
      final container = ProviderScope.containerOf(tester.element(find.byType(CartScreen)));
      // Names the item: the same shop may well deliver its other food.
      expect(
          find.text('Pickup Pie is pickup only, so this cart cannot be delivered. '
              'Collect your order yourself, or remove it to have the rest delivered.'),
          findsOneWidget);
      await _tap(tester, find.text('Delivery'));
      // The tap does nothing: no courier banner, still pickup.
      expect(find.text('CHOPNOW COURIER'), findsNothing);
      expect(container.read(effectiveFulfillmentProvider), 'pickup');
      // Even if a stale choice said delivery, the cart stays on pickup.
      container.read(fulfillmentProvider.notifier).state = 'delivery';
      await _settle(tester);
      expect(find.text('CHOPNOW COURIER'), findsNothing);
      expect(container.read(effectiveFulfillmentProvider), 'pickup');
    });

    testP('a cart of only pickup food does not offer to deliver the rest',
        (tester) async {
      await AuthService.saveAccessToken('t');
      await _pumpCart(tester, items: [
        listingJson('p', 'Pickup Pie', shop: 'Corner Bakery', shopId: 'b9'),
        listingJson('q', 'Pickup Bun', shop: 'Corner Bakery', shopId: 'b9'),
      ]);
      expect(
          find.text('Pickup Pie and Pickup Bun are pickup only, so this cart '
              'cannot be delivered. Collect your order yourself.'),
          findsOneWidget);
    });

    testP('removing the pickup-only item brings Delivery back', (tester) async {
      await AuthService.saveAccessToken('t');
      final pie = listingJson('p', 'Pickup Pie', shop: 'Corner Bakery', shopId: 'b9');
      await _pumpCart(tester, items: [sourdough, pie]);
      final container = ProviderScope.containerOf(tester.element(find.byType(CartScreen)));
      container.read(cartProvider.notifier).removeItem('p');
      await _settle(tester);
      expect(find.textContaining('pickup only'), findsNothing);
      await _tap(tester, find.text('Delivery'));
      expect(container.read(effectiveFulfillmentProvider), 'delivery');
      expect(find.text('CHOPNOW COURIER'), findsOneWidget);
    });

    testP('tapping the address lets you pick another for this order only', (tester) async {
      _calls = installFakeApi(extra: (o) {
        if (o.path == AppEndpoints.profile) {
          return FakeResponse(200, {
            'user': {
              ...userJson(),
              'addresses': [
                {'_id': 'a1', 'label': 'Home', 'street': 'KG 674 St, Kimironko', 'isDefault': true},
                {'_id': 'a2', 'label': 'Work', 'street': 'KN 4 Ave, Nyarugenge'},
              ],
            },
          });
        }
        return null;
      });
      await AuthService.saveAccessToken('t');
      await _pumpCart(tester, items: [sourdough]);
      await _tap(tester, find.text('Delivery'));
      expect(find.text('KG 674 St, Kimironko'), findsOneWidget);
      await _tap(tester, find.text('KG 674 St, Kimironko'));
      expect(find.text('DELIVER TO'), findsOneWidget);
      await _tap(tester, find.text('Work'));
      expect(find.text('KN 4 Ave, Nyarugenge'), findsOneWidget);
      expect(find.text('KG 674 St, Kimironko'), findsNothing);
      final container = ProviderScope.containerOf(tester.element(find.byType(CartScreen)));
      expect(container.read(selectedAddressIdProvider), 'a2');
      // The default is untouched: no request changed it.
      expect(_calls.where((c) => c.method == 'PUT'), isEmpty);
    });

    testP('Edit address asks which address to edit, then opens its form', (tester) async {
      _calls = installFakeApi(extra: (o) {
        if (o.path == AppEndpoints.profile) {
          return FakeResponse(200, {
            'user': {
              ...userJson(),
              'addresses': [
                {'_id': 'a1', 'label': 'Home', 'street': 'KG 674 St, Kimironko', 'isDefault': true},
                {'_id': 'a2', 'label': 'Work', 'street': 'KN 4 Ave, Nyarugenge'},
              ],
            },
          });
        }
        return null;
      });
      await AuthService.saveAccessToken('t');
      await _pumpCart(tester, items: [sourdough]);
      await _tap(tester, find.text('Delivery'));
      await _tap(tester, find.text('Edit address'));
      expect(find.text('EDIT WHICH ADDRESS?'), findsOneWidget);
      await _tap(tester, find.text('Work'));
      expect(find.text('EDIT ADDRESS'), findsOneWidget);
      expect(find.text('Save Changes'), findsOneWidget);
    });

    testP('with no address, tapping the address card opens the add form', (tester) async {
      _calls = installFakeApi(extra: (o) {
        if (o.path == AppEndpoints.profile) {
          return FakeResponse(200, {
            'user': {...userJson(), 'addresses': <dynamic>[]},
          });
        }
        return null;
      });
      await AuthService.saveAccessToken('t');
      await _pumpCart(tester, items: [sourdough]);
      await _tap(tester, find.text('Delivery'));
      await _tap(tester, find.text('Add where we should deliver'));
      expect(find.text('ADD ADDRESS'), findsOneWidget);
    });

    testP('Checkout opens checkout', (tester) async {
      await _pumpCart(tester, items: [sourdough]);
      await _tap(tester, find.text('Checkout'));
      expect(find.text('ROUTE:/checkout'), findsOneWidget);
    });
  });
}
