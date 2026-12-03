@Tags(['golden'])
library;

import 'package:chopnow/core/api/api_endpoints.dart';
import 'package:chopnow/features/orders/dispute_screen.dart';
import 'package:chopnow/features/orders/dispute_submitted_screen.dart';
import 'package:chopnow/features/orders/order_detail_screen.dart';
import 'package:chopnow/features/orders/order_history_screen.dart';
import 'package:chopnow/features/orders/order_tracking_screen.dart';
import 'package:chopnow/features/orders/review_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/discovery_kit.dart';
import '../helpers/fake_dio_adapter.dart';
import '../helpers/fake_secure_storage.dart';
import '../helpers/load_fonts.dart';
import '../helpers/orders_host.dart';
import '../helpers/orders_kit.dart';

/// Pictures of the order screens, to put next to the Stitch designs.
///
///   flutter test --run-skipped --tags golden --update-goldens test/ui/flow6_visual_test.dart
///
/// They are skipped in normal runs: font rendering differs by operating system.

late List<Map<String, dynamic>> _orders;
late Map<String, Map<String, dynamic>> _byId;
late List<Map<String, dynamic>> _myReviews;

void _serve(Map<String, dynamic> json) {
  _byId[json['_id'] as String] = json;
  _orders.add(json);
}

