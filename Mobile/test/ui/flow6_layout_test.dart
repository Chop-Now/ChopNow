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
import '../helpers/screen_harness.dart';

/// Every order screen, in the states most likely to overflow, at every
/// supported phone width and at 130% text. The surface is tall so a long list
/// is built whole; only the width changes what fits.

const _longShop = 'The Very Long Named Brioche Bakery & Patisserie Cafe Kigali Heights';
const _longItem = 'Artisanal Sourdough Loaf with Rosemary, Sea Salt and Olive Oil';
const _longStreet = 'KG 674 Street, House Number 24, Kimironko Sector, Gasabo District';
const _longNote = 'Ring the gate bell twice, then wait at the second compound on the left side';
const _longName = 'Emmanuel Nshimiyimana Kayitare';

late List<Map<String, dynamic>> _orders;
late Map<String, Map<String, dynamic>> _byId;
late List<Map<String, dynamic>> _myReviews;
String? _failOn;

void _serve(Map<String, dynamic> json) {
  _byId[json['_id'] as String] = json;
  _orders.add(json);
}

Map<String, dynamic> _long({
  String id = 'o1',
  String status = 'ready_for_pickup',
  String fulfillment = 'pickup',
  String method = 'mobile_money',
  String paymentStatus = 'completed',
  Map<String, dynamic>? impact,
  Map<String, dynamic>? courier,
  Map<String, dynamic>? delivery,
  DateTime? eta,
}) {
  final delivering = fulfillment == 'delivery';
  return orderJson(
    id: id,
    number: 'ORD-20261122-AB12CD34EF',
    status: status,
    fulfillment: fulfillment,
    method: method,
    paymentStatus: paymentStatus,
    shop: _longShop,
    street: _longStreet,
    code: delivering ? null : 'KGL482',
    subtotal: 123456,
    deliveryFee: delivering ? 1370 : 0,
    tax: 1500,
    impact: impact,
    courier: courier,
    delivery: delivery,
    items: [
      orderItem('l1', _longItem, 1800, 3, original: 4500),
      orderItem('l2', 'Butter Croissants Box (4 pcs) with Chocolate', 2200, 2, original: 5000),
    ],
    deliveryDetails: delivering
        ? {
            'address': {'street': _longStreet, 'city': 'Kigali City, Rwanda'},
            'recipientPhone': '+250788450120',
            'instructions': _longNote,
            if (eta != null) 'estimatedDeliveryTime': eta.toUtc().toIso8601String(),
          }
        : null,
  );
}

class _Case {
  const _Case(this.name, this.run);

  final String name;
  final Future<void> Function(WidgetTester t, double scale, Size size) run;
}

Future<void> _history(
  WidgetTester t,
  double scale,
  Size size, {
  bool past = false,
  bool signedIn = true,
  Future<void> Function()? act,
}) async {
  await pumpOrderScreen(
    t,
    OrderHistoryScreen(clock: () => kNow),
    Nav(),
    size: size,
    scale: scale,
    signedIn: signedIn,
  );
  await settle(t);
  if (past) {
    await t.tap(find.byWidgetPredicate((w) => w is Text && (w.data ?? '').startsWith('Past')));
    await settle(t);
  }
  await act?.call();
  await settle(t);
}

Future<void> _detail(
  WidgetTester t,
  double scale,
  Size size, {
  String id = 'o1',
  Future<void> Function()? act,
}) async {
  await pumpOrderScreen(
    t,
    OrderDetailScreen(orderId: id, clock: () => kNow),
    Nav(),
    size: size,
    scale: scale,
  );
  await settle(t);
  await act?.call();
  await settle(t);
}

Future<void> _tracking(WidgetTester t, double scale, Size size, {String id = 'o2'}) async {
  await pumpOrderScreen(
    t,
    OrderTrackingScreen(
      orderId: id,
      clock: () => kNow,
      pollEvery: null,
      showTiles: false,
      trackLive: false,
    ),
    Nav(),
    size: size,
    scale: scale,
  );
  await settle(t);
}

