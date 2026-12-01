import 'package:chopnow/core/api/api_endpoints.dart';
import 'package:chopnow/features/business/orders/pickup_confirmed_screen.dart';
import 'package:chopnow/features/business/orders/pickup_scanner.dart';
import 'package:chopnow/features/business/orders/vendor_order_detail_screen.dart';
import 'package:chopnow/features/business/orders/vendor_orders_screen.dart';
import 'package:chopnow/features/business/orders/verify_pickup_screen.dart';
import 'package:chopnow/core/utils/vendor_order_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/discovery_kit.dart';
import '../helpers/fake_dio_adapter.dart';
import '../helpers/fake_secure_storage.dart';
import '../helpers/load_fonts.dart';
import '../helpers/orders_host.dart';
import '../helpers/screen_harness.dart';

/// The vendor order screens at every phone size and 130% text, with long
/// names, big amounts, a long note, and every kind of order.

late List<Map<String, dynamic>> _orders;

const _long = 'The Very Long Named Artisanal Sourdough Country Loaf With Rosemary, Sea Salt & Olive Oil Special Edition';
const _longName = 'Maximilienne Uwimanimpaye-Nshuti';

DateTime clock() => kNow;

class _Cam implements PickupScanner {
  @override
  Widget view(void Function(String code) onCode) => const ColoredBox(color: Colors.black, child: SizedBox.expand());
  @override
  Future<void> toggleTorch() async {}
  @override
  Future<String?> fromImage(String path) async => null;
  @override
  void dispose() {}
}

Map<String, dynamic> vOrder({
  String id = 'o1',
  String status = 'confirmed',
  String type = 'pickup',
  String? courierRef,
  String? note,
  Map<String, dynamic>? extra,
}) =>
    {
      '_id': id,
      'orderNumber': 'CN-8501-20261122-AB12CD34',
      'status': status,
      'fulfillmentType': type,
      'createdAt': kNow.subtract(const Duration(minutes: 3)).toUtc().toIso8601String(),
      'customer': {'firstName': _longName, 'lastName': 'Niyonzima-Habimana', 'phone': '+250 788 456 789'},
      'items': [
        for (var i = 0; i < 3; i++)
          {
            'quantity': 12,
            'unitPrice': 1800000,
            'subtotal': 21600000,
            'listing': {
              'title': '$_long $i',
              'category': 'baked-goods',
              'timeWindow': {
                'availableFrom': kNow.subtract(const Duration(hours: 1)).toUtc().toIso8601String(),
                'availableUntil': kNow.add(const Duration(hours: 2, minutes: 15)).toUtc().toIso8601String(),
              },
            },
          },
      ],
      'payment': {'paymentMethod': 'mobile_money', 'paymentStatus': 'completed'},
      'pricing': {'subtotal': 64800000, 'total': 64800000, 'vendorAmount': 58320000},
      if (type == 'pickup') 'pickupDetails': {'pickupCode': 'A1B2C3'},
      if (type == 'delivery')
        'deliveryDetails': {
          'address': {'street': 'KG 11 Ave, Kacyiru Extension, Gasabo District', 'city': 'Kigali'},
          'recipientName': _longName,
          'recipientPhone': '+250788123456',
        },
      if (note != null) 'notes': {'customerNotes': note},
      if (courierRef != null) 'courier': {'bookingReference': courierRef},
      ...?extra,
    };

class _Case {
  const _Case(this.name, this.run);

  final String name;
  final Future<void> Function(WidgetTester t, double scale, Size size) run;
}

const _marks = [
  '/business/orders',
  '/business/orders/:id',
  '/business/orders/:id/verify',
  '/business/orders/verify',
  '/business/orders/pickup-confirmed',
  '/notifications',
  '/business/more',
];

Future<void> _show(WidgetTester t, Widget screen, double scale, Size size) async {
  await pumpOrderScreen(t, screen, Nav(), size: size, scale: scale, extraMarks: _marks, overrides: [
    pickupScannerFactoryProvider.overrideWithValue(() => _Cam()),
  ]);
  await settle(t);
  await t.pump(const Duration(milliseconds: 800));
}

