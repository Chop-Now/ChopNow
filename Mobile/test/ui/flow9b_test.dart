import 'dart:async';

import 'package:chopnow/core/api/api_endpoints.dart';
import 'package:chopnow/core/providers/auth_provider.dart';
import 'package:chopnow/core/providers/vendor_provider.dart';
import 'package:chopnow/core/utils/vendor_listing.dart';
import 'package:chopnow/features/business/dashboard/vendor_dashboard_screen.dart';
import 'package:chopnow/features/business/listings/edit_listing_screen.dart';
import 'package:chopnow/features/business/listings/listing_form_state.dart';
import 'package:chopnow/features/business/listings/listing_published_screen.dart';
import 'package:chopnow/features/business/listings/listings_screen.dart';
import 'package:chopnow/features/business/listings/new_listing_step1_screen.dart';
import 'package:chopnow/features/business/listings/new_listing_step2_screen.dart';
import 'package:chopnow/ui/widgets/cn_switch.dart';
import 'package:dio/dio.dart';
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

late Map<String, dynamic> _shop;
late List<Map<String, dynamic>> _listings;
late List<Map<String, dynamic>> _orders;
FutureOr<FakeResponse?> Function(RequestOptions)? _override;
late List<RequestOptions> _calls;
late Nav _nav;
TakenPhoto? _nextPhoto;
final _uploads = <String>[];
Object? _uploadError;

Map<String, dynamic> shopJson(
        {List<Map<String, dynamic>>? hours,
        String verification = 'approved'}) =>
    {
      '_id': 'b1',
      'name': 'Brioche Artisan Bakery',
      'type': 'bakery',
      'status': 'active',
      'phone': '+250788345678',
      'address': {'street': 'KG 9 Ave, Nyarutarama'},
      'verification': {'status': verification},
      if (hours != null) 'businessHours': hours,
    };

/// Open every day, all day: the dashboard says "Store Open" whatever the clock.
List<Map<String, dynamic>> openAllDay() => [
      for (final d in [
        'Monday',
        'Tuesday',
        'Wednesday',
        'Thursday',
        'Friday',
        'Saturday',
        'Sunday'
      ])
        {'day': d, 'from': '00:00', 'to': '23:59', 'closed': false},
    ];

Map<String, dynamic> vListing(
  String id,
  String title, {
  String status = 'active',
  int qty = 4,
  String unit = 'loaves',
  num price = 1800,
  num original = 4500,
  Duration ends = const Duration(hours: 2, minutes: 15),
  String category = 'baked-goods',
  String description = 'Fresh from the oven this morning',
  DateTime? created,
}) =>
    {
      '_id': id,
      'title': title,
      'description': description,
      'category': category,
      'status': status,
      'createdAt': (created ?? kNow.subtract(const Duration(hours: 5)))
          .toUtc()
          .toIso8601String(),
      'pricing': {'price': price, 'originalPrice': original},
      'inventory': {'quantity': qty, 'unit': unit},
      'images': const <String>[],
      'timeWindow': {
        'availableFrom':
            kNow.subtract(const Duration(hours: 3)).toUtc().toIso8601String(),
        'availableUntil': kNow.add(ends).toUtc().toIso8601String(),
      },
    };

Iterable<RequestOptions> _sent(String method, String path) =>
    _calls.where((c) => c.method == method && c.path == path);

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

DateTime clock() => kNow;

