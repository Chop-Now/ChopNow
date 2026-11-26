import 'dart:async';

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
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/discovery_kit.dart';
import '../helpers/fake_dio_adapter.dart';
import '../helpers/fake_geolocator.dart';
import '../helpers/fake_secure_storage.dart';
import '../helpers/load_fonts.dart';
import '../helpers/orders_host.dart';

late Nav _nav;
late List<RequestOptions> _calls;
FutureOr<FakeResponse?> Function(RequestOptions)? _override;
late List<Map<String, dynamic>> _mine;
late List<Map<String, dynamic>> _available;
late bool _online;
StreamController<({double lat, double lng})>? _gps;
String? _proofPath;
final _uploads = <String>[];

DateTime clock() => kNow;

Map<String, dynamic> delivery(String id, {String status = 'assigned', num fee = 2200, String? deliveredAt, String order = 'o1'}) => {
      '_id': id,
      'status': status,
      'deliveryFee': fee,
      'distance': 3.6,
      'estimatedDuration': 12,
      'createdAt': kNow.subtract(const Duration(hours: 1)).toUtc().toIso8601String(),
      'order': {'_id': order, 'orderNumber': 'CN-8502'},
      'pickupLocation': {
        'businessName': 'Brioche Artisan Bakery',
        'address': 'KG 9 Ave, Nyarutarama, Kigali',
        'contactPhone': '+250788000111',
        'location': {'type': 'Point', 'coordinates': [30.09, -1.95]},
      },
      'dropoffLocation': {
        'recipientName': 'Keza Mutesi',
        'recipientPhone': '+250788112233',
        'address': 'KG 566 St, Kacyiru, Kigali',
        'instructions': 'Please call at the gate',
        'location': {'type': 'Point', 'coordinates': [30.06, -1.93]},
      },
      if (deliveredAt != null) 'statusTimestamps': {'deliveredAt': deliveredAt},
    };

AppUser rider() => AppUser(
      id: 'u1',
      firstName: 'Jean',
      lastName: 'Paul',
      email: 'j@p.rw',
      phone: '0788345678',
      roles: const ['consumer', 'rider'],
      activeRole: 'rider',
      addresses: const [],
      riderStatus: 'approved',
      riderDetails: const {'vehicleType': 'motorcycle', 'licensePlate': 'RA 123 A', 'phone': '+250788345678'},
    );

Iterable<RequestOptions> _sent(String method, String path) => _calls.where((c) => c.method == method && c.path == path);

const _marks = [
  '/rider/dashboard',
  '/rider/deliveries',
  '/rider/deliveries/:id',
  '/rider/requests/:id',
  '/rider/profile',
  '/rider/earnings',
  '/location/off',
  '/notifications',
  '/contact',
  '/home',
  '/help',
  '/legal/terms',
  '/legal/privacy',
  '/profile/settings',
];

Future<ProviderContainer> open(WidgetTester t, Widget screen, {Size size = const Size(390, 3200)}) async {
  _gps = StreamController<({double lat, double lng})>.broadcast();
  final c = await pumpOrderScreen(
    t,
    screen,
    _nav,
    size: size,
    extraMarks: _marks,
    overrides: [
      riderPositionStreamProvider.overrideWithValue(() => _gps!.stream),
      riderProofPickerProvider.overrideWithValue(() async => _proofPath),
      riderProofUploaderProvider.overrideWithValue((id, path) async => _uploads.add('$id|$path')),
    ],
  );
  await t.pump(const Duration(milliseconds: 50));
  // ignore: invalid_use_of_protected_member
  c.read(authProvider.notifier).state = AuthAuthenticated(token: 't', user: rider());
  await t.pump();
  await settle(t);
  await t.pump(const Duration(milliseconds: 600));
  return c;
}

