import 'package:chopnow/core/api/api_endpoints.dart';
import 'package:chopnow/features/business/dashboard/vendor_dashboard_screen.dart';
import 'package:chopnow/features/business/listings/edit_listing_screen.dart';
import 'package:chopnow/features/business/listings/listing_form_state.dart';
import 'package:chopnow/features/business/listings/listing_published_screen.dart';
import 'package:chopnow/features/business/listings/listings_screen.dart';
import 'package:chopnow/features/business/listings/new_listing_step1_screen.dart';
import 'package:chopnow/features/business/listings/new_listing_step2_screen.dart';
import 'package:chopnow/features/business/listings/listing_form_kit.dart' show PickerBox;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/discovery_kit.dart';
import '../helpers/fake_dio_adapter.dart';
import '../helpers/fake_secure_storage.dart';
import '../helpers/load_fonts.dart';
import '../helpers/orders_host.dart';
import '../helpers/orders_kit.dart';
import '../helpers/screen_harness.dart';

/// The vendor dashboard and listing screens at every phone size and 130% text,
/// with long names, big numbers and every listing state.

late List<Map<String, dynamic>> _listings;
late List<Map<String, dynamic>> _orders;
late Map<String, dynamic> _shop;

const _long = 'The Very Long Named Artisanal Sourdough Country Loaf With Rosemary, Sea Salt & Olive Oil Special Edition';

DateTime clock() => kNow;

Map<String, dynamic> vListing(String id, String title,
        {String status = 'active', int qty = 4, String unit = 'loaves', int price = 1800, int original = 4500, Duration ends = const Duration(hours: 2, minutes: 15)}) =>
    {
      '_id': id,
      'title': title,
      'description': 'Fresh from the oven this morning',
      'category': 'baked-goods',
      'status': status,
      'createdAt': kNow.subtract(const Duration(hours: 5)).toUtc().toIso8601String(),
      'pricing': {'price': price, 'originalPrice': original},
      'inventory': {'quantity': qty, 'unit': unit},
      'images': const <String>[],
      'timeWindow': {
        'availableFrom': kNow.subtract(const Duration(hours: 3)).toUtc().toIso8601String(),
        'availableUntil': kNow.add(ends).toUtc().toIso8601String(),
      },
    };