Future<ProviderContainer> open(WidgetTester t, Widget screen,
    {Size size = const Size(390, 3200)}) async {
  final c = await pumpOrderScreen(
    t,
    screen,
    _nav,
    size: size,
    extraMarks: _marks,
    overrides: [
      listingPhotoTakerProvider.overrideWithValue(() async => _nextPhoto),
      listingPhotoUploaderProvider.overrideWithValue((id, path) async {
        if (_uploadError != null) throw _uploadError!;
        _uploads.add('$id|$path');
        return ['https://img.example/$id.jpg'];
      }),
    ],
  );
  await settle(t);
  await t.pump(const Duration(milliseconds: 800));
  return c;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBrandFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({'vendor_approved_seen_b1': true});
    _shop = shopJson(hours: openAllDay());
    _listings = [];
    _orders = [];
    _override = null;
    _nav = Nav();
    _nextPhoto = null;
    _uploads.clear();
    _uploadError = null;
    _calls = installFakeApi(extra: (o) async {
      if (o.method == 'POST' && o.path == AppEndpoints.switchRole) {
        return const FakeResponse(200, {'success': true});
      }
      final custom = await _override?.call(o);
      if (custom != null) return custom;
      if (o.method == 'GET' && o.path == AppEndpoints.myBusinesses) {
        return FakeResponse(200, {
          'businesses': [_shop]
        });
      }
      if (o.method == 'GET' &&
          o.path == AppEndpoints.listingsByBusiness('b1')) {
        return FakeResponse(200, {'listings': _listings});
      }
      if (o.method == 'GET' && o.path == AppEndpoints.orders) {
        return FakeResponse(200, {'orders': _orders});
      }
      return null;
    });
  });
  tearDown(FakeSecureStorage.uninstall);

  // ───────────────────────── Dashboard ─────────────────────────
  group('Dashboard', () {
    testWidgets('shows the shop, the store state, and today\'s numbers',
        (t) async {
      _orders = [
        orderJson(id: 'o1', status: 'confirmed', subtotal: 4000),
        orderJson(
            id: 'o2',
            status: 'completed',
            subtotal: 2500,
            timestamps: {'completedAt': kNow.toUtc().toIso8601String()}),
      ];
      _listings = [
        vListing('l1', 'Sourdough', qty: 4),
        vListing('l2', 'Croissants', qty: 6)
      ];
      await open(t, const VendorDashboardScreen(clock: clock));
      expect(find.text('BRIOCHE ARTISAN BAKERY'), findsOneWidget);
      expect(find.text('Store Open'), findsOneWidget);
      expect(find.text('6,500'), findsOneWidget); // 4,000 + 2,500 sold today
      expect(find.text('To prepare'), findsOneWidget);
      expect(find.text('Surplus left'), findsOneWidget);
      expect(find.text('10'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets(
        'a shop list refused before the role switch is read again after it',
        (t) async {
      // The server refuses /businesses/my while the account is in customer
      // mode. That failure used to stay cached and greet the owner with
      // "We couldn't load your shop" right after switching.
      var fail = true;
      _override = (o) async => (fail && o.path == AppEndpoints.myBusinesses)
          ? const FakeResponse(403, {'message': 'Not allowed for this role'})
          : null;
      final c = await open(t, const VendorDashboardScreen(clock: clock));
      expect(find.text("We couldn't load your shop"), findsOneWidget);
      fail = false;
      unawaited(c.read(authProvider.notifier).switchRole('business_owner'));
      await settle(t);
      await t.pump(const Duration(seconds: 2));
      expect(find.text('BRIOCHE ARTISAN BAKERY'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('a closed shop says so', (t) async {
      _shop = shopJson(hours: [
        for (final d in [
          'Monday',
          'Tuesday',
          'Wednesday',
          'Thursday',
          'Friday',
          'Saturday',
          'Sunday'
        ])
          {'day': d, 'closed': true},
      ]);
      await open(t, const VendorDashboardScreen(clock: clock));
      expect(find.text('Store Closed'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('an empty day reads well: no sales, all caught up', (t) async {
      await open(t, const VendorDashboardScreen(clock: clock));
      expect(find.textContaining('No sales yet today'), findsOneWidget);
      expect(find.textContaining('All caught up'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('a new order can be accepted from the dashboard', (t) async {
      _orders = [
        orderJson(id: 'o1', status: 'pending', paymentStatus: 'completed')
      ];
      await open(t, const VendorDashboardScreen(clock: clock));
      expect(find.text('Pending'), findsWidgets);
      await tapIt(t, find.text('Accept order'));
      final put = _sent('PUT', AppEndpoints.orderStatus('o1')).single;
      expect((put.data as Map)['status'], 'confirmed');
      expect(find.text('Order accepted'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('a server refusal is shown in its own words', (t) async {
      _orders = [orderJson(id: 'o1', status: 'pending')];
      _override = (o) async =>
          o.method == 'PUT' && o.path == AppEndpoints.orderStatus('o1')
              ? const FakeResponse(
                  400, {'message': 'This order was already cancelled'})
              : null;
      await open(t, const VendorDashboardScreen(clock: clock));
      await tapIt(t, find.text('Accept order'));
      expect(find.text('This order was already cancelled'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('quick actions open their screens', (t) async {
      await open(t, const VendorDashboardScreen(clock: clock));
      await tapIt(t, find.text('Scan code'));
      expect(_nav.last, '/business/orders/verify');
      await closeOrderSocket(t);
    });

    testWidgets('New listing starts a fresh form and opens step 1', (t) async {
      final c = await open(t, const VendorDashboardScreen(clock: clock));
      c
          .read(listingDraftProvider.notifier)
          .update((d) => d.copyWith(name: 'left over'));
      await tapIt(t, find.text('New listing'));
      expect(_nav.last, '/business/listings/new');
      expect(c.read(listingDraftProvider).name, '');
      await closeOrderSocket(t);
    });

    testWidgets('store controls opens the hours sheet and saves them',
        (t) async {
      _override = (o) async =>
          o.method == 'PUT' && o.path == AppEndpoints.businessById('b1')
              ? const FakeResponse(200, {'ok': true})
              : null;
      await open(t, const VendorDashboardScreen(clock: clock));
      await tapIt(t, find.text('Store Controls'));
      expect(find.text('Save hours'), findsOneWidget);
      await tapIt(t, find.text('Save hours'));
      final body =
          _sent('PUT', AppEndpoints.businessById('b1')).single.data as Map;
      expect((body['businessHours'] as List).length, 7);
      await closeOrderSocket(t);
    });

    testWidgets(
        'pausing orders saves at once and the switch is undone if the server refuses',
        (t) async {
      _override = (o) async =>
          o.method == 'PUT' && o.path == AppEndpoints.businessById('b1')
              ? const FakeResponse(200, {'ok': true})
              : null;
      await open(t, const VendorDashboardScreen(clock: clock));
      await tapIt(t, find.text('Store Controls'));
      expect(find.text('Take new orders'), findsOneWidget);
      await tapIt(t, find.byType(CnSwitch));
      // A stray tap must not pause the shop: it asks first, and nothing is sent yet.
      expect(find.text('PAUSE NEW ORDERS?'), findsOneWidget);
      expect(_sent('PUT', AppEndpoints.businessById('b1')), isEmpty);
      await tapIt(t, find.text('Keep taking orders'));
      expect(_sent('PUT', AppEndpoints.businessById('b1')), isEmpty);
      expect(find.text('Customers can order from you.'), findsOneWidget);
      await tapIt(t, find.byType(CnSwitch));
      await tapIt(t, find.text('Pause orders'));
      final body =
          _sent('PUT', AppEndpoints.businessById('b1')).single.data as Map;
      expect(body, {'acceptingOrders': false});
      expect(find.textContaining('Paused: customers can see your shop'),
          findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('a refused pause is undone and explained', (t) async {
      _override = (o) async => o.method == 'PUT' &&
              o.path == AppEndpoints.businessById('b1')
          ? const FakeResponse(400, {'message': 'Could not update the shop'})
          : null;
      await open(t, const VendorDashboardScreen(clock: clock));
      await tapIt(t, find.text('Store Controls'));
      await tapIt(t, find.byType(CnSwitch));
      await tapIt(t, find.text('Pause orders'));
      expect(find.text('Could not update the shop'), findsOneWidget);
      expect(find.text('Customers can order from you.'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('a paused shop shows Orders paused on its dashboard',
        (t) async {
      _shop = {...shopJson(hours: openAllDay()), 'acceptingOrders': false};
      await open(t, const VendorDashboardScreen(clock: clock));
      expect(find.text('Orders paused'), findsOneWidget);
      expect(find.text('Paused'), findsOneWidget); // the Store Controls tile
      await closeOrderSocket(t);
    });

    testWidgets('a shop still being reviewed is sent to its application',
        (t) async {
      _shop = shopJson(verification: 'pending');
      await open(t, const VendorDashboardScreen(clock: clock));
      expect(_nav.last, '/business/pending-review');
      await closeOrderSocket(t);
    });

    testWidgets(
        'an admin rescinding the shop while the app is open moves the owner to the review screen',
        (t) async {
      await open(t, const VendorDashboardScreen(clock: clock));
      expect(_nav.last, isNot('/business/pending-review'));
      _shop = shopJson(verification: 'pending');
      // The feed re-reads the shop every 45 seconds.
      await t.pump(const Duration(seconds: 46));
      await settle(t);
      expect(_nav.last, '/business/pending-review');
      await closeOrderSocket(t);
    });

    testWidgets('a shop not yet verified is sent to verification', (t) async {
      _shop = shopJson(verification: 'unverified');
      await open(t, const VendorDashboardScreen(clock: clock));
      expect(_nav.last, '/business/verify');
      await closeOrderSocket(t);
    });

    testWidgets('a newly approved shop sees the approval once', (t) async {
      SharedPreferences.setMockInitialValues({});
      await open(t, const VendorDashboardScreen(clock: clock));
      expect(_nav.last, '/business/approved');
      await closeOrderSocket(t);
    });

    testWidgets('a failed shop load offers Try again', (t) async {
      var fail = true;
      _override = (o) async => (fail && o.path == AppEndpoints.myBusinesses)
          ? const FakeResponse(500, {'message': 'down'})
          : null;
      await open(t, const VendorDashboardScreen(clock: clock));
      // The provider quietly retries once (1.5 s) before giving up.
      await t.pump(const Duration(seconds: 2));
      await t.pump();
      expect(find.text("We couldn't load your shop"), findsOneWidget);
      fail = false;
      await tapIt(t, find.text('Try again'));
      expect(find.text('BRIOCHE ARTISAN BAKERY'), findsOneWidget);
      await closeOrderSocket(t);
    });
  });

  // ───────────────────────── Listings ─────────────────────────
  group('Listings', () {
    setUp(() {
      _listings = [
        vListing('l1', 'Artisanal Sourdough Loaf'),
        vListing('l2', 'Butter Croissant Box',
            qty: 2, unit: 'boxes', price: 2200, original: 5000),
        vListing('l3', 'Baguette Tradition',
            status: 'sold_out', qty: 0, price: 1200, original: 2500),
        vListing('l4', 'Old Brioche', ends: const Duration(hours: -2)),
        vListing('l5', 'Mango Juice',
            status: 'inactive', category: 'beverages'),
        vListing('l6', 'Draft Cake', status: 'draft'),
        vListing('l7', 'Deleted thing', status: 'deleted'),
      ];
    });

    testWidgets('chips carry counts and a deleted listing is not counted',
        (t) async {
      await open(t, const VendorListingsScreen(clock: clock));
      expect(find.text('All 6'), findsOneWidget);
      expect(find.text('Draft 1'), findsOneWidget);
      expect(find.text('Active 2'), findsOneWidget);
      expect(find.text('Sold out 1'), findsOneWidget);
      expect(find.text('Expired 1'), findsOneWidget);
      expect(find.text('Paused 1'), findsOneWidget);
      expect(find.text('Deleted thing'), findsNothing);
      await closeOrderSocket(t);
    });

    testWidgets('a card says price, discount, stock and when it closes',
        (t) async {
      await open(t, const VendorListingsScreen(clock: clock));
      expect(find.text('RWF 1,800'), findsWidgets);
      expect(find.text('4,500'), findsWidgets);
      expect(find.text('4 loaves left'), findsWidgets);
      expect(find.text('2 boxes left'), findsOneWidget);
      expect(find.textContaining('Closes in 2h 15m'), findsWidgets);
      expect(find.text('Sold out today'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('a chip filters the list', (t) async {
      await open(t, const VendorListingsScreen(clock: clock));
      await tapIt(t, find.text('Sold out 1'));
      expect(find.text('Baguette Tradition'), findsOneWidget);
      expect(find.text('Artisanal Sourdough Loaf'), findsNothing);
      await tapIt(t, find.text('Draft 1'));
      expect(find.text('Draft Cake'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets(
        'search narrows by name and category, and says when nothing matches',
        (t) async {
      await open(t, const VendorListingsScreen(clock: clock));
      await t.enterText(find.byType(TextField), 'croissant');
      await settle(t);
      expect(find.text('Butter Croissant Box'), findsOneWidget);
      expect(find.text('Artisanal Sourdough Loaf'), findsNothing);
      await t.enterText(find.byType(TextField), 'drinks');
      await settle(t);
      expect(find.text('Mango Juice'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'zzzz');
      await settle(t);
      expect(find.text('No listings match your search'), findsOneWidget);
      await tapIt(t, find.text('Show all listings'));
      expect(find.text('Artisanal Sourdough Loaf'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('the sort sheet reorders the list', (t) async {
      await open(t, const VendorListingsScreen(clock: clock));
      await tapIt(t, find.bySemanticsLabel('Sort listings'));
      expect(find.text('Closing soonest'), findsOneWidget);
      await tapIt(t, find.text('Lowest stock'));
      final first = t.getTopLeft(find.text('Baguette Tradition')).dy;
      final later = t.getTopLeft(find.text('Artisanal Sourdough Loaf')).dy;
      expect(first, lessThan(later));
      await closeOrderSocket(t);
    });

    testWidgets('tapping a card opens its edit screen', (t) async {
      await open(t, const VendorListingsScreen(clock: clock));
      await tapIt(t, find.text('Artisanal Sourdough Loaf'));
      expect(_nav.last, '/business/listings/l1/edit');
      await closeOrderSocket(t);
    });

    testWidgets('Relist opens the listing in relist mode', (t) async {
      await open(t, const VendorListingsScreen(clock: clock));
      await tapIt(t, find.text('Relist').at(2));
      expect(_nav.last, '/business/listings/l3/edit');
      await closeOrderSocket(t);
    });

    testWidgets('the New listing button starts the flow', (t) async {
      await open(t, const VendorListingsScreen(clock: clock));
      await tapIt(t, find.text('New listing'));
      expect(_nav.last, '/business/listings/new');
      await closeOrderSocket(t);
    });

    testWidgets('no listings: the empty state with tips and a way to start',
        (t) async {
      _listings = [];
      await open(t, const VendorListingsScreen(clock: clock));
      expect(find.text('NO LISTINGS YET'), findsOneWidget);
      expect(
          find.text('Keep descriptions clear and accurate.'), findsOneWidget);
      await tapIt(t, find.text('Create your first listing'));
      expect(_nav.last, '/business/listings/new');
      await closeOrderSocket(t);
    });

    testWidgets('a failed load offers Try again', (t) async {
      var fail = true;
      _override = (o) async =>
          (fail && o.path == AppEndpoints.listingsByBusiness('b1'))
              ? const FakeResponse(500, {'message': 'down'})
              : null;
      await open(t, const VendorListingsScreen(clock: clock));
      expect(find.text("We couldn't load your listings"), findsOneWidget);
      fail = false;
      await tapIt(t, find.text('Try again'));
      expect(find.text('Artisanal Sourdough Loaf'), findsOneWidget);
      await closeOrderSocket(t);
    });
  });

  // ───────────────────────── New listing ─────────────────────────
  group('New listing, step 1', () {
    testWidgets('an empty form names every missing piece and goes nowhere',
        (t) async {
      await open(t, const NewListingStep1Screen());
      await tapIt(t, find.text('Continue to Step 2'));
      expect(find.text('Take a photo of your food'), findsOneWidget);
      expect(find.text('Enter a product name'), findsOneWidget);
      expect(find.text('Choose a category'), findsOneWidget);
      expect(find.text('Describe your product'), findsOneWidget);
      expect(find.text('Enter the normal price'), findsOneWidget);
      expect(find.text('Enter your offer price'), findsOneWidget);
      expect(_nav.visited, isEmpty);
      await closeOrderSocket(t);
    });

    testWidgets(
        'the camera is the only way to add a photo, and it can be replaced or deleted',
        (t) async {
      _nextPhoto = const TakenPhoto(
          path: '/tmp/none.jpg',
          name: 'sourdough_batch_04.jpg',
          bytes: 1887436);
      await open(t, const NewListingStep1Screen());
      await tapIt(t, find.text('Take product photo'));
      expect(find.text('Replace photo'), findsOneWidget);
      expect(find.text('Delete photo'), findsOneWidget);
      await tapIt(t, find.bySemanticsLabel('Delete photo'));
      expect(find.text('Take product photo'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('a camera that will not open is explained', (t) async {
      await open(t, const NewListingStep1Screen());
      // The taker returns null (cancelled): nothing changes and nothing breaks.
      await tapIt(t, find.text('Take product photo'));
      expect(find.text('Take product photo'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('the discount and the saving per unit are worked out live',
        (t) async {
      await open(t, const NewListingStep1Screen());
      final fields = find.byType(TextField);
      // name, description, original, offer, (unit/quantity are not text fields)
      await t.enterText(fields.at(2), '4500');
      await t.enterText(fields.at(3), '1800');
      await settle(t);
      expect(find.text('-60% OFF'), findsOneWidget);
      expect(
          find.text('You save customers 2,700 RWF per item'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('an offer that is not lower than the normal price is refused',
        (t) async {
      _nextPhoto =
          const TakenPhoto(path: '/tmp/none.jpg', name: 'a.jpg', bytes: 1000);
      await open(t, const NewListingStep1Screen());
      await tapIt(t, find.text('Take product photo'));
      final fields = find.byType(TextField);
      await t.enterText(fields.at(0), 'Sourdough Loaf');
      await t.enterText(fields.at(1), 'Fresh baked this morning');
      await t.enterText(fields.at(2), '1000');
      await t.enterText(fields.at(3), '1000');
      await tapIt(t, find.text('Select a category'));
      await tapIt(t, find.text('Bakery & Breads'));
      await tapIt(t, find.text('Continue to Step 2'));
      expect(find.text('Must be lower than the normal price'), findsOneWidget);
      expect(_nav.visited, isEmpty);
      await closeOrderSocket(t);
    });

    testWidgets('the quantity stepper counts, and never goes below 0',
        (t) async {
      await open(t, const NewListingStep1Screen());
      expect(find.text('10'), findsOneWidget);
      await tapIt(t, find.bySemanticsLabel('Increase quantity'));
      expect(find.text('11'), findsOneWidget);
      for (var i = 0; i < 15; i++) {
        await t.tap(find.bySemanticsLabel('Decrease quantity'));
        await t.pump();
      }
      expect(find.text('0'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('a complete form goes on to step 2 and keeps what was typed',
        (t) async {
      _nextPhoto =
          const TakenPhoto(path: '/tmp/none.jpg', name: 'a.jpg', bytes: 1000);
      final c = await open(t, const NewListingStep1Screen());
      await tapIt(t, find.text('Take product photo'));
      final fields = find.byType(TextField);
      await t.enterText(fields.at(0), 'Sourdough Loaf');
      await t.enterText(fields.at(1), 'Fresh baked this morning');
      await t.enterText(fields.at(2), '4500');
      await t.enterText(fields.at(3), '1800');
      await tapIt(t, find.text('Select a category'));
      await tapIt(t, find.text('Bakery & Breads'));
      await tapIt(t, find.text('Continue to Step 2'));
      expect(_nav.last, '/business/listings/new/details');
      final d = c.read(listingDraftProvider);
      expect(d.name, 'Sourdough Loaf');
      expect(d.category, 'baked-goods');
      expect(d.offerNum, 1800);
      expect(d.stockNum, 10);
      await closeOrderSocket(t);
    });
  });

  group('New listing, step 2', () {
    ListingDraft ready() => const ListingDraft(
          photo: TakenPhoto(path: '/tmp/none.jpg', name: 'a.jpg', bytes: 1000),
          name: 'Sourdough Loaf',
          category: 'baked-goods',
          description: 'Fresh baked this morning',
          original: '4500',
          offer: '1800',
          stock: '10',
          unit: 'loaves',
        );

    Future<ProviderContainer> start(WidgetTester t) async {
      final c = await open(t, const NewListingStep2Screen(clock: clock));
      c
          .read(listingDraftProvider.notifier)
          .update((d) => ready().copyWith(day: d.day, from: d.from, to: d.to));
      await settle(t);
      return c;
    }

    void serverAcceptsListing() {
      _override = (o) async {
        if (o.method == 'POST' && o.path == AppEndpoints.listings) {
          return FakeResponse(201, {
            ...vListing('new1', 'Sourdough Loaf',
                status: 'draft', qty: 10, unit: 'loaves')
          });
        }
        if (o.method == 'PUT' && o.path == AppEndpoints.listingById('new1')) {
          return FakeResponse(
              200, vListing('new1', 'Sourdough Loaf', qty: 10, unit: 'loaves'));
        }
        if (o.method == 'GET' && o.path == AppEndpoints.listingById('new1')) {
          return FakeResponse(
              200,
              vListing('new1', 'Sourdough Loaf',
                  status: 'draft', qty: 10, unit: 'loaves'));
        }
        return null;
      };
    }

    testWidgets('opens with a sensible pickup window and a live preview',
        (t) async {
      await start(t);
      expect(find.text('STEP 2 OF 2'), findsOneWidget);
      expect(find.text('5:00 PM'), findsWidgets);
      expect(find.text('7:00 PM'), findsWidgets);
      expect(find.textContaining('2-hour window'), findsOneWidget);
      expect(find.text('Goes live'), findsOneWidget);
      expect(find.text('Ends'), findsOneWidget);
      expect(find.text('Sourdough Loaf'), findsOneWidget);
      expect(find.text('-60%'), findsOneWidget);
      expect(find.text('BAKERY & BREADS · KG 9 AVE'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets(
        'allergens can be added by hand or one tap, once each, and removed',
        (t) async {
      final c = await start(t);
      await tapIt(t, find.text('Dairy'));
      expect(c.read(listingDraftProvider).allergens, ['Dairy']);
      await tapIt(t, find.text('+ Custom'));
      await t.enterText(find.byType(TextField), 'sesame');
      await tapIt(t, find.bySemanticsLabel('Add custom allergen'));
      expect(c.read(listingDraftProvider).allergens, ['Dairy', 'sesame']);
      await t.enterText(find.byType(TextField), 'SESAME');
      await tapIt(t, find.bySemanticsLabel('Add custom allergen'));
      expect(c.read(listingDraftProvider).allergens.length, 2);
      await tapIt(t, find.text('Dairy'));
      expect(c.read(listingDraftProvider).allergens, ['sesame']);
      await tapIt(t, find.text('sesame'));
      expect(c.read(listingDraftProvider).allergens, isEmpty);
      await closeOrderSocket(t);
    });

    testWidgets('dietary tags toggle', (t) async {
      final c = await start(t);
      await tapIt(t, find.text('Vegetarian'));
      await tapIt(t, find.text('Halal'));
      expect(c.read(listingDraftProvider).dietary, ['vegetarian', 'halal']);
      await tapIt(t, find.text('Vegetarian'));
      expect(c.read(listingDraftProvider).dietary, ['halal']);
      await closeOrderSocket(t);
    });

    testWidgets('a start date and a later end date are saved as one window',
        (t) async {
      serverAcceptsListing();
      final c = await start(t);
      // Goes live on the 28th at 5 PM, ends on the 30th at 10 PM (Kigali).
      c.read(listingDraftProvider.notifier).update((d) => d.copyWith(
            day: DateTime.utc(2026, 11, 28, 10),
            endDay: DateTime.utc(2026, 11, 30, 10),
            from: const TimeOfDayLite(17, 0),
            to: const TimeOfDayLite(22, 0),
          ));
      await settle(t);
      expect(find.textContaining('Live for 2 days'), findsOneWidget);
      await tapIt(t, find.text('Dairy'));
      await tapIt(t, find.text('Publish listing'));
      final post = _sent('POST', AppEndpoints.listings).single.data as Map;
      final w = post['timeWindow'] as Map;
      expect(w['availableFrom'], '2026-11-28T15:00:00.000Z',
          reason: 'goes live on the START date, not the end date');
      expect(w['availableUntil'], '2026-11-30T20:00:00.000Z');
      await closeOrderSocket(t);
    });

    testWidgets('delivery switch is off by default and is sent when turned on',
        (t) async {
      serverAcceptsListing();
      final c = await start(t);
      expect(c.read(listingDraftProvider).delivery, isFalse);
      await tapIt(t, find.text('Dairy'));
      await tapIt(t, find.byType(Switch));
      expect(c.read(listingDraftProvider).delivery, isTrue);
      await tapIt(t, find.text('Publish listing'));
      final post = _sent('POST', AppEndpoints.listings).single.data as Map;
      expect(post['fulfillment'], 'delivery');
      await closeOrderSocket(t);
    });

    testWidgets('Publish makes the listing, uploads the photo, then goes live',
        (t) async {
      serverAcceptsListing();
      final c = await start(t);
      await tapIt(t, find.text('Dairy'));
      await tapIt(t, find.text('Vegetarian'));
      await tapIt(t, find.text('Publish listing'));

      final post = _sent('POST', AppEndpoints.listings).single.data as Map;
      expect(post['status'], 'draft',
          reason:
              'made as a draft first so a half-finished save is never live');
      expect(post['business'], 'b1');
      expect(post['title'], 'Sourdough Loaf');
      expect(post['category'], 'baked-goods');
      expect(post['pricing'],
          {'price': 1800, 'originalPrice': 4500, 'currency': 'RWF'});
      expect(post['inventory'], {'quantity': 10, 'unit': 'loaves'});
      expect((post['nutritionalInfo'] as Map)['allergens'], ['Dairy']);
      expect(post['dietary'], ['vegetarian']);
      final w = post['timeWindow'] as Map;
      expect(
          DateTime.parse(w['availableUntil'])
              .isAfter(DateTime.parse(w['availableFrom'])),
          isTrue);

      expect(_uploads, ['new1|/tmp/none.jpg']);
      final live =
          _sent('PUT', AppEndpoints.listingById('new1')).single.data as Map;
      expect(live['status'], 'active');
      expect(_nav.last, '/business/listings/published');
      expect(c.read(listingDraftProvider).createdId, 'new1');
      await closeOrderSocket(t);
    });

    testWidgets('Save as draft makes a draft and does not publish', (t) async {
      serverAcceptsListing();
      await start(t);
      await tapIt(t, find.text('Save as draft'));
      expect(_sent('POST', AppEndpoints.listings), hasLength(1));
      expect(_sent('PUT', AppEndpoints.listingById('new1')), isEmpty);
      expect(_nav.last, '/business/listings');
      await closeOrderSocket(t);
    });

    testWidgets(
        'a photo that will not upload leaves a draft, says so, and a retry makes no second listing',
        (t) async {
      serverAcceptsListing();
      _uploadError = DioException(
        requestOptions: RequestOptions(path: '/x'),
        response: Response(
            requestOptions: RequestOptions(path: '/x'),
            statusCode: 413,
            data: {'message': 'Photo is too large'}),
        type: DioExceptionType.badResponse,
      );
      await start(t);
      await tapIt(t, find.text('Publish listing'));
      expect(
          find.textContaining("saved as a draft, but the photo didn't upload"),
          findsOneWidget);
      expect(_nav.visited, isEmpty);
      expect(_sent('POST', AppEndpoints.listings), hasLength(1));

      _uploadError = null;
      await tapIt(t, find.text('Publish listing'));
      expect(_sent('POST', AppEndpoints.listings), hasLength(1),
          reason: 'the retry updates the draft, it does not add another');
      expect(_uploads, ['new1|/tmp/none.jpg']);
      expect(_nav.last, '/business/listings/published');
      await closeOrderSocket(t);
    });

    testWidgets('the server\'s own refusal is shown', (t) async {
      _override = (o) async => o.method == 'POST' &&
              o.path == AppEndpoints.listings
          ? const FakeResponse(
              403, {'message': 'This business is not yet approved to sell.'})
          : null;
      await start(t);
      await tapIt(t, find.text('Publish listing'));
      expect(find.text('This business is not yet approved to sell.'),
          findsOneWidget);
      expect(_nav.visited, isEmpty);
      await closeOrderSocket(t);
    });

    testWidgets(
        'a pickup window that has already ended is refused before sending',
        (t) async {
      final c = await start(t);
      c.read(listingDraftProvider.notifier).update((d) => d.copyWith(
            from: const TimeOfDayLite(1, 0),
            to: const TimeOfDayLite(2, 0),
            day: kNow,
          ));
      await settle(t);
      await tapIt(t, find.text('Publish listing'));
      expect(find.textContaining('already ended'), findsOneWidget);
      expect(_sent('POST', AppEndpoints.listings), isEmpty);
      await closeOrderSocket(t);
    });
  });

  group('Listing published', () {
    testWidgets('shows the listing and the next steps', (t) async {
      await open(
          t,
          ListingPublishedScreen(
              listing: vListing('abc123', 'Sourdough Loaf', qty: 10),
              clock: clock));
      expect(find.text('YOUR LISTING\nIS LIVE!'), findsOneWidget);
      expect(find.text('LISTING IS LIVE'), findsOneWidget);
      expect(find.text('Sourdough Loaf'), findsOneWidget);
      expect(find.textContaining('Pickup '), findsOneWidget);
      await closeOrderSocket(t);
    });

    Future<void> openPublished(WidgetTester t) => open(
        t,
        ListingPublishedScreen(
            listing: vListing('abc123', 'Sourdough Loaf', qty: 10),
            clock: clock));

    testWidgets('View listing opens the customer page', (t) async {
      await openPublished(t);
      await tapIt(t, find.text('View listing'));
      expect(_nav.last, '/listings/abc123');
      await closeOrderSocket(t);
    });

    testWidgets('Add another starts a fresh form', (t) async {
      await openPublished(t);
      await tapIt(t, find.text('Add another surplus listing'));
      expect(_nav.last, '/business/listings/new');
      await closeOrderSocket(t);
    });

    testWidgets('Back to dashboard goes home', (t) async {
      await openPublished(t);
      await tapIt(t, find.text('Back to dashboard'));
      expect(_nav.last, '/business/dashboard');
      await closeOrderSocket(t);
    });

    testWidgets('opened without a listing it goes back to the list', (t) async {
      await open(t, const ListingPublishedScreen(listing: null));
      expect(_nav.last, '/business/listings');
      await closeOrderSocket(t);
    });
  });

  // ───────────────────────── Edit ─────────────────────────
  group('Edit listing', () {
    setUp(() {
      _listings = [
        vListing('l1', 'Artisanal Sourdough Loaf', qty: 4),
        vListing('l3', 'Baguette', status: 'sold_out', qty: 0)
      ];
      _override = (o) async {
        if (o.method == 'PUT' && o.path.startsWith('/listings/')) {
          return const FakeResponse(200, {'ok': true});
        }
        if (o.method == 'DELETE' && o.path.startsWith('/listings/')) {
          return const FakeResponse(
              200, {'message': 'Listing deleted successfully'});
        }
        return null;
      };
    });

    testWidgets('loads the listing with its status, stock and window',
        (t) async {
      await open(t, const EditListingScreen(listingId: 'l1', clock: clock));
      expect(find.text('EDIT LISTING'), findsOneWidget);
      expect(find.text('LISTING STATUS'), findsOneWidget);
      expect(find.text('4'), findsOneWidget);
      expect(find.text('loaves remaining'), findsOneWidget);
      expect(find.textContaining('Closes in 2h 15m'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('stock changes are saved without touching the window',
        (t) async {
      await open(t, const EditListingScreen(listingId: 'l1', clock: clock));
      await tapIt(t, find.bySemanticsLabel('Increase stock'));
      await tapIt(t, find.text('Save changes'));
      final body =
          _sent('PUT', AppEndpoints.listingById('l1')).single.data as Map;
      expect(body['inventory'], {'quantity': 5});
      expect(body['status'], 'active');
      expect(body.containsKey('timeWindow'), isFalse);
      expect(_nav.last, '/business/listings');
      await closeOrderSocket(t);
    });

    testWidgets(
        'a background refresh of the shop listings keeps what was typed',
        (t) async {
      // The vendor order feed re-reads the listings on every new order and
      // every 45 s. That must not rebuild the form and drop unsaved edits.
      final container =
          await open(t, const EditListingScreen(listingId: 'l1', clock: clock));
      await tapIt(t, find.bySemanticsLabel('Increase stock'));
      await t.enterText(find.byType(TextField).at(0), 'Sourdough XL');
      container.invalidate(vendorListingsProvider);
      await t.pump();
      await t.pump(const Duration(milliseconds: 50));
      await t.pump(const Duration(milliseconds: 50));
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('5'), findsOneWidget);
      expect(find.text('Sourdough XL'), findsWidgets);
      await tapIt(t, find.text('Save changes'));
      final body =
          _sent('PUT', AppEndpoints.listingById('l1')).single.data as Map;
      expect(body['title'], 'Sourdough XL');
      expect(body['inventory'], {'quantity': 5});
      await closeOrderSocket(t);
    });

    testWidgets('Mark as Sold out sets that status', (t) async {
      await open(t, const EditListingScreen(listingId: 'l1', clock: clock));
      await tapIt(t, find.bySemanticsLabel('Mark as Sold out'));
      await tapIt(t, find.text('Save changes'));
      expect(
          (_sent('PUT', AppEndpoints.listingById('l1')).single.data
              as Map)['status'],
          'sold_out');
      await closeOrderSocket(t);
    });

    testWidgets('Pause hides it, and pausing and sold out are exclusive',
        (t) async {
      await open(t, const EditListingScreen(listingId: 'l1', clock: clock));
      await tapIt(t, find.bySemanticsLabel('Mark as Sold out'));
      await tapIt(t, find.bySemanticsLabel('Pause listing'));
      await tapIt(t, find.text('Save changes'));
      expect(
          (_sent('PUT', AppEndpoints.listingById('l1')).single.data
              as Map)['status'],
          'inactive');
      await closeOrderSocket(t);
    });

    testWidgets('price and name edits are validated and saved', (t) async {
      await open(t, const EditListingScreen(listingId: 'l1', clock: clock));
      final fields = find.byType(TextField);
      await t.enterText(fields.at(0), 'Sourdough XL');
      await t.enterText(fields.at(2), '1500');
      await tapIt(t, find.text('Save changes'));
      final body =
          _sent('PUT', AppEndpoints.listingById('l1')).single.data as Map;
      expect(body['title'], 'Sourdough XL');
      expect((body['pricing'] as Map)['price'], 1500);
      await closeOrderSocket(t);
    });

    testWidgets('an offer above the normal price is refused', (t) async {
      await open(t, const EditListingScreen(listingId: 'l1', clock: clock));
      await t.enterText(find.byType(TextField).at(2), '9000');
      await tapIt(t, find.text('Save changes'));
      expect(find.text('Must be lower than the normal price'), findsOneWidget);
      expect(_sent('PUT', AppEndpoints.listingById('l1')), isEmpty);
      await closeOrderSocket(t);
    });

    testWidgets('a server refusal on save is shown', (t) async {
      _override = (o) async =>
          o.method == 'PUT' && o.path == AppEndpoints.listingById('l1')
              ? const FakeResponse(
                  403, {'message': 'Not authorized to update this listing'})
              : null;
      await open(t, const EditListingScreen(listingId: 'l1', clock: clock));
      await tapIt(t, find.text('Save changes'));
      expect(
          find.text('Not authorized to update this listing'), findsOneWidget);
      expect(_nav.visited, isEmpty);
      await closeOrderSocket(t);
    });

    testWidgets('delete asks first, and only a yes deletes', (t) async {
      await open(t, const EditListingScreen(listingId: 'l1', clock: clock));
      await tapIt(t, find.text('Delete listing'));
      expect(find.text('DELETE THIS LISTING?'), findsOneWidget);
      await tapIt(t, find.text('Keep listing'));
      expect(_sent('DELETE', AppEndpoints.listingById('l1')), isEmpty);
      await tapIt(t, find.text('Delete listing'));
      await tapIt(t, find.text('Delete'));
      expect(_sent('DELETE', AppEndpoints.listingById('l1')), hasLength(1));
      expect(_nav.last, '/business/listings');
      await closeOrderSocket(t);
    });

    testWidgets(
        'Relist needs a stock, then puts it back on sale with a new window',
        (t) async {
      await open(t,
          const EditListingScreen(listingId: 'l3', relist: true, clock: clock));
      expect(find.text('RELIST LISTING'), findsOneWidget);
      await tapIt(t, find.text('Relist now'));
      expect(find.text('Set how many you have left (at least 1).'),
          findsOneWidget);
      expect(_sent('PUT', AppEndpoints.listingById('l3')), isEmpty);
      for (var i = 0; i < 6; i++) {
        await t.tap(find.bySemanticsLabel('Increase stock'));
        await t.pump();
      }
      await tapIt(t, find.text('Relist now'));
      final body =
          _sent('PUT', AppEndpoints.listingById('l3')).single.data as Map;
      expect(body['status'], 'active');
      expect((body['inventory'] as Map)['quantity'], 6);
      expect(body['timeWindow'], isA<Map>());
      await closeOrderSocket(t);
    });

    testWidgets('a draft can be published from its edit screen', (t) async {
      _listings = [vListing('d1', 'Draft Cake', status: 'draft', qty: 3)];
      await open(t, const EditListingScreen(listingId: 'd1', clock: clock));
      expect(find.text('Draft'), findsOneWidget);
      await tapIt(t, find.text('Publish listing'));
      final body =
          _sent('PUT', AppEndpoints.listingById('d1')).single.data as Map;
      expect(body['status'], 'active');
      await closeOrderSocket(t);
    });

    testWidgets('a listing that cannot be found says so', (t) async {
      _override = (o) async => o.path == AppEndpoints.listingById('nope')
          ? const FakeResponse(404, {'message': 'x'})
          : null;
      await open(t, const EditListingScreen(listingId: 'nope', clock: clock));
      expect(find.text("We couldn't find this listing"), findsOneWidget);
      await closeOrderSocket(t);
    });
  });
}