final _cases = <_Case>[
  _Case('orders pending', (t, s, z) async {
    _orders = [vOrder(id: 'a', status: 'paid'), vOrder(id: 'b', status: 'paid', type: 'delivery')];
    await _show(t, const VendorOrdersScreen(clock: clock), s, z);
  }),
  _Case('orders preparing', (t, s, z) async {
    _orders = [vOrder(status: 'preparing', note: _long)];
    await _show(t, const VendorOrdersScreen(clock: clock), s, z);
  }),
  _Case('orders ready', (t, s, z) async {
    _orders = [vOrder(status: 'ready_for_pickup')];
    await _show(t, const VendorOrdersScreen(clock: clock), s, z);
  }),
  _Case('orders history', (t, s, z) async {
    _orders = [vOrder(status: 'completed'), vOrder(id: 'x', status: 'cancelled')];
    await _show(t, const VendorOrdersScreen(clock: clock, initialTab: OrdersTab.history), s, z);
  }),
  _Case('orders empty', (t, s, z) async {
    _orders = [];
    await _show(t, const VendorOrdersScreen(clock: clock), s, z);
  }),
  _Case('orders nothing matches', (t, s, z) async {
    _orders = [vOrder(status: 'paid')];
    await _show(t, const VendorOrdersScreen(clock: clock), s, z);
    await t.enterText(find.byType(TextField), 'zzzz');
    await settle(t);
  }),
  _Case('detail new with note', (t, s, z) async {
    _orders = [vOrder(status: 'paid', note: _long * 2)];
    await _show(t, const VendorOrderDetailScreen(orderId: 'o1', clock: clock), s, z);
  }),
  _Case('detail preparing', (t, s, z) async {
    _orders = [vOrder(status: 'preparing')];
    await _show(t, const VendorOrderDetailScreen(orderId: 'o1', clock: clock), s, z);
  }),
  _Case('detail ready', (t, s, z) async {
    _orders = [vOrder(status: 'ready_for_pickup')];
    await _show(t, const VendorOrderDetailScreen(orderId: 'o1', clock: clock), s, z);
  }),
  _Case('detail delivery confirmed', (t, s, z) async {
    _orders = [vOrder(status: 'confirmed', type: 'delivery', note: _long)];
    await _show(t, const VendorOrderDetailScreen(orderId: 'o1', clock: clock), s, z);
  }),
  _Case('detail delivery on its way', (t, s, z) async {
    _orders = [vOrder(status: 'out_for_delivery', type: 'delivery', courierRef: 'MM-2026-0042-LONG-REFERENCE')];
    await _show(t, const VendorOrderDetailScreen(orderId: 'o1', clock: clock), s, z);
  }),
  _Case('detail cancelled with reason', (t, s, z) async {
    _orders = [vOrder(status: 'cancelled', extra: {'cancellation': {'by': 'vendor', 'reason': _long}})];
    await _show(t, const VendorOrderDetailScreen(orderId: 'o1', clock: clock), s, z);
  }),
  _Case('verify pickup', (t, s, z) => _show(t, const VerifyPickupScreen(), s, z)),
  _Case('verify pickup with error', (t, s, z) async {
    await _show(t, const VerifyPickupScreen(), s, z);
    await t.enterText(find.byType(TextField).first, 'ZZZZZZ');
    await settle(t);
  }),
  _Case('pickup confirmed', (t, s, z) async {
    final o = vOrder(status: 'completed', extra: {
      'pickupDetails': {'pickupCode': 'A1B2C3', 'pickedUpAt': kNow.toUtc().toIso8601String()},
      'impact': {'kg': 1234.5, 'co2e': 3456.75, 'meals': 2},
    });
    await _show(t, PickupConfirmedScreen(order: o, code: 'A1B2C3', clock: clock), s, z);
  }),
  _Case('pickup confirmed bare', (t, s, z) => _show(t, const PickupConfirmedScreen(order: {}), s, z)),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBrandFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({'vendor_approved_seen_b1': true});
    _orders = [];
    installFakeApi(extra: (o) {
      if (o.method == 'GET' && o.path == AppEndpoints.myBusinesses) {
        return const FakeResponse(200, {
          'businesses': [
            {
              '_id': 'b1',
              'name': 'Brioche Artisan Bakery',
              'type': 'bakery',
              'status': 'active',
              'address': {'street': 'KG 9 Ave, Nyarutarama Extension Sector, Kigali'},
              'verification': {'status': 'approved'},
            }
          ]
        });
      }
      if (o.method == 'GET' && o.path == AppEndpoints.orders) return FakeResponse(200, {'orders': _orders});
      if (o.method == 'GET' && o.path == AppEndpoints.orderById('o1')) return FakeResponse(200, {'order': _orders.first});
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
                matchesGoldenFile('goldens/snap/flow9c_orders_${c.name.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')}.png'));
          }
          await closeOrderSocket(tester);
        });
      }
    }
  }
}