Future<void> end(WidgetTester t) async {
  await _gps?.close();
  await closeOrderSocket(t);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBrandFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    GeolocatorPlatform.instance = FakeGeolocatorPlatform();
    _nav = Nav();
    _override = null;
    _mine = [];
    _available = [];
    _online = false;
    _proofPath = null;
    _uploads.clear();
    _calls = installFakeApi(extra: (o) async {
      final custom = await _override?.call(o);
      if (custom != null) return custom;
      if (o.method == 'GET' && o.path == AppEndpoints.riderAvailability) return FakeResponse(200, {'isOnline': _online});
      if (o.method == 'PUT' && o.path == AppEndpoints.riderAvailability) {
        _online = (o.data as Map)['isOnline'] == true;
        return FakeResponse(200, {'success': true, 'isOnline': _online});
      }
      if (o.method == 'GET' && o.path == AppEndpoints.myDeliveries) return FakeResponse(200, {'deliveries': _mine});
      if (o.method == 'GET' && o.path == AppEndpoints.availableDeliveries) return FakeResponse(200, {'deliveries': _available});
      if (o.method == 'GET' && o.path == AppEndpoints.orderById('o1')) {
        return FakeResponse(200, {
          'order': {
            '_id': 'o1',
            'orderNumber': 'CN-8502',
            'notes': {'customerNotes': 'Ring twice'},
            'items': [
              {'quantity': 1, 'listing': {'title': 'Artisanal Sourdough Loaf', 'category': 'baked-goods'}},
              {'quantity': 1, 'listing': {'title': 'Butter Croissants Box', 'category': 'baked-goods'}},
            ],
          }
        });
      }
      if (o.method == 'GET' && o.path == '${AppEndpoints.settings}/public') return const FakeResponse(200, {'courierHelpPhone': '+250 781 727 394'});
      if (o.method == 'GET' && o.path == AppEndpoints.riderEarnings) {
        return const FakeResponse(200, {'totalEarnings': 48600, 'thisWeek': 48600, 'today': 12400, 'totalDeliveries': 22, 'weeklyData': [6800, 8200, 9400, 7100, 11500, 5600, 0]});
      }
      if (o.method == 'GET' && o.path == AppEndpoints.payoutsMe) {
        return const FakeResponse(200, {
          'availableBalance': 48600,
          'pendingAmount': 0,
          'minimumWithdrawal': 5000,
          'payouts': [
            {'_id': 'p1', 'status': 'completed', 'amount': 42000, 'createdAt': '2026-10-18T10:00:00Z'}
          ],
        });
      }
      if (o.method == 'POST' && o.path == AppEndpoints.payoutsRequest) return const FakeResponse(201, {'ok': true});
      if (o.method == 'PATCH' && o.path.endsWith('/assign')) return FakeResponse(200, {'delivery': delivery('d2', status: 'assigned')});
      if (o.method == 'PATCH' && o.path.endsWith('/status')) {
        final st = (o.data as Map)['status'];
        return FakeResponse(200, {'delivery': delivery('d1', status: '$st')});
      }
      if (o.method == 'PATCH' && o.path.endsWith('/location')) return const FakeResponse(200, {'ok': true});
      return null;
    });
  });
  tearDown(FakeSecureStorage.uninstall);

  Future<void> slide(WidgetTester t) async {
    await t.drag(find.byIcon(Symbols.arrow_forward).first, const Offset(600, 0));
    await settle(t);
  }

  // ───────────────────────── Home ─────────────────────────
  group('Home', () {
    testWidgets('offline: says so, and sliding goes online', (t) async {
      await open(t, const RiderDashboardScreen(clock: clock, showTiles: false));
      expect(find.text('Offline Mode'), findsOneWidget);
      expect(find.text('You are offline'), findsOneWidget);
      expect(find.text('Slide to go online'), findsOneWidget);
      await slide(t);
      expect((_sent('PUT', AppEndpoints.riderAvailability).single.data as Map)['isOnline'], true);
      expect(find.text('You are online'), findsOneWidget);
      expect(find.text('Waiting for delivery requests...'), findsOneWidget);
      await end(t);
    });

    testWidgets('a short drag does not go online', (t) async {
      await open(t, const RiderDashboardScreen(clock: clock, showTiles: false));
      await t.drag(find.byIcon(Symbols.arrow_forward).first, const Offset(20, 0));
      await settle(t);
      expect(_sent('PUT', AppEndpoints.riderAvailability), isEmpty);
      await end(t);
    });

    testWidgets('online: the switch turns it off', (t) async {
      _online = true;
      await open(t, const RiderDashboardScreen(clock: clock, showTiles: false));
      expect(find.text('Online & Active'), findsOneWidget);
      await tapIt(t, find.byType(Switch));
      expect((_sent('PUT', AppEndpoints.riderAvailability).single.data as Map)['isOnline'], false);
      expect(find.text('Offline Mode'), findsOneWidget);
      await end(t);
    });

    testWidgets('the server refusing a change is said in its own words', (t) async {
      _override = (o) async => o.method == 'PUT' ? const FakeResponse(403, {'message': 'Your rider account is not approved yet'}) : null;
      await open(t, const RiderDashboardScreen(clock: clock, showTiles: false));
      await slide(t);
      expect(find.text('Your rider account is not approved yet'), findsOneWidget);
      await end(t);
    });

    testWidgets('requests waiting are listed, and one opens its request page', (t) async {
      _online = true;
      _available = [delivery('d2', fee: 2600)];
      await open(t, const RiderDashboardScreen(clock: clock, showTiles: false));
      expect(find.text('New requests'), findsOneWidget);
      expect(find.text('Brioche Artisan Bakery'), findsOneWidget);
      expect(find.text('2,600 RWF'), findsOneWidget);
      await tapIt(t, find.text('Brioche Artisan Bakery'));
      expect(_nav.last, '/rider/requests/d2');
      await end(t);
    });

    testWidgets("today's earnings and deliveries count, from completed deliveries", (t) async {
      _mine = [
        delivery('a', status: 'delivered', fee: 2200, deliveredAt: kNow.toUtc().toIso8601String()),
        delivery('b', status: 'delivered', fee: 1800, deliveredAt: kNow.toUtc().toIso8601String()),
        delivery('c', status: 'delivered', fee: 999, deliveredAt: kNow.subtract(const Duration(days: 3)).toUtc().toIso8601String()),
      ];
      await open(t, const RiderDashboardScreen(clock: clock, showTiles: false));
      expect(find.text('4,000'), findsOneWidget);
      expect(find.text('Deliveries'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      await end(t);
    });

    testWidgets('a delivery in progress is shown instead of new requests, and cannot be abandoned by going offline', (t) async {
      _online = true;
      _mine = [delivery('d1', status: 'picked_up')];
      _available = [delivery('d2')];
      await open(t, const RiderDashboardScreen(clock: clock, showTiles: false));
      expect(find.text('Delivery in progress'), findsOneWidget);
      expect(find.text('New requests'), findsNothing);
      await tapIt(t, find.byType(Switch));
      expect(find.text('Finish your delivery before going offline.'), findsOneWidget);
      expect(_sent('PUT', AppEndpoints.riderAvailability), isEmpty);
      await tapIt(t, find.text('Delivery in progress'));
      expect(_nav.last, '/rider/deliveries/d1');
      await end(t);
    });

    testWidgets('a status that cannot load offers Try again', (t) async {
      var fail = true;
      _override = (o) async => (fail && o.method == 'GET' && o.path == AppEndpoints.riderAvailability) ? const FakeResponse(500, {'message': 'down'}) : null;
      await open(t, const RiderDashboardScreen(clock: clock, showTiles: false));
      expect(find.text("We couldn't load your status"), findsOneWidget);
      fail = false;
      await tapIt(t, find.text('Try again'));
      expect(find.text('Offline Mode'), findsOneWidget);
      await end(t);
    });
  });

  // ───────────────────────── Request ─────────────────────────
  group('New request', () {
    setUp(() {
      _online = true;
      _available = [delivery('d2', fee: 2600)];
    });

    testWidgets('shows what it pays, where from and to, and the distance', (t) async {
      await open(t, const RiderRequestScreen(deliveryId: 'd2', showTiles: false));
      expect(find.text('New Delivery Request'), findsOneWidget);
      expect(find.text('New Request!'), findsOneWidget);
      expect(find.text('2,600'), findsOneWidget);
      expect(find.text('Estimated Earnings'), findsOneWidget);
      expect(find.text('Brioche Artisan Bakery'), findsOneWidget);
      expect(find.text('Kacyiru, Kigali'), findsOneWidget);
      expect(find.text('3.6 km'), findsOneWidget);
      expect(find.textContaining('sec'), findsWidgets);
      await end(t);
    });

    testWidgets('Accept claims the delivery and opens it', (t) async {
      await open(t, const RiderRequestScreen(deliveryId: 'd2', showTiles: false));
      await tapIt(t, find.text('Accept'));
      expect(_sent('PATCH', AppEndpoints.assignDelivery('d2')), hasLength(1));
      expect(_nav.last, '/rider/deliveries/d2');
      await end(t);
    });

    testWidgets("someone else being quicker is explained and the page stays", (t) async {
      _override = (o) async => o.path.endsWith('/assign') ? const FakeResponse(409, {'message': 'Delivery already has a rider assigned'}) : null;
      await open(t, const RiderRequestScreen(deliveryId: 'd2', showTiles: false));
      await tapIt(t, find.text('Accept'));
      expect(find.text('Delivery already has a rider assigned'), findsOneWidget);
      expect(_nav.visited, isEmpty);
      await end(t);
    });

    testWidgets('Decline lets it go and returns home, and it is not offered again', (t) async {
      final c = await open(t, const RiderRequestScreen(deliveryId: 'd2', showTiles: false));
      await tapIt(t, find.text('Decline'));
      expect(c.read(declinedRequestsProvider), {'d2'});
      expect(_sent('PATCH', AppEndpoints.assignDelivery('d2')), isEmpty);
      expect(_nav.last, '/rider/dashboard');
      await end(t);
    });

    testWidgets('an unanswered request is let go when the time runs out', (t) async {
      final c = await open(t, const RiderRequestScreen(deliveryId: 'd2', showTiles: false, seconds: 2));
      await t.pump(const Duration(seconds: 3));
      await settle(t);
      expect(c.read(declinedRequestsProvider), {'d2'});
      expect(_nav.last, '/rider/dashboard');
      await end(t);
    });

    testWidgets('a request that is gone says so', (t) async {
      _available = [];
      await open(t, const RiderRequestScreen(deliveryId: 'd2', showTiles: false));
      expect(find.text('This request is no longer available'), findsOneWidget);
      await tapIt(t, find.text('Back to home'));
      expect(_nav.last, '/rider/dashboard');
      await end(t);
    });
  });

  // ───────────────────────── Delivery ─────────────────────────
  group('a delivery, stage by stage', () {
    Future<void> openDelivery(WidgetTester t, String status) async {
      _mine = [delivery('d1', status: status)];
      await open(t, const RiderDeliveryScreen(deliveryId: 'd1', showTiles: false));
    }

    testWidgets('to pickup: the vendor, the order and the protocol', (t) async {
      await openDelivery(t, 'assigned');
      expect(find.text('Navigate to Pickup'), findsOneWidget);
      expect(find.text('Brioche Artisan Bakery'), findsOneWidget);
      expect(find.text('KG 9 Ave, Nyarutarama, Kigali'), findsOneWidget);
      expect(find.textContaining('Order #CN-8502'), findsWidgets);
      expect(find.textContaining('1x Artisanal Sourdough Loaf'), findsOneWidget);
      expect(find.textContaining('Pickup Protocol'), findsOneWidget);
      expect(find.text('External Map'), findsOneWidget);
      await end(t);
    });

    testWidgets('Arrived at pickup opens the checklist; Back returns', (t) async {
      await openDelivery(t, 'assigned');
      await tapIt(t, find.text('Arrived at pickup'));
      expect(find.text('Confirm Pickup'), findsOneWidget);
      expect(find.text('0 of 2 items checked'), findsOneWidget);
      await t.tap(find.bySemanticsLabel('Go back'));
      await settle(t);
      expect(find.text('Navigate to Pickup'), findsOneWidget);
      await end(t);
    });

    testWidgets('starting with unchecked items asks first; only a yes moves it on, one server step at a time', (t) async {
      await openDelivery(t, 'assigned');
      await tapIt(t, find.text('Arrived at pickup'));
      await tapIt(t, find.text('Picked up & Start Delivery'));
      expect(find.text('Check everything first?'), findsOneWidget);
      await tapIt(t, find.text('Keep checking'));
      expect(_calls.where((c) => c.method == 'PATCH'), isEmpty);
      await tapIt(t, find.text('1x Artisanal Sourdough Loaf'));
      await tapIt(t, find.text('1x Butter Croissants Box'));
      expect(find.text('2 of 2 items checked'), findsOneWidget);
      await tapIt(t, find.text('Picked up & Start Delivery'));
      final statuses = [for (final c in _calls.where((c) => c.method == 'PATCH' && c.path.endsWith('/status'))) (c.data as Map)['status']];
      expect(statuses, ['picked_up', 'in_transit']);
      await end(t);
    });

    testWidgets('to the customer: who, where, the note, the payout, and a way to call', (t) async {
      await openDelivery(t, 'in_transit');
      expect(find.text('Navigate to Customer'), findsOneWidget);
      expect(find.text('Keza Mutesi'), findsOneWidget);
      expect(find.text('KG 566 St, Kacyiru, Kigali'), findsOneWidget);
      expect(find.textContaining('Ring twice'), findsOneWidget);
      expect(find.text('Earn 2,200 RWF'), findsOneWidget);
      expect(find.textContaining('Call customer'), findsOneWidget);
      expect(find.bySemanticsLabel('Send SMS to customer'), findsOneWidget);
      await end(t);
    });

    testWidgets('complete: the photo is optional, and completing marks it delivered', (t) async {
      _proofPath = '/tmp/proof.jpg';
      await openDelivery(t, 'in_transit');
      await tapIt(t, find.text('Arrived at customer'));
      expect(find.text('Complete Delivery'), findsOneWidget);
      expect(find.text('Deliver to Keza'), findsOneWidget);
      await tapIt(t, find.text('Add photo'));
      expect(find.text('Retake photo'), findsOneWidget);
      await tapIt(t, find.text('Complete delivery'));
      expect(_uploads, ['d1|/tmp/proof.jpg']);
      expect((_sent('PATCH', AppEndpoints.deliveryStatus('d1')).last.data as Map)['status'], 'delivered');
      await end(t);
    });

    testWidgets('completing without a photo is allowed', (t) async {
      await openDelivery(t, 'in_transit');
      await tapIt(t, find.text('Arrived at customer'));
      await tapIt(t, find.text('Complete delivery'));
      expect(_uploads, isEmpty);
      expect(_sent('PATCH', AppEndpoints.deliveryStatus('d1')), hasLength(1));
      await end(t);
    });

    testWidgets("the server's refusal on completing is shown and the rider stays", (t) async {
      _override = (o) async => o.path.endsWith('/status') ? const FakeResponse(400, {'message': "Cannot transition from 'assigned' to 'delivered'"}) : null;
      await openDelivery(t, 'in_transit');
      await tapIt(t, find.text('Arrived at customer'));
      await tapIt(t, find.text('Complete delivery'));
      expect(find.textContaining('Cannot transition'), findsOneWidget);
      expect(find.text('Complete Delivery'), findsOneWidget);
      await end(t);
    });

    testWidgets('delivered: the earnings and where to go next', (t) async {
      await openDelivery(t, 'delivered');
      expect(find.text('Delivery complete!'), findsOneWidget);
      expect(find.text('+2,200'), findsOneWidget);
      expect(find.textContaining('handed over to Keza Mutesi in Kacyiru'), findsOneWidget);
      await tapIt(t, find.text('View delivery receipt'));
      expect(_nav.last, '/rider/deliveries');
      await end(t);
    });

    testWidgets('delivered: Next delivery goes home', (t) async {
      await openDelivery(t, 'delivered');
      await tapIt(t, find.textContaining('Next delivery'));
      expect(_nav.last, '/rider/dashboard');
      await end(t);
    });

    testWidgets('a cancelled delivery says so', (t) async {
      await openDelivery(t, 'cancelled');
      expect(find.text('This delivery was cancelled'), findsOneWidget);
      await end(t);
    });

    testWidgets('a delivery that cannot be found says so', (t) async {
      _mine = [];
      await open(t, const RiderDeliveryScreen(deliveryId: 'nope', showTiles: false));
      expect(find.text("We couldn't find this delivery"), findsOneWidget);
      await end(t);
    });

    testWidgets('the position is shared with the customer, not more often than asked', (t) async {
      _mine = [delivery('d1', status: 'in_transit')];
      await open(t, const RiderDeliveryScreen(deliveryId: 'd1', showTiles: false, trackEvery: Duration(hours: 1)));
      _gps!.add((lat: -1.94, lng: 30.07));
      await settle(t);
      _gps!.add((lat: -1.941, lng: 30.071));
      await settle(t);
      final posts = _sent('PATCH', AppEndpoints.deliveryLocation('d1')).toList();
      expect(posts, hasLength(1));
      expect((posts.single.data as Map)['lat'], -1.94);
      await end(t);
    });

    testWidgets('when the phone cannot give a position the rider is told', (t) async {
      _mine = [delivery('d1', status: 'in_transit')];
      await open(t, const RiderDeliveryScreen(deliveryId: 'd1', showTiles: false));
      _gps!.addError('no gps');
      await settle(t);
      expect(find.textContaining("can't see your location"), findsOneWidget);
      _gps!.add((lat: -1.94, lng: 30.07));
      await settle(t);
      expect(find.textContaining("can't see your location"), findsNothing);
      await end(t);
    });
  });

  // ───────────────────────── Earnings, deliveries, profile ─────────────────────────
  group('Earnings', () {
    setUp(() {
      _mine = [delivery('a', status: 'delivered', fee: 2200, deliveredAt: kNow.toUtc().toIso8601String())];
    });

    testWidgets('the week, what can be paid out, the deliveries and past payouts', (t) async {
      await open(t, const RiderEarningsScreen(clock: clock));
      expect(find.text('Weekly Earnings'), findsOneWidget);
      expect(find.text('Available for Payout'), findsOneWidget);
      expect(find.text('48,600'), findsOneWidget);
      expect(find.text('MTWTFSS'.split('').first), findsOneWidget);
      expect(find.text('11.5k'.replaceAll('.5', '.5')), findsNothing);
      expect(find.text('Brioche Artisan Bakery → Kacyiru'), findsOneWidget);
      expect(find.text('+2,200 RWF'), findsOneWidget);
      expect(find.text('42,000 RWF'), findsOneWidget);
      await end(t);
    });

    testWidgets('tapping a bar reads its day', (t) async {
      await open(t, const RiderEarningsScreen(clock: clock));
      await tapIt(t, find.bySemanticsLabel(RegExp('^W, ')));
      expect(find.textContaining('on Wednesday'), findsOneWidget);
      await end(t);
    });

    testWidgets('Request payout asks for an amount and posts it as mobile money', (t) async {
      await open(t, const RiderEarningsScreen(clock: clock));
      await tapIt(t, find.text('Request payout').last);
      expect(find.text('Request a payout'), findsOneWidget);
      await t.enterText(find.byType(TextField).last, '20000');
      await settle(t);
      await tapIt(t, find.text('Request 20,000 RWF'));
      final body = _sent('POST', AppEndpoints.payoutsRequest).single.data as Map;
      expect(body['amount'], 20000);
      expect(body['method'], 'mobile');
      await end(t);
    });
  });

  group('Deliveries', () {
    testWidgets('the one in progress first, then the rest; only it can be opened', (t) async {
      _mine = [
        delivery('a', status: 'delivered', deliveredAt: kNow.toUtc().toIso8601String()),
        delivery('b', status: 'in_transit'),
        delivery('c', status: 'cancelled'),
      ];
      await open(t, const RiderDeliveriesScreen());
      expect(find.text('In progress'), findsOneWidget);
      expect(find.text('Delivered'), findsOneWidget);
      expect(find.text('Cancelled'), findsOneWidget);
      await tapIt(t, find.text('In progress'));
      expect(_nav.last, '/rider/deliveries/b');
      await end(t);
    });

    testWidgets('none yet', (t) async {
      await open(t, const RiderDeliveriesScreen());
      expect(find.text('No deliveries yet'), findsOneWidget);
      await end(t);
    });
  });

  group('Profile', () {
    testWidgets('who, vehicle, and the links', (t) async {
      await open(t, const RiderProfileScreen());
      expect(find.text('Jean Paul'), findsOneWidget);
      expect(find.text('Motorcycle • RA 123 A'), findsOneWidget);
      await tapIt(t, find.text('Help & FAQ'));
      expect(_nav.last, '/help');
      await end(t);
    });

    testWidgets('Log out asks first, goes offline, and signs out', (t) async {
      _online = true;
      final c = await open(t, const RiderProfileScreen());
      await tapIt(t, find.text('Log out'));
      await tapIt(t, find.text('Stay signed in'));
      expect(c.read(authProvider), isA<AuthAuthenticated>());
      await tapIt(t, find.text('Log out'));
      await tapIt(t, find.text('Log out').last);
      expect((_sent('PUT', AppEndpoints.riderAvailability).single.data as Map)['isOnline'], false);
      expect(c.read(authProvider), isNot(isA<AuthAuthenticated>()));
      await end(t);
    });

    testWidgets('Switch to customer view', (t) async {
      await open(t, const RiderProfileScreen());
      await tapIt(t, find.text('Switch to customer view'));
      expect(_sent('POST', AppEndpoints.switchRole).single.data, {'role': 'consumer'});
      expect(_nav.last, '/home');
      await end(t);
    });
  });
}
