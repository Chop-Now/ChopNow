import 'package:dio/dio.dart' show RequestOptions;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chopnow/core/api/api_client.dart';
import 'package:chopnow/core/api/api_endpoints.dart';
import 'package:chopnow/core/models/listing_model.dart';
import 'package:chopnow/core/models/user_model.dart';
import 'package:chopnow/core/providers/auth_provider.dart';
import 'package:chopnow/core/providers/cart_provider.dart';
import 'package:chopnow/features/cart/checkout_screen.dart';
import 'package:chopnow/shared/animations/scale_tap.dart';
import 'package:chopnow/shared/widgets/buttons/cn_buttons.dart';

import 'helpers/fake_dio_adapter.dart';
import 'helpers/fake_firebase.dart';
import 'helpers/fake_secure_storage.dart';
import 'helpers/test_app.dart';

/// Checkout for a courier delivery: priced for the exact spot, a phone the
/// rider can call, and never a guessed location.

const _kigaliHome = UserAddress(
  id: 'a1',
  label: 'Home',
  street: 'KG 11 Ave',
  city: 'Kigali',
  isDefault: true,
  coordinates: [30.126, -1.95], // [lng, lat]
);

// What the app used to save when an address could not be found.
const _neverLocated = UserAddress(
  id: 'a2',
  label: 'Old',
  street: 'Somewhere in Kigali',
  city: 'Kigali',
  isDefault: true,
  coordinates: [30.0619, -1.9441],
);

Listing _listing() => const Listing(
      id: 'l1',
      title: 'Test Meal',
      description: 'A test meal',
      price: 10000,
      offerPrice: 5000,
      quantity: 5,
      photos: [],
    );

Map<String, dynamic> _courierQuote({bool needsLocation = false, double fee = 1370}) {
  final deliveryFee = needsLocation ? 0.0 : fee;
  return {
    'totals': {
      'subtotal': 5000.0,
      'deliveryFee': deliveryFee,
      'tax': 0,
      'total': 5000.0 + deliveryFee,
    },
    'vendors': [
      {
        'business': {'name': 'Chop Test'},
        'pricing': {'deliveryFee': deliveryFee},
        if (!needsLocation)
          'courier': {'provider': 'moving_man', 'distanceKm': 4.2, 'estMinutes': 18},
        'items': [
          {'title': 'Test Meal', 'quantity': 1, 'subtotal': 5000.0},
        ],
      },
    ],
    'options': {
      'cashPaymentsEnabled': true,
      'deliveryFeePerVendor': 1000.0,
      'taxPercent': 0,
      'taxLabel': 'Tax',
      'courierDelivery': true,
      'deliveryNeedsLocation': needsLocation,
    },
  };
}

