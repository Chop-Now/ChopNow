import 'package:chopnow/core/api/api_endpoints.dart';
import 'package:chopnow/core/models/user_model.dart';
import 'package:chopnow/core/providers/auth_provider.dart';
import 'package:chopnow/core/providers/rider_provider.dart';
import 'package:chopnow/features/rider/delivery/rider_delivery_screen.dart';
import 'package:chopnow/features/rider/earnings/rider_earnings_screen.dart';
import 'package:chopnow/features/rider/home/rider_dashboard_screen.dart';
import 'package:chopnow/features/rider/home/rider_deliveries_screen.dart';
import 'package:chopnow/features/rider/home/rider_profile_screen.dart';
import 'package:chopnow/features/rider/home/rider_request_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/discovery_kit.dart';
import '../helpers/fake_dio_adapter.dart';
import '../helpers/fake_geolocator.dart';
import '../helpers/fake_secure_storage.dart';
import '../helpers/load_fonts.dart';
import '../helpers/orders_host.dart';
import '../helpers/screen_harness.dart';

/// Every rider screen at every phone size and 130% text, with long names,
/// big amounts and every stage of a delivery.

DateTime clock() => kNow;

const _long = 'The Very Long Named Brioche Artisan Bakery & Patisserie Kigali Heights Extension Ltd';

late List<Map<String, dynamic>> _mine;
late List<Map<String, dynamic>> _available;
late bool _online;

Map<String, dynamic> delivery(String id, {String status = 'assigned', num fee = 2200000, String? deliveredAt}) => {
      '_id': id,
      'status': status,
      'deliveryFee': fee,
      'distance': 13.64,
      'estimatedDuration': 125,
      'createdAt': kNow.toUtc().toIso8601String(),
      'order': {'_id': 'o1', 'orderNumber': 'CN-8502-20261122-AB12CD34'},
      'pickupLocation': {
        'businessName': _long,
        'address': 'KG 9 Ave, House 14, Nyarutarama Extension Sector, Kigali, Rwanda',
        'contactPhone': '+250788000111',
        'location': {'type': 'Point', 'coordinates': [30.09, -1.95]},
      },
      'dropoffLocation': {
        'recipientName': 'Maximilienne Uwimanimpaye-Nshuti',
        'recipientPhone': '+250788112233',
        'address': 'KG 566 St, House 22, Kacyiru Extension, Gasabo District, Kigali',
        'instructions': 'Please call when you reach the gate, the doorbell is currently broken. Thank you very much!',
        'location': {'type': 'Point', 'coordinates': [30.06, -1.93]},
      },
      if (deliveredAt != null) 'statusTimestamps': {'deliveredAt': deliveredAt},
    };

class _Case {
  const _Case(this.name, this.run);

  final String name;
  final Future<void> Function(WidgetTester t, double scale, Size size) run;
}

const _marks = ['/rider/dashboard', '/rider/deliveries', '/rider/deliveries/:id', '/rider/requests/:id', '/rider/profile', '/location/off', '/notifications', '/contact', '/help', '/home', '/legal/terms', '/legal/privacy', '/profile/settings'];

Future<void> _show(WidgetTester t, Widget screen, double scale, Size size) async {
  final c = await pumpOrderScreen(t, screen, Nav(), size: size, scale: scale, extraMarks: _marks, overrides: [
    riderPositionStreamProvider.overrideWithValue(() => const Stream.empty()),
  ]);
  await t.pump(const Duration(milliseconds: 50));
  // ignore: invalid_use_of_protected_member
  c.read(authProvider.notifier).state = const AuthAuthenticated(
    token: 't',
    user: AppUser(
      id: 'u1',
      firstName: 'Maximilienne',
      lastName: 'Uwimanimpaye-Nshuti',
      email: 'j@p.rw',
      phone: '0788345678',
      roles: ['consumer', 'rider'],
      activeRole: 'rider',
      addresses: [],
      riderStatus: 'approved',
      riderDetails: {'vehicleType': 'motorcycle', 'licensePlate': 'RA 123 A', 'phone': '+250788345678'},
    ),
  );
  await t.pump();
  await settle(t);
  await t.pump(const Duration(milliseconds: 700));
}

Future<void> _stage(WidgetTester t, String status, double s, Size z, {Future<void> Function(WidgetTester)? then}) async {
  _mine = [delivery('d1', status: status)];
  await _show(t, const RiderDeliveryScreen(deliveryId: 'd1', showTiles: false), s, z);
  if (then != null) await then(t);
}

