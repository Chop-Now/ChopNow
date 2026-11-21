import 'package:dio/dio.dart' show RequestOptions;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chopnow/core/api/api_client.dart';
import 'package:chopnow/core/api/api_endpoints.dart';
import 'package:chopnow/features/business/business_orders_screen.dart';

import 'helpers/fake_dio_adapter.dart';
import 'helpers/fake_firebase.dart';
import 'helpers/fake_secure_storage.dart';

/// A shop's orders: pickup and courier deliveries, with the rules the server
/// enforces (Backend/controllers/orderController.js) reflected in the buttons.

Map<String, dynamic> _order({
  String id = 'o1',
  String number = 'CN-1001',
  String status = 'confirmed',
  String type = 'pickup',
  String method = 'mobile_money',
  String? courierRef,
  double total = 5000,
  double? vendorAmount = 4500,
}) =>
    {
      '_id': id,
      'orderNumber': number,
      'status': status,
      'fulfillmentType': type,
      'customer': {'firstName': 'Amina', 'lastName': 'Uwase'},
      'items': [
        {'title': 'Croissant Bag', 'quantity': 2},
      ],
      'payment': {'paymentMethod': method, 'paymentStatus': 'completed'},
      // A shop's copy: the food money only, never the delivery fee.
      'pricing': {'total': total, 'subtotal': total, if (vendorAmount != null) 'vendorAmount': vendorAmount},
      if (type == 'delivery')
        'deliveryDetails': {
          'address': 'KG 11 Ave, Kigali',
          'recipientName': 'Amina Uwase',
          'recipientPhone': '+250788123456',
        },
      if (courierRef != null)
        'courier': {'provider': 'moving_man', 'bookingReference': courierRef},
    };