Map<String, dynamic> _checkoutOk() => {
      'orders': [
        {
          '_id': 'o1',
          'status': 'pending_payment',
          'items': [],
          'pricing': {'total': 6370.0},
          'payment': {'paymentMethod': 'mobile_money', 'paymentStatus': 'pending'},
        },
      ],
      'checkoutId': null,
      'totals': {'total': 6370.0},
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeHandler handler;
  late List<RequestRecord> quotes;
  late List<RequestRecord> checkouts;

  setUp(() async {
    installFakeFirebase();
    FakeSecureStorage.install();
    SharedPreferences.setMockInitialValues({});
    quotes = [];
    checkouts = [];
    ApiClient.instance.httpClientAdapter =
        FakeHttpClientAdapter((options) => handler(options));
    handler = (options) => throw StateError(
        'Unstubbed request: ${options.method} ${options.path}');
  });

  tearDown(() async {
    FakeSecureStorage.uninstall();
    try {
      await TestWidgetsFlutterBinding.instance.setSurfaceSize(null);
    } catch (_) {}
  });

  /// Standard handler: records quote/checkout bodies and answers them.
  void answer({
    Map<String, dynamic>? quote,
    FakeResponse? checkout,
  }) {
    handler = (options) {
      if (options.path == AppEndpoints.ordersQuote) {
        quotes.add(RequestRecord.of(options));
        return FakeResponse(200, quote ?? _courierQuote());
      }
      if (options.path == AppEndpoints.ordersCheckout) {
        checkouts.add(RequestRecord.of(options));
        return checkout ?? FakeResponse(200, _checkoutOk());
      }
      throw StateError('Unexpected path ${options.path}');
    };
  }

  Future<void> pumpCheckout(
    WidgetTester tester, {
    List<UserAddress> addresses = const [_kigaliHome],
    String? phone = '0788000000',
  }) async {
    await tester.binding.setSurfaceSize(const Size(800, 1800));
    final container = ProviderContainer();
    container.read(cartProvider.notifier);
    container.read(authProvider.notifier);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(routerConfig: _router()),
    ));
    await tester.pump(const Duration(milliseconds: 10));
    container.read(cartProvider.notifier).addItem(_listing());
    // ignore: invalid_use_of_protected_member
    container.read(authProvider.notifier).state = AuthAuthenticated(
      token: 'test-token',
      user: AppUser(
        id: 'u1',
        firstName: 'Ama',
        lastName: 'K',
        email: 'buyer@chopnow.rw',
        phone: phone,
        roles: const ['consumer'],
        activeRole: 'consumer',
        addresses: addresses,
      ),
    );
    await tester.pump();
    await tester.pumpAndSettle();
  }

  Future<void> chooseDelivery(WidgetTester tester) async {
    // Second ScaleTap is the "Delivery" option (first is "Self-Pickup").
    await tester.tap(find.byType(ScaleTap).at(1));
    await tester.pumpAndSettle();
  }

  CnPrimaryButton cta(WidgetTester tester) =>
      tester.widget<CnPrimaryButton>(find.byType(CnPrimaryButton).last);

  group('pricing a delivery', () {
    testWidgets('sends the delivery spot and shows the courier price, distance and time',
        (tester) async {
      answer();
      await pumpCheckout(tester);
      await chooseDelivery(tester);

      final quote = quotes.last.data;
      expect(quote['fulfillmentType'], 'delivery');
      final details = quote['deliveryDetails'] as Map;
      expect(details['location'], {'lat': -1.95, 'lng': 30.126});
      expect(details['address'], 'KG 11 Ave, Kigali');
      // A quote does not need the phone.
      expect(details.containsKey('recipientPhone'), isFalse);

      expect(find.text('RWF 1370'), findsWidgets);
      expect(find.text('About 4.2 km · around 18 min'), findsOneWidget);
      expect(find.textContaining('priced for your address'), findsOneWidget);
    });

    testWidgets('a pickup quote carries no delivery details at all', (tester) async {
      answer();
      await pumpCheckout(tester);
      expect(quotes, isNotEmpty);
      expect(quotes.last.data['fulfillmentType'], 'pickup');
      expect((quotes.last.data as Map).containsKey('deliveryDetails'), isFalse);
    });

    testWidgets('while the server still needs a location it says so, and Place Order stays off',
        (tester) async {
      answer(quote: _courierQuote(needsLocation: true));
      await pumpCheckout(tester);
      await chooseDelivery(tester);

      expect(find.text('Choose your address'), findsOneWidget);
      expect(cta(tester).onTap, isNull);
    });

    testWidgets('a courier price that fails shows the courier\'s message and Try again re-asks',
        (tester) async {
      var calls = 0;
      handler = (options) {
        if (options.path == AppEndpoints.ordersQuote) {
          calls++;
          quotes.add(RequestRecord.of(options));
          if (calls == 1) {
            return const FakeResponse(
                503, {'message': 'Our courier is busy right now. Please try again.'});
          }
          return FakeResponse(200, _courierQuote());
        }
        throw StateError('Unexpected path ${options.path}');
      };

      await pumpCheckout(tester);
      expect(find.text('Our courier is busy right now. Please try again.'),
          findsOneWidget);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();

      expect(calls, 2);
      expect(find.text('Our courier is busy right now. Please try again.'),
          findsNothing);
      expect(find.text('Chop Test'), findsOneWidget);
    });
  });

  group('the number the rider calls', () {
    testWidgets('starts as the profile number, so most people never type it',
        (tester) async {
      answer();
      await pumpCheckout(tester, phone: '0788000000');
      await chooseDelivery(tester);
      final field = tester.widget<TextField>(find.byType(TextField).first);
      expect(field.controller!.text, '0788000000');
      expect(cta(tester).onTap, isNotNull);
    });

    testWidgets('no number: Place Order stays off', (tester) async {
      answer();
      await pumpCheckout(tester, phone: null);
      await chooseDelivery(tester);
      expect(cta(tester).onTap, isNull);
    });

    testWidgets('a number that is not a Rwandan mobile is explained and blocks the order',
        (tester) async {
      answer();
      await pumpCheckout(tester);
      await chooseDelivery(tester);

      await tester.enterText(find.byType(TextField).first, '12345');
      await tester.pump();

      expect(find.textContaining('Rwandan mobile number'), findsOneWidget);
      expect(cta(tester).onTap, isNull);

      await tester.enterText(find.byType(TextField).first, '0788 123 456');
      await tester.pump();
      expect(find.textContaining('Rwandan mobile number'), findsNothing);
      expect(cta(tester).onTap, isNotNull);
    });
  });

  group('placing a delivery order', () {
    testWidgets('sends the real spot and the rider phone in +250 form', (tester) async {
      answer();
      await pumpCheckout(tester);
      await chooseDelivery(tester);

      await tester.enterText(find.byType(TextField).first, '0788 123 456');
      await tester.pump();
      await tester.tap(find.byType(CnPrimaryButton).last);
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      expect(checkouts, hasLength(1));
      final body = checkouts.single.data as Map;
      expect(body['fulfillmentType'], 'delivery');
      final details = body['deliveryDetails'] as Map;
      expect(details['address'], 'KG 11 Ave, Kigali');
      expect(details['location'], {'lat': -1.95, 'lng': 30.126});
      expect(details['recipientPhone'], '+250788123456');
      expect(details['recipientName'], 'Ama K');
    });

    testWidgets('the server\'s refusal reaches the customer in the server\'s own words',
        (tester) async {
      answer(
          checkout: const FakeResponse(
              422, {'message': 'Please set your delivery location on the map'}));
      await pumpCheckout(tester);
      await chooseDelivery(tester);

      await tester.tap(find.byType(CnPrimaryButton).last);
      await tester.pumpAndSettle();

      expect(find.text('Please set your delivery location on the map'),
          findsOneWidget);
      expect(cta(tester).isLoading, isFalse);
    });
  });

  group('never a guessed location', () {
    testWidgets('an address that was never really located is flagged, cannot be used, and nothing is quoted for it',
        (tester) async {
      answer();
      await pumpCheckout(tester, addresses: const [_neverLocated]);
      await chooseDelivery(tester);

      expect(find.textContaining('never located on the map'), findsOneWidget);
      expect(cta(tester).onTap, isNull);
      // No spot, so the delivery quote carries no delivery details (no guess).
      final deliveryQuotes =
          quotes.where((q) => q.data['fulfillmentType'] == 'delivery');
      expect(deliveryQuotes, isNotEmpty);
      for (final q in deliveryQuotes) {
        expect((q.data as Map).containsKey('deliveryDetails'), isFalse);
      }
    });

    testWidgets('an address with no coordinates at all is flagged too', (tester) async {
      answer();
      await pumpCheckout(tester, addresses: const [
        UserAddress(id: 'a3', label: 'Home', street: 'KN 5 Rd', city: 'Kigali', isDefault: true),
      ]);
      await chooseDelivery(tester);

      expect(find.textContaining('no map location'), findsOneWidget);
      expect(cta(tester).onTap, isNull);
    });
  });
}

/// A request's body, captured before the test moves on.
class RequestRecord {
  final dynamic data;
  const RequestRecord(this.data);
  static RequestRecord of(RequestOptions o) => RequestRecord(o.data);
}

GoRouter _router() => GoRouter(
      initialLocation: '/checkout',
      routes: [
        GoRoute(path: '/checkout', builder: (_, __) => const CheckoutScreen()),
        GoRoute(
          path: '/orders/:id/confirmation',
          builder: (_, state) =>
              TestRouteScreen('confirmation:${state.pathParameters['id']}'),
        ),
        GoRoute(path: '/orders', builder: (_, __) => const TestRouteScreen('orders')),
      ],
    );