final _cases = <_Case>[
  // ── History ──
  _Case('history active mixed', (t, scale, size) async {
    _serve(_long());
    _serve(_long(
        id: 'o2',
        status: 'out_for_delivery',
        fulfillment: 'delivery',
        eta: kNow.add(const Duration(minutes: 15))));
    _serve(_long(id: 'o3', status: 'preparing'));
    _serve(_long(id: 'o4', status: 'pending_payment', paymentStatus: 'pending'));
    await _history(t, scale, size);
  }),
  _Case('history active short names', (t, scale, size) async {
    _serve(orderJson());
    await _history(t, scale, size);
  }),
  _Case('history past mixed', (t, scale, size) async {
    _serve(_long(id: 'a', status: 'completed'));
    _serve(_long(id: 'b', status: 'completed', impact: {'kg': 1, 'co2e': 1.2, 'meals': 4}));
    _serve(_long(id: 'c', status: 'cancelled', paymentStatus: 'refunded'));
    _myReviews = [
      {'rating': 5, 'order': 'b'},
    ];
    await _history(t, scale, size, past: true);
  }),
  _Case('history date range sheet', (t, scale, size) async {
    _serve(_long(id: 'a', status: 'completed'));
    await _history(t, scale, size, past: true, act: () async {
      await t.tap(find.text('Any time'));
    });
  }),
  _Case('history empty', (t, scale, size) => _history(t, scale, size)),
  _Case('history past empty', (t, scale, size) => _history(t, scale, size, past: true)),
  _Case('history no match', (t, scale, size) async {
    _serve(orderJson());
    await _history(t, scale, size, act: () async {
      await t.enterText(find.byType(TextField), 'zzz');
    });
  }),
  _Case('history error', (t, scale, size) async {
    _failOn = AppEndpoints.orders;
    await _history(t, scale, size);
  }),
  _Case('history signed out', (t, scale, size) => _history(t, scale, size, signedIn: false)),

  // ── Detail ──
  _Case('detail pickup ready long text', (t, scale, size) async {
    _serve(_long());
    await _detail(t, scale, size);
  }),
  _Case('detail pickup ready short text', (t, scale, size) async {
    _serve(orderJson());
    await _detail(t, scale, size);
  }),
  _Case('detail awaiting payment', (t, scale, size) async {
    _serve(_long(status: 'pending_payment', paymentStatus: 'pending'));
    await _detail(t, scale, size);
  }),
  _Case('detail cash confirmed', (t, scale, size) async {
    _serve(_long(status: 'confirmed', method: 'cash', paymentStatus: 'pending'));
    await _detail(t, scale, size);
  }),
  _Case('detail delivery with courier', (t, scale, size) async {
    _serve(_long(
        id: 'o2',
        status: 'out_for_delivery',
        fulfillment: 'delivery',
        courier: {'bookingReference': 'BK-778-ABCDEF', 'estMinutes': 18},
        eta: kNow.add(const Duration(minutes: 20))));
    await _detail(t, scale, size, id: 'o2');
  }),
  _Case('detail delivery preparing', (t, scale, size) async {
    _serve(_long(id: 'o2', status: 'preparing', fulfillment: 'delivery'));
    await _detail(t, scale, size, id: 'o2');
  }),
  _Case('detail completed with impact', (t, scale, size) async {
    _serve(_long(status: 'completed', impact: {'kg': 1.84, 'co2e': 2.0, 'meals': 4}));
    await _detail(t, scale, size);
  }),
  _Case('detail cancelled refunded', (t, scale, size) async {
    _serve(_long(status: 'cancelled', paymentStatus: 'refunded'));
    await _detail(t, scale, size);
  }),
  _Case('detail error', (t, scale, size) => _detail(t, scale, size, id: 'missing')),
  _Case('detail help sheet', (t, scale, size) async {
    _serve(_long());
    await _detail(t, scale, size, act: () async {
      await t.tap(find.byIcon(Symbols.help).first);
    });
  }),
  _Case('cancel sheet', (t, scale, size) async {
    _serve(_long(status: 'confirmed'));
    await _detail(t, scale, size, act: () async {
      await t.tap(find.text('Cancel order'));
    });
  }),
  _Case('cancel sheet with the server refusing', (t, scale, size) async {
    _serve(_long(status: 'confirmed'));
    _failOn = 'PUT';
    await _detail(t, scale, size, act: () async {
      await t.tap(find.text('Cancel order'));
      await settle(t);
      await t.tap(find.text('Cancel order').last);
    });
  }),

  // ── Tracking ──
  _Case('tracking on the way with courier', (t, scale, size) async {
    _serve(_long(
        id: 'o2',
        status: 'out_for_delivery',
        fulfillment: 'delivery',
        courier: {'bookingReference': 'BK-778-ABCDEF', 'estMinutes': 18},
        eta: kNow.add(const Duration(minutes: 15))));
    await _tracking(t, scale, size);
  }),
  _Case('tracking on the way with rider and map', (t, scale, size) async {
    _serve(_long(
      id: 'o2',
      status: 'out_for_delivery',
      fulfillment: 'delivery',
      eta: kNow.add(const Duration(minutes: 15)),
      delivery: {
        'riderName': _longName,
        'riderPhone': '+250788111222',
        'pickupLocation': {
          'location': {'type': 'Point', 'coordinates': [30.0900, -1.9500]},
        },
        'dropoffLocation': {
          'location': {'type': 'Point', 'coordinates': [30.1100, -1.9400]},
        },
      },
    ));
    await _tracking(t, scale, size);
  }),
  _Case('tracking preparing', (t, scale, size) async {
    _serve(_long(id: 'o2', status: 'preparing', fulfillment: 'delivery'));
    await _tracking(t, scale, size);
  }),
  _Case('tracking delivered', (t, scale, size) async {
    _serve(_long(id: 'o2', status: 'completed', fulfillment: 'delivery'));
    await _tracking(t, scale, size);
  }),
  _Case('tracking cancelled', (t, scale, size) async {
    _serve(_long(id: 'o2', status: 'cancelled', fulfillment: 'delivery'));
    await _tracking(t, scale, size);
  }),

  // ── Review ──
  _Case('review pickup', (t, scale, size) async {
    _serve(_long(status: 'completed', impact: {'kg': 1.84, 'co2e': 2.0, 'meals': 4}));
    await pumpOrderScreen(t, ReviewScreen(orderId: 'o1', clock: () => kNow), Nav(),
        size: size, scale: scale);
    await settle(t);
  }),
  _Case('review delivery with a rating and a long comment', (t, scale, size) async {
    _serve(_long(id: 'o2', status: 'completed', fulfillment: 'delivery'));
    await pumpOrderScreen(
        t, ReviewScreen(orderId: 'o2', initialRating: 4, clock: () => kNow), Nav(),
        size: size, scale: scale);
    await settle(t);
    await t.enterText(find.byType(TextField), 'Lovely food and a very kind rider. ' * 12);
    await settle(t);
  }),
  _Case('review with the server refusing', (t, scale, size) async {
    _serve(_long(status: 'completed'));
    _failOn = 'POST';
    await pumpOrderScreen(
        t, ReviewScreen(orderId: 'o1', initialRating: 3, clock: () => kNow), Nav(),
        size: size, scale: scale);
    await settle(t);
    await t.tap(find.text('Submit review'));
    await settle(t);
  }),

  // ── Report a problem ──
  _Case('report empty', (t, scale, size) async {
    _serve(_long(status: 'completed'));
    await pumpOrderScreen(t, DisputeScreen(orderId: 'o1', clock: () => kNow), Nav(),
        size: size, scale: scale);
    await settle(t);
  }),
  _Case('report filled in with the server refusing', (t, scale, size) async {
    _serve(_long(status: 'completed'));
    _failOn = 'POST';
    await pumpOrderScreen(t, DisputeScreen(orderId: 'o1', clock: () => kNow), Nav(),
        size: size, scale: scale);
    await settle(t);
    await t.tap(find.text('Food was not as described'));
    await t.enterText(find.byType(TextField), 'The croissants were stale and cold. ' * 10);
    await settle(t);
    await t.tap(find.text('Submit report'));
    await settle(t);
  }),
  _Case('report received', (t, scale, size) async {
    await pumpOrderScreen(
      t,
      DisputeSubmittedScreen(
        receipt: DisputeReceipt(
          reference: '#44EE55',
          orderRef: '#ORD-20261122-AB12CD34EF',
          shopName: _longShop,
          issue: 'Food was not as described',
          submittedAt: kNow,
        ),
        clock: () => kNow,
      ),
      Nav(),
      size: size,
      scale: scale,
    );
    await settle(t);
  }),
  _Case('report received without a case', (t, scale, size) async {
    await pumpOrderScreen(
        t, DisputeSubmittedScreen(receipt: null, clock: () => kNow), Nav(),
        size: size, scale: scale);
    await settle(t);
  }),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBrandFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    _orders = [];
    _byId = {};
    _myReviews = [];
    _failOn = null;
    installFakeApi(extra: (o) {
      if (_failOn != null &&
          (o.path == _failOn || o.method == _failOn) &&
          o.path != AppEndpoints.notificationsUnreadCount) {
        return const FakeResponse(500, {
          'message': 'Something went wrong on our side. Please try again in a moment, and if it keeps happening contact support.',
        });
      }
      if (o.method == 'GET' && o.path == AppEndpoints.orders) {
        return FakeResponse(200, {'orders': _orders});
      }
      if (o.method == 'GET' && o.path == AppEndpoints.myReviews) {
        return FakeResponse(200, _myReviews);
      }
      if (o.method == 'GET' && o.path == '${AppEndpoints.settings}/public') {
        return const FakeResponse(200, {
          'courierHelpPhone': '+250 781 727 394',
          'supportEmail': 'customer.support@chopnow-rwanda.example.com',
          'supportPhone': '+250 788 000 111',
        });
      }
      if (o.method == 'GET' && o.path.startsWith('/orders/')) {
        final json = _byId[o.path.substring('/orders/'.length)];
        return json == null
            ? const FakeResponse(404, {'message': 'Order not found'})
            : FakeResponse(200, json);
      }
      if (o.method == 'GET' && o.path.startsWith('/listings/')) {
        final id = o.path.substring('/listings/'.length);
        return FakeResponse(
            200, listingJson(id, 'Item $id', endsIn: const Duration(hours: 1, minutes: 25)));
      }
      return null;
    });
  });
  tearDown(FakeSecureStorage.uninstall);

  for (final c in _cases) {
    for (final size in phoneSizes.entries) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets('${c.name} @ ${size.key} text x$scale', (tester) async {
          // Tall, same width: the whole screen is built so nothing is skipped.
          await c.run(tester, scale, Size(size.value.width, 3200));
          expect(tester.takeException(), isNull);
          // SNAP=true: one picture per screen at 390 wide, for comparing with the designs.
          if (const bool.fromEnvironment('SNAP') && size.key == 'stitch_390x844' && scale == 1.0) {
            await expectLater(find.byType(MaterialApp),
                matchesGoldenFile('goldens/snap/flow6_${c.name.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')}.png'));
          }
          await closeOrderSocket(tester);
        });
      }
    }
  }
}
