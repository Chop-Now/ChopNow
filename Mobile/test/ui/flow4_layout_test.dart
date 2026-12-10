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

/// Product and cart at every supported phone size and at 130% text, in the
/// states most likely to overflow: sold out, very long names, several photos,
/// delivery with a long address, many cart lines.
Map<String, dynamic> _product({
  bool soldOut = false,
  bool long = false,
  bool photos = false,
}) =>
    {
      ...listingJson(
        'a',
        long
            ? 'Artisanal Sourdough Loaf with Butter Croissants, Rosemary Focaccia and a Very Long Surprise Box Name'
            : 'Artisanal Sourdough Loaf',
        price: 1800,
        original: 4500,
        quantity: soldOut ? 0 : 4,
        distance: 1.2,
      ),
      'description': long
          ? 'Naturally leavened rustic country loaf baked fresh this morning using traditional wild sourdough starter and stone-ground wheat flour. ' * 4
          : 'Naturally leavened rustic country loaf baked fresh this morning.',
      'co2Saved': 2,
      if (photos) 'images': ['https://example.com/1.jpg', 'https://example.com/2.jpg', 'https://example.com/3.jpg'],
      'nutritionalInfo': {'allergens': ['Gluten', 'Dairy', 'Nuts', 'Sesame']},
      'business': {
        '_id': 'b1',
        'name': long ? 'The Very Long Named Brioche Bakery & Patisserie Cafe Kigali Heights' : 'Brioche Bakery Kigali',
        'address': {'street': 'KG 9 Ave, Nyarutarama'},
        'rating': {'average': 4.8, 'count': 142},
        'verification': {'status': 'verified'},
      },
    };

class _Case {
  const _Case(this.name, this.build, {this.product, this.cart = const [], this.delivery = false, this.signedIn = false, this.longAddress = false});

  final String name;
  final Widget Function() build;
  final Map<String, dynamic>? product;
  final List<Map<String, dynamic>> cart;
  final bool delivery;
  final bool signedIn;
  final bool longAddress;
}

Widget _detail() => ListingDetailScreen(listingId: 'a', clock: () => kNow);
Widget _cart() => CartScreen(clock: () => kNow);

final _longShop = listingJson(
  'x',
  'Butter Croissants Box with Seasonal Berries and a Very Long Name',
  shop: 'The Very Long Named Brioche Bakery & Patisserie Cafe Kigali Heights',
  shopId: 'b9',
  quantity: 9,
);

final _cases = <_Case>[
  _Case('product', _detail, product: _product()),
  _Case('product sold out', _detail, product: _product(soldOut: true)),
  _Case('product long text', _detail, product: _product(long: true)),
  _Case('product several photos', _detail, product: _product(photos: true)),
  const _Case('cart empty', _cart),
  _Case('cart pickup', _cart, cart: [listingJson('a', 'Artisanal Sourdough'), listingJson('b', 'Butter Croissants Box', price: 2200, original: 5000, shopId: 'b1'), listingJson('c', 'Hass Avocados', shop: 'Kimironko Farmers Market', shopId: 'b2', category: 'fruit-veg')]),
  _Case('cart long names', _cart, cart: [_longShop]),
  _Case('cart delivery', _cart, delivery: true, signedIn: true, cart: [listingJson('a', 'Artisanal Sourdough', fulfillment: 'delivery')]),
  _Case('cart delivery long address', _cart, delivery: true, signedIn: true, longAddress: true, cart: [_longShop]),
];

Future<void> _settle(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
  await t.pump(const Duration(milliseconds: 50));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBrandFonts);
  var current = _cases.first;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    installFakeApi(extra: (o) {
      if (o.path == AppEndpoints.listingById('a')) {
        return FakeResponse(200, {'listing': current.product ?? _product()});
      }
      if (o.path == AppEndpoints.profile && current.longAddress) {
        return FakeResponse(200, {
          'user': {
            ...userJson(),
            'addresses': [
              {'label': 'Home', 'street': 'KG 674 Street, House Number 24, Kimironko Sector, Gasabo District', 'city': 'Kigali City, Rwanda', 'isDefault': true},
            ],
          },
        });
      }
      return null;
    });
  });
  tearDown(FakeSecureStorage.uninstall);

  for (final c in _cases) {
    for (final size in phoneSizes.entries) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets('${c.name} @ ${size.key} text x$scale', (tester) async {
          current = c;
          if (c.signedIn) await AuthService.saveAccessToken('t');
          useSurface(tester, size.value);
          await tester.pumpWidget(
            hostScreen(
              initial: '/screen',
              screens: {'/screen': c.build()},
              marks: const ['/cart', '/checkout', '/browse'],
              textScale: scale,
              overrides: [
                listingsProvider.overrideWith((ref) async => sampleDeals()),
                currentPositionProvider.overrideWith((ref) async => null),
              ],
            ),
          );
          await _settle(tester);
          final container = ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));
          container.read(authProvider);
          for (final item in c.cart) {
            final l = Listing.fromJson(item);
            for (var n = 0; n < 2; n++) {
              container.read(cartProvider.notifier).addItem(l);
            }
          }
          if (c.delivery) container.read(fulfillmentProvider.notifier).state = 'delivery';
          await _settle(tester);
          expect(tester.takeException(), isNull);
          // SNAP=true: one picture per screen at 390 wide, for comparing with the designs.
          if (const bool.fromEnvironment('SNAP') && size.key == 'stitch_390x844' && scale == 1.0) {
            await expectLater(find.byType(MaterialApp),
                matchesGoldenFile('goldens/snap/flow4_${c.name.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')}.png'));
          }
          await closeSocket(tester);
        });
      }
    }
  }
}
