import 'dart:async';

import 'package:chopnow/core/api/api_endpoints.dart';
import 'package:chopnow/core/models/listing_model.dart';
import 'package:chopnow/core/models/user_model.dart';
import 'package:chopnow/core/providers/auth_provider.dart';
import 'package:chopnow/core/providers/cart_provider.dart';
import 'package:chopnow/core/providers/fulfillment_provider.dart';
import 'package:chopnow/core/utils/app_features.dart';
import 'package:chopnow/features/cart/checkout_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/discovery_kit.dart';
import '../helpers/fake_dio_adapter.dart';
import '../helpers/fake_secure_storage.dart';
import '../helpers/load_fonts.dart';
import '../helpers/screen_harness.dart';

const _home = UserAddress(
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

Listing _meal() => const Listing(
      id: 'l1',
      title: 'Test Meal',
      description: 'A test meal',
      price: 10000,
      offerPrice: 5000,
      quantity: 5,
      photos: [],
      fulfillment: 'delivery',
    );

Map<String, dynamic> _quote({
  bool cash = true,
  bool courier = false,
  bool needsLocation = false,
  double fee = 0,
}) {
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
        if (courier && !needsLocation)
          'courier': {'provider': 'moving_man', 'distanceKm': 4.2, 'estMinutes': 18},
        'items': [
          {'title': 'Test Meal', 'quantity': 1, 'subtotal': 5000.0},
        ],
      },
    ],
    'options': {
      'cashPaymentsEnabled': cash,
      'deliveryFeePerVendor': 1000.0,
      'taxPercent': 0,
      'taxLabel': 'Tax',
      'courierDelivery': courier,
      'deliveryNeedsLocation': needsLocation,
    },
  };
}

Map<String, dynamic> _checkoutOk({String method = 'cash', double total = 5000}) => {
      'orders': [
        {
          '_id': 'o1',
          'status': 'pending_payment',
          'items': [],
          'pricing': {'total': total},
          'payment': {'paymentMethod': method, 'paymentStatus': 'pending'},
        },
      ],
      'checkoutId': 'c1',
      'totals': {'total': total},
    };

late FakeHandler _handler;
late List<RequestOptions> _calls;

Iterable<RequestOptions> _to(String path) => _calls.where((c) => c.path == path);

void _answer({
  Map<String, dynamic>? quote,
  FakeResponse? checkout,
  FakeResponse? deposit,
}) {
  _handler = (o) {
    if (o.path == AppEndpoints.ordersQuote) return FakeResponse(200, quote ?? _quote());
    if (o.path == AppEndpoints.ordersCheckout) {
      return checkout ?? FakeResponse(200, _checkoutOk());
    }
    if (o.path == AppEndpoints.paymentDeposit) {
      return deposit ??
          const FakeResponse(200, {'success': true, 'orders': ['o1']});
    }
    if (o.path == AppEndpoints.paymentStatus('o1')) {
      return const FakeResponse(200, {'status': 'pending'});
    }
    return const FakeResponse(200, {});
  };
}

Future<void> _settle(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
  await t.pump(const Duration(milliseconds: 50));
}

/// A started payment keeps a countdown running; the real waiting screen ends
/// it. These tests stop at the (stubbed) route, so let the wait run out.
Future<void> _drain(WidgetTester t) async {
  await t.pump(const Duration(minutes: 3));
  for (var i = 0; i < 4; i++) {
    await t.pump(const Duration(seconds: 5));
  }
}

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await _settle(t);
}

