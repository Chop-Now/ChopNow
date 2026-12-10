@Tags(['golden'])
library;

import 'package:chopnow/core/api/api_endpoints.dart';
import 'package:chopnow/core/models/listing_model.dart';
import 'package:chopnow/core/providers/auth_provider.dart';
import 'package:chopnow/core/providers/cart_provider.dart';
import 'package:chopnow/core/providers/fulfillment_provider.dart';
import 'package:chopnow/core/services/auth_service.dart';
import 'package:chopnow/features/cart/cart_screen.dart';
import 'package:chopnow/features/home/discovery_providers.dart';
import 'package:chopnow/features/listings/listing_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/discovery_kit.dart';
import '../helpers/fake_dio_adapter.dart';
import '../helpers/fake_secure_storage.dart';
import '../helpers/load_fonts.dart';
import '../helpers/screen_harness.dart';

/// Snapshots of flow 4 (product and cart) at the Stitch width (390). Run with:
///   flutter test --run-skipped --tags golden --update-goldens test/ui/flow4_visual_test.dart
Map<String, dynamic> _product({bool soldOut = false}) => {
      ...listingJson('a', 'Artisanal Sourdough Loaf',
          price: 1800, original: 4500, quantity: soldOut ? 0 : 4, distance: 1.2,
          endsIn: const Duration(hours: 1, minutes: 45)),
      'description':
          'Naturally leavened rustic country loaf baked fresh this morning using traditional wild sourdough starter and stone-ground wheat flour. Crisp blistered crust with an airy, open crumb and gentle tang.',
      'co2Saved': 2,
      'nutritionalInfo': {'allergens': ['Gluten', 'Dairy']},
      'business': {
        '_id': 'b1',
        'name': 'Brioche Bakery Kigali',
        'address': {'street': 'Nyarutarama, KG 9 Ave'},
        'rating': {'average': 4.8, 'count': 142},
        'verification': {'status': 'verified'},
      },
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBrandFonts);
  var soldOut = false;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    installFakeApi(extra: (o) {
      if (o.path == AppEndpoints.listingById('a')) {
        return FakeResponse(200, {'listing': _product(soldOut: soldOut)});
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
    bool sold = false,
    List<Map<String, dynamic>> cart = const [],
    bool delivery = false,
    Future<void> Function(WidgetTester t)? act,
  }) {
    testWidgets(name, (tester) async {
      soldOut = sold;
      if (signedIn) await AuthService.saveAccessToken('t');
      useSurface(tester, Size(390, height));
      await tester.pumpWidget(
        hostScreen(
          initial: '/screen',
          screens: {'/screen': screen()},
          marks: const ['/cart', '/checkout'],
          overrides: [
            listingsProvider.overrideWith((ref) async => [
                  ...sampleDeals(),
                  listingJson('d', 'Butter Croissants Box (4x)',
                      shop: 'Baso Patissier', shopId: 'b4', price: 2200, original: 5000, distance: 0.9),
                  listingJson('e', 'Garlic & Rosemary Focaccia',
                      shop: 'Inzora Rooftop Cafe', shopId: 'b5', price: 1500, original: 3500, distance: 2.4),
                ]),
            currentPositionProvider.overrideWith((ref) async => null),
          ],
        ),
      );
      await settle(tester);
      final c = ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));
      c.read(authProvider);
      for (final item in cart) {
        c.read(cartProvider.notifier).addItem(Listing.fromJson(item));
      }
      if (delivery) c.read(fulfillmentProvider.notifier).state = 'delivery';
      await settle(tester);
      await act?.call(tester);
      await settle(tester);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/flow4_$name.png'));
      await closeSocket(tester);
    });
  }

  final cartItems = [
    listingJson('a', 'Artisanal Sourdough Loaf', price: 1800, original: 4500, fulfillment: 'delivery'),
    listingJson('b', 'Butter Croissants Box (2x)', price: 2200, original: 5000, shopId: 'b1', fulfillment: 'delivery'),
  ];

  snap('01_product', () => ListingDetailScreen(listingId: 'a', clock: () => kNow), height: 1900);
  snap('02_added_sheet', () => ListingDetailScreen(listingId: 'a', clock: () => kNow), height: 900,
      act: (t) async {
    await t.tap(find.text('Add to cart'));
  });
  snap('03_sold_out', () => ListingDetailScreen(listingId: 'a', clock: () => kNow), height: 1500, sold: true);
  snap('04_cart_pickup', () => CartScreen(clock: () => kNow), height: 1700, cart: cartItems);
  snap('05_cart_delivery', () => CartScreen(clock: () => kNow), height: 1700, cart: cartItems, delivery: true);
  snap('06_cart_empty', () => CartScreen(clock: () => kNow));
}