Map<String, dynamic> shop({String name = 'Brioche Artisan Bakery'}) => {
      '_id': 'b1',
      'name': name,
      'type': 'bakery',
      'status': 'active',
      'address': {'street': 'KG 9 Ave, House 14, Nyarutarama Extension Sector, Kigali, Rwanda'},
      'verification': {'status': 'approved'},
      'businessHours': [
        for (final d in ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'])
          {'day': d, 'from': '00:00', 'to': '23:59', 'closed': false},
      ],
    };

class _Case {
  const _Case(this.name, this.run);

  final String name;
  final Future<void> Function(WidgetTester t, double scale, Size size) run;
}

const _marks = [
  '/business/listings',
  '/business/listings/new',
  '/business/listings/new/details',
  '/business/listings/published',
  '/business/listings/:id/edit',
  '/business/orders',
  '/business/orders/verify',
  '/business/orders/:id',
  '/business/more',
  '/business/dashboard',
  '/business/pending-review',
  '/business/verify',
  '/business/approved',
  '/notifications',
  '/listings/:id',
];

Future<void> _show(WidgetTester t, Widget screen, double scale, Size size, {void Function(ProviderContainer c)? prepare}) async {
  final c = await pumpOrderScreen(t, screen, Nav(), size: size, scale: scale, extraMarks: _marks);
  await settle(t);
  prepare?.call(c);
  await t.pump();
  await settle(t);
  await t.pump(const Duration(milliseconds: 800));
}

ListingDraft _draft({String name = _long}) => ListingDraft(
      photo: const TakenPhoto(path: '/tmp/none.jpg', name: 'sourdough_batch_04_final_edit_for_the_morning_rush.jpg', bytes: 1887436),
      name: name,
      category: 'baked-goods',
      description: 'Freshly baked naturally leavened sourdough loaf from this morning. Crisp rustic crust and tender interior.',
      original: '4500',
      offer: '1800',
      stock: '10',
      unit: 'loaves',
      allergens: const ['Gluten', 'May contain sesame', 'Tree nuts and peanuts from the shared kitchen'],
      dietary: const ['vegetarian', 'halal'],
    );

final _cases = <_Case>[
  _Case('dashboard busy', (t, s, z) async {
    _shop = shop(name: _long);
    _orders = [
      for (var i = 0; i < 4; i++)
        orderJson(
          id: 'o$i',
          status: i == 0 ? 'pending' : (i == 1 ? 'confirmed' : (i == 2 ? 'preparing' : 'ready_for_pickup')),
          subtotal: 1234567.0,
          items: [
            orderItem('l1', _long, 1800, 3),
            orderItem('l2', 'Butter Croissants Box with Almond Filling', 2200, 2),
          ],
        ),
    ];
    _listings = [vListing('l1', _long, qty: 4000)];
    await _show(t, const VendorDashboardScreen(clock: clock), s, z);
  }),
  _Case('dashboard empty', (t, s, z) async {
    await _show(t, const VendorDashboardScreen(clock: clock), s, z);
  }),
  _Case('listings many', (t, s, z) async {
    _listings = [
      vListing('l1', _long),
      vListing('l2', 'Butter Croissant Box', qty: 2, unit: 'boxes', price: 2200, original: 5000),
      vListing('l3', 'Baguette Tradition', status: 'sold_out', qty: 0, price: 1200, original: 2500),
      vListing('l4', 'Old Brioche', ends: const Duration(hours: -2)),
      vListing('l5', 'Mango Juice', status: 'inactive'),
      vListing('l6', 'Draft Cake', status: 'draft'),
    ];
    await _show(t, const VendorListingsScreen(clock: clock), s, z);
  }),
  _Case('listings empty', (t, s, z) => _show(t, const VendorListingsScreen(clock: clock), s, z)),
  _Case('listings searched, nothing found', (t, s, z) async {
    _listings = [vListing('l1', 'Sourdough')];
    await _show(t, const VendorListingsScreen(clock: clock), s, z);
    await t.enterText(find.byType(TextField), 'zzzz');
    await settle(t);
  }),
  _Case('new listing step 1', (t, s, z) => _show(t, const NewListingStep1Screen(), s, z)),
  _Case('new listing step 1 filled with errors', (t, s, z) async {
    await _show(t, const NewListingStep1Screen(), s, z, prepare: (c) => c.read(listingDraftProvider.notifier).update((_) => _draft().copyWith(original: '1000', offer: '2000')));
    await t.tap(find.text('Continue to Step 2'));
    await settle(t);
  }),
  _Case('new listing step 1 empty with errors', (t, s, z) async {
    await _show(t, const NewListingStep1Screen(), s, z);
    await t.tap(find.text('Continue to Step 2'));
    await settle(t);
  }),
  _Case('new listing step 2', (t, s, z) => _show(t, const NewListingStep2Screen(clock: clock), s, z, prepare: (c) => c.read(listingDraftProvider.notifier).update((_) => _draft()))),
  _Case('new listing step 2 empty', (t, s, z) => _show(t, const NewListingStep2Screen(clock: clock), s, z)),
  _Case('listing published', (t, s, z) async {
    _shop = shop(name: _long);
    await _show(t, ListingPublishedScreen(listing: vListing('abc123', _long, qty: 1000), clock: clock), s, z);
  }),
  _Case('edit', (t, s, z) async {
    _listings = [vListing('l1', _long)];
    await _show(t, const EditListingScreen(listingId: 'l1', clock: clock), s, z);
  }),
  _Case('edit sold out', (t, s, z) async {
    _listings = [vListing('l1', 'Baguette', status: 'sold_out', qty: 0)];
    await _show(t, const EditListingScreen(listingId: 'l1', clock: clock), s, z);
  }),
  _Case('edit draft', (t, s, z) async {
    _listings = [vListing('l1', 'Cake', status: 'draft')];
    await _show(t, const EditListingScreen(listingId: 'l1', clock: clock), s, z);
  }),
  _Case('edit relist', (t, s, z) async {
    _listings = [vListing('l1', _long, status: 'sold_out', qty: 0)];
    await _show(t, const EditListingScreen(listingId: 'l1', relist: true, clock: clock), s, z);
  }),
  _Case('edit with errors', (t, s, z) async {
    _listings = [vListing('l1', _long)];
    await _show(t, const EditListingScreen(listingId: 'l1', clock: clock), s, z);
    await t.enterText(find.byType(TextField).at(2), '99999');
    await t.tap(find.text('Save changes'));
    await settle(t);
  }),
  _Case('category sheet', (t, s, z) async {
    await _show(t, const NewListingStep1Screen(), s, z);
    await t.tap(find.text('Select a category'));
    await settle(t);
  }),
  _Case('pickup window sheet', (t, s, z) async {
    _listings = [vListing('l1', 'Sourdough')];
    await _show(t, const EditListingScreen(listingId: 'l1', clock: clock), s, z);
    await t.tap(find.byType(PickerBox).first);
    await settle(t);
  }),
  _Case('store hours sheet', (t, s, z) async {
    await _show(t, const VendorDashboardScreen(clock: clock), s, z);
    await t.tap(find.text('Store Controls'));
    await settle(t);
  }),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBrandFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({'vendor_approved_seen_b1': true});
    _shop = shop();
    _listings = [];
    _orders = [];
    installFakeApi(extra: (o) {
      if (o.method == 'GET' && o.path == AppEndpoints.myBusinesses) {
        return FakeResponse(200, {'businesses': [_shop]});
      }
      if (o.method == 'GET' && o.path == AppEndpoints.listingsByBusiness('b1')) {
        return FakeResponse(200, {'listings': _listings});
      }
      if (o.method == 'GET' && o.path == AppEndpoints.orders) {
        return FakeResponse(200, {'orders': _orders});
      }
      return null;
    });
  });
  tearDown(FakeSecureStorage.uninstall);

  for (final c in _cases) {
    for (final size in phoneSizes.entries) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets('${c.name} @ ${size.key} text x$scale', (tester) async {
          await c.run(tester, scale, Size(size.value.width, 3200));
          final ex = tester.takeException();
          if (ex != null) fail(ex is FlutterError ? ex.toStringDeep() : '$ex');
          // SNAP=true: one picture per screen at 390 wide, for comparing with the designs.
          if (const bool.fromEnvironment('SNAP') && size.key == 'stitch_390x844' && scale == 1.0) {
            await expectLater(find.byType(MaterialApp),
                matchesGoldenFile('goldens/snap/flow9b_${c.name.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')}.png'));
          }
          await closeOrderSocket(tester);
        });
      }
    }
  }
}