String _iso(DateTime d) => d.toUtc().toIso8601String();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBrandFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    _orders = [];
    _byId = {};
    _myReviews = [];
    installFakeApi(extra: (o) {
      if (o.method == 'GET' && o.path == AppEndpoints.orders) {
        return FakeResponse(200, {'orders': _orders});
      }
      if (o.method == 'GET' && o.path == AppEndpoints.myReviews) {
        return FakeResponse(200, _myReviews);
      }
      if (o.method == 'GET' && o.path == '${AppEndpoints.settings}/public') {
        return const FakeResponse(200, {
          'courierHelpPhone': '+250 781 727 394',
          'supportEmail': 'support@chopnow.app',
          'supportPhone': '+250 781 727 394',
        });
      }
      if (o.method == 'GET' && o.path.startsWith('/orders/')) {
        final json = _byId[o.path.substring('/orders/'.length)];
        return json == null
            ? const FakeResponse(404, {'message': 'Order not found'})
            : FakeResponse(200, json);
      }
      if (o.method == 'GET' && o.path.startsWith('/listings/')) {
        return FakeResponse(
            200,
            listingJson(o.path.substring('/listings/'.length), 'Item',
                endsIn: const Duration(hours: 1, minutes: 25)));
      }
      return null;
    });
  });
  tearDown(FakeSecureStorage.uninstall);

  void snap(String name, Size size, Future<void> Function(WidgetTester t, Size size) build) {
    testWidgets(name, (tester) async {
      await build(tester, size);
      await settle(tester);
      await expectLater(
          find.byType(MaterialApp), matchesGoldenFile('goldens/flow6_$name.png'));
      await closeOrderSocket(tester);
    });
  }

  Map<String, dynamic> pickupReady() => orderJson(
        id: 'o1',
        number: 'CN-8492',
        status: 'ready_for_pickup',
        createdAt: DateTime(2026, 11, 22, 13, 35),
        shopPoint: [30.0900, -1.9500],
        items: [
          orderItem('l1', 'Artisanal Sourdough Loaf', 1800, 1, original: 4500),
          orderItem('l2', 'Butter Croissants Box (4 pcs)', 2200, 1, original: 5000),
        ],
        street: 'KG 9 Ave, Nyarutarama (Near MTN Center)',
        impact: {'kg': 1.8, 'co2e': 1.8, 'meals': 2},
      );

  Map<String, dynamic> delivery() => deliveryOrderJson(
        id: 'o2',
        number: 'CN-8493',
        eta: DateTime(2026, 11, 22, 14, 15),
        courier: {'bookingReference': 'MM-5521', 'estMinutes': 18},
        delivery: {
          'riderName': 'Emmanuel Kayitare',
          'riderPhone': '+250788111222',
          'pickupLocation': {
            'location': {'type': 'Point', 'coordinates': [30.0900, -1.9500]},
          },
          'dropoffLocation': {
            'location': {'type': 'Point', 'coordinates': [30.1100, -1.9400]},
          },
        },
      );

  snap('01_history_active', const Size(390, 1700), (t, size) async {
    _serve(pickupReady());
    _serve(delivery());
    _serve(orderJson(
        id: 'o3',
        number: 'CN-8490',
        status: 'preparing',
        shop: 'Baso Pâtissier',
        shopType: 'patisserie',
        street: 'Kiyovu',
        paymentStatus: 'pending',
        method: 'cash',
        items: [orderItem('l5', 'Chocolate Éclair Box', 1500, 2)],
        subtotal: 3000));
    await pumpOrderScreen(t, OrderHistoryScreen(clock: () => kNow), Nav(), size: size);
  });

  snap('02_history_past', const Size(390, 2100), (t, size) async {
    _serve(orderJson(
        id: 'a',
        number: 'CN-8310',
        status: 'completed',
        shop: 'Inzora Rooftop Cafe',
        shopType: 'cafe',
        street: 'Kacyiru',
        createdAt: kNow.subtract(const Duration(days: 1)),
        items: [
          orderItem('l1', 'Garlic & Rosemary Focaccia', 1500, 1),
          orderItem('l2', 'Cold Brew Coffee', 1300, 1),
        ],
        subtotal: 2800));
    _serve(orderJson(
        id: 'b',
        number: 'CN-8104',
        status: 'completed',
        createdAt: DateTime(2026, 10, 12, 17, 15),
        method: 'cash',
        items: [orderItem('l1', 'Artisanal Sourdough Loaf', 1800, 2)],
        subtotal: 3600,
        impact: {'kg': 1, 'co2e': 1.2, 'meals': 14}));
    _serve(orderJson(
        id: 'c',
        number: 'CN-7952',
        status: 'cancelled',
        paymentStatus: 'refunded',
        shop: 'Simba Supermarket',
        shopType: 'supermarket',
        street: 'Kimironko',
        createdAt: DateTime(2026, 10, 8, 16, 20),
        items: [orderItem('l1', 'Fresh Organic Apples Bag (6 pcs)', 2400, 1)],
        subtotal: 2400));
    _myReviews = [
      {'rating': 5, 'order': 'b'},
    ];
    await pumpOrderScreen(t, OrderHistoryScreen(clock: () => kNow), Nav(), size: size);
    await settle(t);
    await t.tap(find.byWidgetPredicate((w) => w is Text && (w.data ?? '').startsWith('Past')));
  });

  snap('03_detail_pickup', const Size(390, 2300), (t, size) async {
    _serve(pickupReady());
    await pumpOrderScreen(
        t, OrderDetailScreen(orderId: 'o1', clock: () => kNow), Nav(), size: size);
  });

  snap('04_detail_delivery', const Size(390, 2000), (t, size) async {
    _serve(delivery());
    await pumpOrderScreen(
        t, OrderDetailScreen(orderId: 'o2', clock: () => kNow), Nav(), size: size);
  });

  snap('05_tracking', const Size(390, 1400), (t, size) async {
    _serve(delivery());
    await pumpOrderScreen(
      t,
      OrderTrackingScreen(
        orderId: 'o2',
        clock: () => kNow,
        pollEvery: null,
        showTiles: false,
        trackLive: false,
      ),
      Nav(),
      size: size,
    );
  });

  snap('06_review', const Size(390, 1300), (t, size) async {
    final json = deliveryOrderJson(id: 'o2', status: 'completed');
    json['impact'] = {'kg': 1.8, 'co2e': 1.8, 'meals': 2};
    json['deliveryDetails'] = {'deliveredAt': _iso(DateTime(2026, 11, 22, 18, 38))};
    _serve(json);
    await pumpOrderScreen(
        t, ReviewScreen(orderId: 'o2', initialRating: 4, clock: () => kNow), Nav(),
        size: size);
  });

  snap('07_cancel_sheet', const Size(390, 900), (t, size) async {
    _serve(pickupReady()..['status'] = 'confirmed');
    // Open it on a tall screen (the button is far down), then show it as a
    // phone screen.
    await pumpOrderScreen(
        t, OrderDetailScreen(orderId: 'o1', clock: () => kNow), Nav(),
        size: const Size(390, 2600));
    await settle(t);
    await t.tap(find.text('Cancel order'));
    await settle(t);
    t.view.physicalSize = size * 2;
  });

  snap('08_report', const Size(390, 1600), (t, size) async {
    _serve(pickupReady()..['status'] = 'completed');
    await pumpOrderScreen(
        t, DisputeScreen(orderId: 'o1', clock: () => kNow), Nav(), size: size);
    await settle(t);
    await t.tap(find.text('Food was not as described'));
    await t.enterText(find.byType(TextField),
        'The croissants were stale and the sourdough was not what the listing showed.');
  });

  snap('09_report_received', const Size(390, 1100), (t, size) async {
    await pumpOrderScreen(
      t,
      DisputeSubmittedScreen(
        receipt: DisputeReceipt(
          reference: '#9204AB',
          orderRef: '#CN-8492',
          shopName: 'Brioche Bakery Kigali',
          issue: 'Food was not as described',
          submittedAt: kNow,
        ),
        clock: () => kNow,
      ),
      Nav(),
      size: size,
    );
  });

  snap('10_help_sheet', const Size(390, 844), (t, size) async {
    _serve(pickupReady());
    await pumpOrderScreen(
        t, OrderDetailScreen(orderId: 'o1', clock: () => kNow), Nav(), size: size);
    await settle(t);
    await t.tap(find.byIcon(Symbols.help).first);
    await settle(t);
  });
}