final _cases = <_Case>[
  _Case('home offline', (t, s, z) async {
    _online = false;
    await _show(t, const RiderDashboardScreen(clock: clock, showTiles: false), s, z);
  }),
  _Case('home online waiting', (t, s, z) async {
    _online = true;
    await _show(t, const RiderDashboardScreen(clock: clock, showTiles: false), s, z);
  }),
  _Case('home online with requests', (t, s, z) async {
    _online = true;
    _available = [delivery('d2'), delivery('d3', fee: 1800)];
    await _show(t, const RiderDashboardScreen(clock: clock, showTiles: false), s, z);
  }),
  _Case('home with a delivery in progress', (t, s, z) async {
    _online = true;
    _mine = [delivery('d1', status: 'picked_up'), delivery('a', status: 'delivered', deliveredAt: kNow.toUtc().toIso8601String())];
    await _show(t, const RiderDashboardScreen(clock: clock, showTiles: false), s, z);
  }),
  _Case('new request', (t, s, z) async {
    _available = [delivery('d2')];
    await _show(t, const RiderRequestScreen(deliveryId: 'd2', showTiles: false), s, z);
  }),
  _Case('request gone', (t, s, z) async {
    await _show(t, const RiderRequestScreen(deliveryId: 'nope', showTiles: false), s, z);
  }),
  _Case('navigate to pickup', (t, s, z) => _stage(t, 'assigned', s, z)),
  _Case('confirm pickup', (t, s, z) => _stage(t, 'assigned', s, z, then: (t) async {
        await t.tap(find.text('Arrived at pickup'));
        await settle(t);
      })),
  _Case('navigate to customer', (t, s, z) => _stage(t, 'in_transit', s, z)),
  _Case('complete delivery', (t, s, z) => _stage(t, 'in_transit', s, z, then: (t) async {
        await t.tap(find.text('Arrived at customer'));
        await settle(t);
      })),
  _Case('delivery complete', (t, s, z) => _stage(t, 'delivered', s, z)),
  _Case('delivery cancelled', (t, s, z) => _stage(t, 'cancelled', s, z)),
  _Case('earnings', (t, s, z) async {
    _mine = [for (var i = 0; i < 3; i++) delivery('a$i', status: 'delivered', deliveredAt: kNow.toUtc().toIso8601String())];
    await _show(t, const RiderEarningsScreen(clock: clock), s, z);
  }),
  _Case('deliveries', (t, s, z) async {
    _mine = [delivery('b', status: 'in_transit'), delivery('a', status: 'delivered', deliveredAt: kNow.toUtc().toIso8601String()), delivery('c', status: 'cancelled')];
    await _show(t, const RiderDeliveriesScreen(), s, z);
  }),
  _Case('deliveries empty', (t, s, z) => _show(t, const RiderDeliveriesScreen(), s, z)),
  _Case('profile', (t, s, z) => _show(t, const RiderProfileScreen(), s, z)),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBrandFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    GeolocatorPlatform.instance = FakeGeolocatorPlatform();
    _mine = [];
    _available = [];
    _online = false;
    installFakeApi(extra: (o) async {
      if (o.method == 'GET' && o.path == AppEndpoints.riderAvailability) return FakeResponse(200, {'isOnline': _online});
      if (o.method == 'GET' && o.path == AppEndpoints.myDeliveries) return FakeResponse(200, {'deliveries': _mine});
      if (o.method == 'GET' && o.path == AppEndpoints.availableDeliveries) return FakeResponse(200, {'deliveries': _available});
      if (o.method == 'GET' && o.path == AppEndpoints.orderById('o1')) {
        return FakeResponse(200, {
          'order': {
            '_id': 'o1',
            'notes': {'customerNotes': 'Ring twice and wait by the gate please, thank you so much for your help today'},
            'items': [
              for (var i = 0; i < 3; i++) {'quantity': 12, 'listing': {'title': '$_long $i', 'category': 'baked-goods'}},
            ],
          }
        });
      }
      if (o.method == 'GET' && o.path == '${AppEndpoints.settings}/public') return const FakeResponse(200, {'courierHelpPhone': '+250 781 727 394'});
      if (o.method == 'GET' && o.path == AppEndpoints.riderEarnings) {
        return const FakeResponse(200, {'totalEarnings': 987654321, 'thisWeek': 123456789, 'today': 12400000, 'totalDeliveries': 2200, 'weeklyData': [6800000, 8200, 9400, 7100, 11500, 5600, 0]});
      }
      if (o.method == 'GET' && o.path == AppEndpoints.payoutsMe) {
        return const FakeResponse(200, {
          'availableBalance': 987654321,
          'minimumWithdrawal': 5000,
          'payouts': [
            {'_id': 'p1', 'status': 'completed', 'amount': 42000000, 'createdAt': '2026-10-18T10:00:00Z'},
            {'_id': 'p2', 'status': 'failed', 'amount': 38500, 'createdAt': '2026-10-11T10:00:00Z'},
          ],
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
          await c.run(tester, scale, Size(size.value.width, 3200));
          final ex = tester.takeException();
          if (ex != null) fail(ex is FlutterError ? ex.toStringDeep() : '$ex');
          // SNAP=true: one picture per screen at 390 wide, for comparing with the designs.
          if (const bool.fromEnvironment('SNAP') && size.key == 'stitch_390x844' && scale == 1.0) {
            await expectLater(find.byType(MaterialApp),
                matchesGoldenFile('goldens/snap/flow10b_${c.name.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')}.png'));
          }
          await closeOrderSocket(tester);
        });
      }
    }
  }
}