/// The orders screen has animations that never finish, so `pumpAndSettle`
/// would time out; a fixed number of short pumps drains the network round trip
/// and any dialog transition instead.
Future<void> settle(WidgetTester tester, {int steps = 10}) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeHandler handler;
  late List<({String method, String path, dynamic data})> calls;
  late List<Map<String, dynamic>> orders;

  setUp(() async {
    installFakeFirebase();
    FakeSecureStorage.install();
    SharedPreferences.setMockInitialValues({});
    calls = [];
    orders = [];
    ApiClient.instance.httpClientAdapter =
        FakeHttpClientAdapter((options) => handler(options));
    handler = (RequestOptions o) {
      calls.add((method: o.method, path: o.path, data: o.data));
      if (o.method == 'GET' && o.path == AppEndpoints.orders) {
        return FakeResponse(200, {'orders': orders});
      }
      if (o.path == '${AppEndpoints.settings}/public') {
        return const FakeResponse(200, {'courierHelpPhone': '+250 781 727 394'});
      }
      return const FakeResponse(200, {'ok': true});
    };
  });

  tearDown(() async {
    FakeSecureStorage.uninstall();
    try {
      await TestWidgetsFlutterBinding.instance.setSurfaceSize(null);
    } catch (_) {}
  });

  Future<void> pumpScreen(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1800));
    await tester.pumpWidget(const ProviderScope(
      child: MaterialApp(home: BusinessOrdersScreen()),
    ));
    await settle(tester);
  }

  Future<void> openTab(WidgetTester tester, String label) async {
    await tester.tap(find.text(label).first);
    await settle(tester);
  }

  group('a pickup order', () {
    testWidgets('shows the food money and what the shop receives', (tester) async {
      orders = [_order(status: 'confirmed')];
      await pumpScreen(tester);
      await openTab(tester, 'Active');

      expect(find.text('RWF 5000'), findsOneWidget); // not "RWF 0" any more
      expect(find.textContaining('You receive RWF 4500'), findsOneWidget);
      expect(find.text('ORDER #CN-1001'), findsOneWidget);
    });

    testWidgets('ready for pickup asks for the pickup code, never "send out"',
        (tester) async {
      orders = [_order(status: 'ready_for_pickup')];
      await pumpScreen(tester);
      await openTab(tester, 'Active');

      expect(find.text('Verify & Complete'), findsOneWidget);
      expect(find.text('Send out for delivery'), findsNothing);
    });

    testWidgets('accepting a new order sets it to confirmed', (tester) async {
      orders = [_order(status: 'paid')];
      await pumpScreen(tester);

      await tester.tap(find.text('Accept'));
      await settle(tester);

      final put = calls.firstWhere((c) => c.method == 'PUT');
      expect(put.path, '/orders/o1/status');
      expect(put.data, {'status': 'confirmed'});
    });
  });

  group('declining and cancelling (the route the server actually accepts)', () {
    testWidgets('Decline asks for a reason and uses the cancel route, not the status route',
        (tester) async {
      orders = [_order(status: 'paid')];
      await pumpScreen(tester);

      await tester.tap(find.text('Decline'));
      await settle(tester);
      expect(find.text('Decline this order?'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'We have run out');
      await tester.tap(find.widgetWithText(TextButton, 'Decline'));
      await settle(tester);

      final put = calls.firstWhere((c) => c.method == 'PUT');
      expect(put.path, '/orders/o1/cancel');
      expect(put.data, {'reason': 'We have run out'});
      // It must never try to set 'cancelled' through the status endpoint.
      expect(calls.where((c) => c.path.endsWith('/status')), isEmpty);
      expect(find.text('Order declined'), findsOneWidget);
    });

    testWidgets('keeping the order sends nothing', (tester) async {
      orders = [_order(status: 'paid')];
      await pumpScreen(tester);

      await tester.tap(find.text('Decline'));
      await settle(tester);
      await tester.tap(find.text('Keep order'));
      await settle(tester);

      expect(calls.where((c) => c.method == 'PUT'), isEmpty);
    });

    testWidgets('an accepted order can be cancelled too', (tester) async {
      orders = [_order(status: 'preparing')];
      await pumpScreen(tester);
      await openTab(tester, 'Active');

      await tester.tap(find.text('Cancel order'));
      await settle(tester);
      await tester.tap(find.widgetWithText(TextButton, 'Cancel order'));
      await settle(tester);

      final put = calls.firstWhere((c) => c.method == 'PUT');
      expect(put.path, '/orders/o1/cancel');
      expect(put.data, <String, dynamic>{}); // no reason typed: none sent
    });

    testWidgets('the server\'s refusal is shown in its own words', (tester) async {
      orders = [_order(status: 'preparing')];
      handler = (RequestOptions o) {
        if (o.method == 'GET' && o.path == AppEndpoints.orders) {
          return FakeResponse(200, {'orders': orders});
        }
        if (o.path == '/settings/public') {
          return const FakeResponse(200, {});
        }
        return const FakeResponse(409, {
          'message':
              'A delivery rider has already been booked for this order, so it can no longer be cancelled.',
          'code': 'COURIER_BOOKED',
        });
      };
      await pumpScreen(tester);
      await openTab(tester, 'Active');

      await tester.tap(find.text('Cancel order'));
      await settle(tester);
      await tester.tap(find.widgetWithText(TextButton, 'Cancel order'));
      await settle(tester);

      expect(find.textContaining('rider has already been booked'), findsOneWidget);
    });
  });

  group('a courier delivery', () {
    testWidgets('is sent out (not completed with a pickup code), after a warning that books a rider',
        (tester) async {
      orders = [_order(status: 'confirmed', type: 'delivery')];
      await pumpScreen(tester);
      await openTab(tester, 'Active');

      expect(find.text('Verify & Complete'), findsNothing);
      await tester.tap(find.text('Send out for delivery'));
      await settle(tester);

      expect(find.text('Send this order out?'), findsOneWidget);
      expect(find.textContaining('can no longer be cancelled'), findsOneWidget);
      // Nothing is sent until the shop agrees.
      expect(calls.where((c) => c.method == 'PUT'), isEmpty);

      await tester.tap(find.text('Book the rider'));
      await settle(tester);

      final put = calls.firstWhere((c) => c.method == 'PUT');
      expect(put.path, '/orders/o1/status');
      expect(put.data, {'status': 'out_for_delivery'});
      expect(find.textContaining('courier rider has been booked'), findsWidgets);
    });

    testWidgets('a courier that cannot take the order shows the server\'s reason',
        (tester) async {
      orders = [_order(status: 'confirmed', type: 'delivery')];
      handler = (RequestOptions o) {
        if (o.method == 'GET' && o.path == AppEndpoints.orders) {
          return FakeResponse(200, {'orders': orders});
        }
        if (o.path == '/settings/public') return const FakeResponse(200, {});
        return const FakeResponse(422, {
          'message': 'Our courier could not take this order right now. Please try again in a few minutes.',
          'code': 'COURIER_BOOKING_FAILED',
        });
      };
      await pumpScreen(tester);
      await openTab(tester, 'Active');

      await tester.tap(find.text('Send out for delivery'));
      await settle(tester);
      await tester.tap(find.text('Book the rider'));
      await settle(tester);

      expect(find.textContaining('courier could not take this order'), findsOneWidget);
    });

    testWidgets('shows who receives it with a call button, and the address',
        (tester) async {
      orders = [_order(status: 'confirmed', type: 'delivery')];
      await pumpScreen(tester);
      await openTab(tester, 'Active');

      expect(find.text('KG 11 Ave, Kigali'), findsOneWidget);
      expect(find.text('Who receives it'), findsOneWidget);
      expect(find.text('Amina Uwase'), findsWidgets);
    });

    testWidgets('on its way with a rider booked: stays visible, shows the reference and help line, offers no buttons',
        (tester) async {
      orders = [
        _order(status: 'out_for_delivery', type: 'delivery', courierRef: 'MM-2026-0042')
      ];
      await pumpScreen(tester);

      // Not "New" (it used to vanish from every tab).
      expect(find.text('MM-2026-0042'), findsNothing);
      await openTab(tester, 'Active');

      expect(find.text('MM-2026-0042'), findsOneWidget);
      expect(find.textContaining('+250 781 727 394'), findsWidgets);
      expect(find.textContaining('ChopNow marks this order delivered'), findsOneWidget);
      expect(find.text('Mark as delivered'), findsNothing);
      expect(find.text('Cancel order'), findsNothing);
      expect(find.text('ON THE WAY'), findsOneWidget);
    });

    testWidgets('on its way with NO courier (shop\'s own rider): the shop can mark it delivered',
        (tester) async {
      orders = [_order(status: 'out_for_delivery', type: 'delivery')];
      await pumpScreen(tester);
      await openTab(tester, 'Active');

      expect(find.text('Mark as delivered'), findsOneWidget);
      await tester.tap(find.text('Mark as delivered'));
      await settle(tester);
      expect(find.text('Mark as delivered?'), findsOneWidget);
      await tester.tap(find.text('Delivered'));
      await settle(tester);

      final put = calls.firstWhere((c) => c.method == 'PUT');
      expect(put.data, {'status': 'completed'});
    });
  });

  testWidgets('an order still waiting for mobile-money payment is not shown to the shop',
      (tester) async {
    orders = [_order(status: 'pending_payment', method: 'mobile_money')];
    await pumpScreen(tester);

    expect(find.text('ORDER #CN-1001'), findsNothing);
    await openTab(tester, 'Active');
    expect(find.text('ORDER #CN-1001'), findsNothing);
  });
}