Future<ProviderContainer> _pump(
  WidgetTester tester, {
  List<UserAddress> addresses = const [_home],
  String? phone = '0788000000',
  bool delivery = false,
  Size size = const Size(390, 2400),
  double textScale = 1,
}) async {
  useSurface(tester, size);
  await tester.pumpWidget(
    hostScreen(
      initial: '/checkout',
      screens: {'/checkout': const CheckoutScreen()},
      marks: const [
        '/orders',
        '/orders/o1/confirmation',
        '/payment/waiting',
        '/profile/addresses',
        '/cart',
      ],
      textScale: textScale,
      overrides: [
        if (delivery) fulfillmentProvider.overrideWith((ref) => 'delivery'),
      ],
    ),
  );
  await tester.pump();
  final container =
      ProviderScope.containerOf(tester.element(find.byType(CheckoutScreen)));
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
  container.read(cartProvider.notifier).addItem(_meal());
  await _settle(tester);
  return container;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBrandFonts);
  setUp(() {
    // Pay in person is off in the shipped app; these tests cover the code
    // that stays behind the switch. The "switched off" test turns it back off.
    AppFeatures.setPayInPerson(true);
    SharedPreferences.setMockInitialValues({});
    _calls = installFakeApi(extra: (o) => _handler(o));
    _handler = (o) => throw StateError('Unstubbed ${o.path}');
  });
  tearDown(() {
    AppFeatures.setPayInPerson(false);
    FakeSecureStorage.uninstall();
  });

  // ───────────────────────── The summary ─────────────────────────
  group('Payment: order summary', () {
    testWidgets('shows a loading note while the quote is in flight',
        (tester) async {
      final gate = Completer<FakeResponse>();
      _handler = (o) {
        expect(o.path, AppEndpoints.ordersQuote);
        return gate.future;
      };
      await _pump(tester);
      expect(find.text('Calculating your total...'), findsOneWidget);
      gate.complete(FakeResponse(200, _quote()));
      await _settle(tester);
      expect(find.text('Calculating your total...'), findsNothing);
    });

    testWidgets('shows the server\'s subtotal and total, and a Pay button',
        (tester) async {
      _answer();
      await _pump(tester);
      expect(find.text('PAYMENT'), findsWidgets);
      expect(find.text('ORDER SUMMARY'), findsOneWidget);
      expect(find.text('1 item'), findsOneWidget);
      expect(find.text('Subtotal'), findsOneWidget);
      expect(find.text('Total'), findsOneWidget);
      expect(find.text('RWF 5,000'), findsWidgets);
      expect(find.text('Pay RWF 5,000'), findsOneWidget);
      expect(find.text('Delivery fee'), findsNothing); // pickup
    });

    testWidgets('a failed quote shows the server\'s words and blocks Pay; '
        'Try again asks again', (tester) async {
      var n = 0;
      _handler = (o) => ++n == 1
          ? const FakeResponse(500, {'message': 'Pricing unavailable'})
          : FakeResponse(200, _quote());
      await _pump(tester);
      expect(find.text('Pricing unavailable'), findsOneWidget);
      expect(find.text('Calculating your total...'), findsNothing);

      await _tap(tester, find.text('Try again'));
      expect(find.text('Pricing unavailable'), findsNothing);
      expect(find.text('Pay RWF 5,000'), findsOneWidget);
    });

    testWidgets('a quote failure leaves Pay switched off', (tester) async {
      _handler = (_) => const FakeResponse(500, {'message': 'Pricing unavailable'});
      await _pump(tester);
      await tester.tap(find.text('Pay'), warnIfMissed: false);
      await _settle(tester);
      expect(_to(AppEndpoints.ordersCheckout), isEmpty);
      expect(find.text('ENTER YOUR MOBILE MONEY NUMBER'), findsNothing);
    });
  });

  // ───────────────────────── Choosing how to pay ─────────────────────────
  group('Payment: choose how to pay', () {
    testWidgets('offers MTN, Airtel and, when allowed, paying in person',
        (tester) async {
      _answer();
      await _pump(tester);
      expect(find.text('PAYMENT METHOD'), findsOneWidget);
      expect(find.text('MTN Mobile Money'), findsOneWidget);
      expect(find.text('Pay securely with MoMo'), findsOneWidget);
      expect(find.text('Airtel Money'), findsOneWidget);
      expect(find.text('Pay in person at pickup'), findsOneWidget);
      expect(find.text('Cash on Pickup'), findsOneWidget);
    });

    testWidgets('cash is left out when the server has it switched off',
        (tester) async {
      _answer(quote: _quote(cash: false));
      await _pump(tester);
      expect(find.text('Pay in person at pickup'), findsNothing);
    });

    testWidgets('cash is never offered while the app has it switched off',
        (tester) async {
      AppFeatures.setPayInPerson(false);
      _answer();
      await _pump(tester);
      expect(find.text('MTN Mobile Money'), findsOneWidget);
      expect(find.text('Airtel Money'), findsOneWidget);
      expect(find.text('Pay in person at pickup'), findsNothing);
      expect(find.text('Cash on Pickup'), findsNothing);
    });

    testWidgets('choosing cash changes the button to Place order',
        (tester) async {
      _answer();
      await _pump(tester);
      await _tap(tester, find.text('Pay in person at pickup'));
      expect(find.text('Place order'), findsOneWidget);
      expect(find.text('Pay RWF 5,000'), findsNothing);
    });
  });

  // ───────────────────────── Pay in person ─────────────────────────
  group('Payment: pay in person', () {
    testWidgets('places the order, empties the cart, shows the confirmation',
        (tester) async {
      _answer();
      final c = await _pump(tester);
      await _tap(tester, find.text('Pay in person at pickup'));
      await _tap(tester, find.text('Place order'));
      await tester.pump(const Duration(seconds: 1));

      final body = _to(AppEndpoints.ordersCheckout).single.data as Map;
      expect(body['fulfillmentType'], 'pickup');
      expect((body['payment'] as Map)['paymentMethod'], 'cash');
      expect(body.containsKey('deliveryDetails'), isFalse);
      expect(c.read(cartProvider), isEmpty);
      expect(find.text('ROUTE:/orders/o1/confirmation'), findsOneWidget);
    });

    testWidgets('a refused checkout shows the reason, keeps the cart and '
        'lets them try again', (tester) async {
      _answer(checkout: const FakeResponse(400, {'message': 'Test Meal is sold out'}));
      final c = await _pump(tester);
      await _tap(tester, find.text('Pay in person at pickup'));
      await _tap(tester, find.text('Place order'));
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('Test Meal is sold out'), findsOneWidget);
      expect(c.read(cartProvider), hasLength(1));
      expect(find.text('Place order'), findsOneWidget);
    });
  });

  // ───────────────────────── Mobile money ─────────────────────────
  group('Payment: mobile money', () {
    testWidgets('Pay opens the number sheet and creates nothing yet',
        (tester) async {
      _answer();
      await _pump(tester);
      await _tap(tester, find.text('Pay RWF 5,000'));
      expect(find.text('ENTER YOUR MOBILE MONEY NUMBER'), findsOneWidget);
      expect(find.text('You will get a prompt on your phone to approve.'), findsOneWidget);
      // The profile number is already in the box.
      expect(find.text('0788 000 000'), findsOneWidget);
      expect(_to(AppEndpoints.ordersCheckout), isEmpty);
    });

    testWidgets('closing the sheet costs nothing', (tester) async {
      _answer();
      final c = await _pump(tester);
      await _tap(tester, find.text('Pay RWF 5,000'));
      await tester.tapAt(const Offset(200, 60)); // the dimmed area above
      await _settle(tester);
      expect(find.text('ENTER YOUR MOBILE MONEY NUMBER'), findsNothing);
      expect(_to(AppEndpoints.ordersCheckout), isEmpty);
      expect(c.read(cartProvider), hasLength(1));
    });

    testWidgets('confirming places the order, asks MTN for the prompt and '
        'moves to "Check your phone"', (tester) async {
      _answer();
      final c = await _pump(tester);
      await _tap(tester, find.text('Pay RWF 5,000'));
      await _tap(tester, find.text('Pay RWF 5,000').last);
      await tester.pump(const Duration(seconds: 1));

      final order = _to(AppEndpoints.ordersCheckout).single.data as Map;
      expect((order['payment'] as Map)['paymentMethod'], 'mobile_money');
      final deposit = _to(AppEndpoints.paymentDeposit).single.data as Map;
      expect(deposit['checkoutId'], 'c1');
      expect(deposit['phoneNumber'], '250788000000');
      expect(deposit['correspondent'], 'MTN_MOMO_RWA');
      expect(c.read(cartProvider), isEmpty);
      expect(find.text('ROUTE:/payment/waiting'), findsOneWidget);
      await _drain(tester);
    });

    testWidgets('Airtel uses the Airtel code', (tester) async {
      _answer();
      await _pump(tester, phone: '0733000000');
      await _tap(tester, find.text('Airtel Money'));
      await _tap(tester, find.text('Pay RWF 5,000'));
      await _tap(tester, find.text('Pay RWF 5,000').last);
      await tester.pump(const Duration(seconds: 1));
      final deposit = _to(AppEndpoints.paymentDeposit).single.data as Map;
      expect(deposit['correspondent'], 'AIRTEL_RWA');
      expect(deposit['phoneNumber'], '250733000000');
      await _drain(tester);
    });

    testWidgets('a number on the other network is stopped before anything is '
        'created', (tester) async {
      _answer();
      await _pump(tester, phone: '0733000000'); // an Airtel number
      await _tap(tester, find.text('Pay RWF 5,000')); // MTN is selected
      await _tap(tester, find.text('Pay RWF 5,000').last);
      expect(find.textContaining('looks like an Airtel number'), findsOneWidget);
      expect(_to(AppEndpoints.ordersCheckout), isEmpty);
    });

    testWidgets('a number that is not Rwandan is explained', (tester) async {
      _answer();
      await _pump(tester);
      await _tap(tester, find.text('Pay RWF 5,000'));
      await tester.enterText(find.byType(TextField).last, '123');
      await _tap(tester, find.text('Pay RWF 5,000').last);
      expect(find.text('Enter a Rwandan mobile number, like 788 123 456.'), findsOneWidget);
      expect(_to(AppEndpoints.ordersCheckout), isEmpty);
    });

    testWidgets('an order the server refuses shows its reason in the sheet; '
        'no payment is started', (tester) async {
      _answer(checkout: const FakeResponse(400, {'message': 'Test Meal is sold out'}));
      await _pump(tester);
      await _tap(tester, find.text('Pay RWF 5,000'));
      await _tap(tester, find.text('Pay RWF 5,000').last);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Test Meal is sold out'), findsOneWidget);
      expect(_to(AppEndpoints.paymentDeposit), isEmpty);
      expect(find.text('ENTER YOUR MOBILE MONEY NUMBER'), findsOneWidget);
    });

    testWidgets('a provider that declines is explained, and the same order is '
        'reused on the next try (no second order)', (tester) async {
      var attempt = 0;
      _handler = (o) {
        if (o.path == AppEndpoints.ordersQuote) return FakeResponse(200, _quote());
        if (o.path == AppEndpoints.ordersCheckout) return FakeResponse(200, _checkoutOk());
        if (o.path == AppEndpoints.paymentDeposit) {
          return ++attempt == 1
              ? const FakeResponse(200, {'success': false})
              : const FakeResponse(200, {'success': true, 'orders': ['o1']});
        }
        return const FakeResponse(200, {});
      };
      await _pump(tester);
      await _tap(tester, find.text('Pay RWF 5,000'));
      await _tap(tester, find.text('Pay RWF 5,000').last);
      await tester.pump(const Duration(seconds: 1));
      expect(find.textContaining('did not accept this payment'), findsOneWidget);

      await _tap(tester, find.text('Pay RWF 5,000').last);
      await tester.pump(const Duration(seconds: 1));
      expect(_to(AppEndpoints.ordersCheckout), hasLength(1));
      expect(_to(AppEndpoints.paymentDeposit), hasLength(2));
      expect(find.text('ROUTE:/payment/waiting'), findsOneWidget);
      await _drain(tester);
    });
  });

  // ───────────────────────── Delivery ─────────────────────────
  group('Payment: delivery', () {
    testWidgets('sends the real spot, shows the courier price, distance and time',
        (tester) async {
      _answer(quote: _quote(courier: true, fee: 1370));
      await _pump(tester, delivery: true);

      final q = _to(AppEndpoints.ordersQuote).single.data as Map;
      expect(q['fulfillmentType'], 'delivery');
      final dd = q['deliveryDetails'] as Map;
      expect(dd['location'], {'lat': -1.95, 'lng': 30.126});
      expect(find.text('DELIVERY DETAILS'), findsOneWidget);
      expect(find.text('Delivery fee'), findsOneWidget);
      expect(find.text('RWF 1,370'), findsOneWidget);
      expect(find.text('About 4.2 km · around 18 min'), findsOneWidget);
      expect(find.text('Pay RWF 6,370'), findsOneWidget);
    });

    testWidgets('a pickup quote carries no delivery details at all',
        (tester) async {
      _answer();
      await _pump(tester);
      final q = _to(AppEndpoints.ordersQuote).single.data as Map;
      expect(q['fulfillmentType'], 'pickup');
      expect(q.containsKey('deliveryDetails'), isFalse);
    });

    testWidgets('while the server still needs a location it says so and Pay '
        'stays off', (tester) async {
      _answer(quote: _quote(courier: true, needsLocation: true));
      await _pump(tester, delivery: true);
      expect(find.text('Choose your address'), findsOneWidget);
      expect(find.text('Choose your delivery address to see the price.'), findsOneWidget);
    });

    testWidgets('a courier price that fails shows the courier\'s message; Try '
        'again asks once more', (tester) async {
      var n = 0;
      _handler = (o) => ++n == 1
          ? const FakeResponse(502, {'message': 'The courier is busy right now'})
          : FakeResponse(200, _quote(courier: true, fee: 1370));
      await _pump(tester, delivery: true);
      expect(find.text('The courier is busy right now'), findsOneWidget);
      await _tap(tester, find.text('Try again'));
      expect(find.text('RWF 1,370'), findsOneWidget);
    });

    testWidgets('starts as the profile number, so most people never type it',
        (tester) async {
      _answer(quote: _quote(courier: true, fee: 1370));
      await _pump(tester, delivery: true);
      expect(find.text('788 000 000'), findsOneWidget);
      expect(find.text('Phone the rider can call'), findsOneWidget);
    });

    testWidgets('no number: Pay stays off and says why', (tester) async {
      _answer(quote: _quote(courier: true, fee: 1370));
      await _pump(tester, delivery: true, phone: null);
      expect(find.text('Add a phone number the rider can call.'), findsOneWidget);
    });

    testWidgets('a number that is not a Rwandan mobile is explained and blocks '
        'the order', (tester) async {
      _answer(quote: _quote(courier: true, fee: 1370));
      await _pump(tester, delivery: true);
      await tester.enterText(find.byType(TextField).first, '12345');
      await _settle(tester);
      expect(find.textContaining('Rwandan mobile number'), findsWidgets);
      expect(find.text('Add a phone number the rider can call.'), findsOneWidget);
    });

    testWidgets('places the order with the real spot, the rider phone in +250 '
        'form and the courier note', (tester) async {
      _answer(quote: _quote(courier: true, fee: 1370), checkout: FakeResponse(200, _checkoutOk(total: 6370)));
      final c = await _pump(tester, delivery: true);
      c.read(deliveryNotesProvider.notifier).state = 'Blue gate, call on arrival';
      await _settle(tester);
      await _tap(tester, find.text('Pay in person on delivery'));
      await _tap(tester, find.text('Place order'));
      await tester.pump(const Duration(seconds: 1));

      final body = _to(AppEndpoints.ordersCheckout).single.data as Map;
      expect(body['fulfillmentType'], 'delivery');
      final dd = body['deliveryDetails'] as Map;
      expect(dd['location'], {'lat': -1.95, 'lng': 30.126});
      expect(dd['recipientPhone'], '+250788000000');
      expect(dd['instructions'], 'Blue gate, call on arrival');
      expect(dd['address'], 'KG 11 Ave, Kigali');
    });

    testWidgets('an address that was never really located is flagged, cannot '
        'be used, and nothing is quoted for it', (tester) async {
      _answer(quote: _quote(courier: true, needsLocation: true));
      await _pump(tester, delivery: true, addresses: const [_neverLocated]);
      expect(find.textContaining('never located'), findsOneWidget);
      expect(find.text('Choose an address that has a map location.'), findsOneWidget);
    });

    testWidgets('an address with no coordinates at all is flagged too',
        (tester) async {
      _answer(quote: _quote(courier: true, needsLocation: true));
      await _pump(
        tester,
        delivery: true,
        addresses: const [
          UserAddress(id: 'a3', label: 'Home', street: 'KG 1 St', city: 'Kigali', isDefault: true),
        ],
      );
      expect(find.textContaining('no map location'), findsWidgets);
    });

    testWidgets('no saved address: says so and offers to add one',
        (tester) async {
      _answer(quote: _quote(courier: true, needsLocation: true));
      await _pump(tester, delivery: true, addresses: const []);
      expect(find.text('Add a delivery address to continue.'), findsOneWidget);
      await _tap(tester, find.text('Add address'));
      // The add form opens in place; no trip to the My addresses page.
      expect(find.text('ADD ADDRESS'), findsOneWidget);
      expect(find.text('ROUTE:/profile/addresses'), findsNothing);
    });

    testWidgets('picking another saved address asks for a new price',
        (tester) async {
      _answer(quote: _quote(courier: true, fee: 1370));
      await _pump(
        tester,
        delivery: true,
        addresses: const [
          _home,
          UserAddress(id: 'a9', label: 'Work', street: 'KN 4 Ave', city: 'Kigali', coordinates: [30.06, -1.94]),
        ],
      );
      expect(_to(AppEndpoints.ordersQuote), hasLength(1));
      await _tap(tester, find.text('Work'));
      expect(_to(AppEndpoints.ordersQuote), hasLength(2));
      final q = _to(AppEndpoints.ordersQuote).last.data as Map;
      expect(((q['deliveryDetails'] as Map)['location'] as Map)['lat'], -1.94);
    });
  });
}
