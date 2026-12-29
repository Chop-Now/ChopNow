import 'dart:async';

import 'package:chopnow/core/api/api_endpoints.dart';
import 'package:chopnow/features/orders/order_confirmation_screen.dart';
import 'package:chopnow/features/payment/mobile_money_screens.dart';
import 'package:chopnow/features/payment/payment_session.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/discovery_kit.dart';
import '../helpers/fake_dio_adapter.dart';
import '../helpers/fake_secure_storage.dart';
import '../helpers/load_fonts.dart';
import '../helpers/screen_harness.dart';

late List<RequestOptions> _calls;
FutureOr<FakeResponse?> Function(RequestOptions) _answer = (_) => null;

Iterable<RequestOptions> _to(String path) => _calls.where((c) => c.path == path);

const _depositOk = FakeResponse(200, {'success': true, 'orders': ['o1']});

Future<void> _settle(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
  await t.pump(const Duration(milliseconds: 50));
}

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await _settle(t);
}

/// Starts a session the way the sheet does, pumping so the (fake-clock) HTTP
/// answers can arrive.
Future<String?> _start(
  WidgetTester t,
  PaymentSession s, {
  String phone = '0788123456',
  MomoProvider provider = MomoProvider.mtn,
}) async {
  String? result;
  var done = false;
  s.start(phone: phone, provider: provider).then((v) {
    result = v;
    done = true;
  });
  for (var i = 0; i < 40 && !done; i++) {
    await t.pump(const Duration(milliseconds: 50));
  }
  expect(done, isTrue, reason: 'start() never finished');
  return result;
}

PaymentSession _session({
  StreamController<Map<String, dynamic>>? feed,
  Future<void> Function(PaymentSession)? placeOrder,
  String? checkoutId = 'c1',
  List<String> orderIds = const ['o1'],
  MomoProvider provider = MomoProvider.mtn,
  Duration window = const Duration(minutes: 2),
}) =>
    PaymentSession(
      total: 5200,
      provider: provider,
      checkoutId: checkoutId,
      orderIds: orderIds,
      placeOrder: placeOrder,
      statusStream: feed?.stream,
      window: window,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBrandFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    _answer = (_) => null;
    _calls = installFakeApi(extra: (o) => _answer(o));
  });
  tearDown(FakeSecureStorage.uninstall);

  // ───────────────────────── Pure helpers ─────────────────────────
  group('number rules', () {
    test('momoNumberProblem', () {
      expect(momoNumberProblem('', MomoProvider.mtn), 'Please enter your Mobile Money number.');
      expect(momoNumberProblem('123', MomoProvider.mtn), contains('Rwandan mobile'));
      expect(momoNumberProblem('0788 123 456', MomoProvider.mtn), isNull);
      expect(momoNumberProblem('788123456', MomoProvider.mtn), isNull);
      expect(momoNumberProblem('+250 79 123 4567', MomoProvider.mtn), isNull);
      expect(momoNumberProblem('0733 123 456', MomoProvider.airtel), isNull);
      expect(momoNumberProblem('0722 123 456', MomoProvider.airtel), isNull);
      expect(momoNumberProblem('0733 123 456', MomoProvider.mtn), contains('Airtel number'));
      expect(momoNumberProblem('0788 123 456', MomoProvider.airtel), contains('MTN number'));
    });

    test('nationalNumber and formatCountdown', () {
      expect(nationalNumber('0788123456'), '788 123 456');
      expect(nationalNumber('+250788123456'), '788 123 456');
      expect(nationalNumber('nonsense'), '');
      expect(nationalNumber(null), '');
      expect(formatCountdown(const Duration(seconds: 105)), '1:45');
      expect(formatCountdown(const Duration(seconds: 5)), '0:05');
      expect(formatCountdown(const Duration(seconds: -3)), '0:00');
    });
  });

  // ───────────────────────── The session ─────────────────────────
  group('PaymentSession', () {
    testWidgets('a bad number is refused before anything is sent',
        (tester) async {
      final s = _session();
      final err = await _start(tester, s, phone: '12', provider: MomoProvider.mtn);
      expect(err, contains('Rwandan mobile'));
      expect(s.phase, MomoPhase.input);
      expect(_to(AppEndpoints.paymentDeposit), isEmpty);
      s.dispose();
    });

    testWidgets('asks the provider for a prompt and starts waiting',
        (tester) async {
      _answer = (o) => o.path == AppEndpoints.paymentDeposit ? _depositOk : null;
      final s = _session();
      final err = await _start(tester, s, phone: '0788123456', provider: MomoProvider.mtn);
      expect(err, isNull);
      expect(s.phase, MomoPhase.waiting);
      expect(s.remaining, const Duration(minutes: 2));
      final body = _to(AppEndpoints.paymentDeposit).single.data as Map;
      expect(body, {'checkoutId': 'c1', 'phoneNumber': '250788123456', 'correspondent': 'MTN_MOMO_RWA'});

      await tester.pump(const Duration(seconds: 15));
      expect(formatCountdown(s.remaining), '1:45');
      s.dispose();
    });

    testWidgets('a single unpaid order is sent by orderId', (tester) async {
      _answer = (o) => o.path == AppEndpoints.paymentDeposit ? _depositOk : null;
      final s = _session(checkoutId: null)..orderId = 'o1';
      await _start(tester, s, phone: '0788123456', provider: MomoProvider.mtn);
      expect((_to(AppEndpoints.paymentDeposit).single.data as Map)['orderId'], 'o1');
      expect((_to(AppEndpoints.paymentDeposit).single.data as Map).containsKey('checkoutId'), isFalse);
      s.dispose();
    });

    testWidgets('paid: the live feed announces it', (tester) async {
      _answer = (o) => o.path == AppEndpoints.paymentDeposit ? _depositOk : null;
      final feed = StreamController<Map<String, dynamic>>.broadcast();
      final s = _session(feed: feed);
      await _start(tester, s, phone: '0788123456', provider: MomoProvider.mtn);

      feed.add({'_id': 'someone-else', 'status': 'paid'});
      await tester.pump();
      expect(s.phase, MomoPhase.waiting);
      feed.add({'_id': 'o1', 'status': 'paid'});
      await tester.pump();
      expect(s.phase, MomoPhase.paid);
      await feed.close();
      s.dispose();
    });

    testWidgets('paid: polling sees it when the feed is quiet', (tester) async {
      var polls = 0;
      _answer = (o) {
        if (o.path == AppEndpoints.paymentDeposit) return _depositOk;
        if (o.path == AppEndpoints.paymentStatus('o1')) {
          return ++polls < 3
              ? const FakeResponse(200, {'status': 'pending'})
              : const FakeResponse(200, {'status': 'completed'});
        }
        return null;
      };
      final s = _session();
      await _start(tester, s, phone: '0788123456', provider: MomoProvider.mtn);
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(seconds: 3));
      expect(s.phase, MomoPhase.waiting);
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(milliseconds: 50));
      expect(s.phase, MomoPhase.paid);
      s.dispose();
    });

    testWidgets('declined: the provider\'s reason is kept', (tester) async {
      _answer = (o) {
        if (o.path == AppEndpoints.paymentDeposit) return _depositOk;
        if (o.path == AppEndpoints.paymentStatus('o1')) {
          return const FakeResponse(200, {
            'status': 'failed',
            'failureReason': {'description': 'Insufficient funds'},
          });
        }
        return null;
      };
      final s = _session();
      await _start(tester, s, phone: '0788123456', provider: MomoProvider.mtn);
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(milliseconds: 50));
      expect(s.phase, MomoPhase.failed);
      expect(s.failure, MomoFailure.declined);
      expect(s.message, 'Insufficient funds');
      s.dispose();
    });

    testWidgets('timed out: after the window, with a last check first',
        (tester) async {
      _answer = (o) => o.path == AppEndpoints.paymentDeposit ? _depositOk : null;
      final s = _session(window: const Duration(seconds: 10));
      await _start(tester, s, phone: '0788123456', provider: MomoProvider.mtn);
      await tester.pump(const Duration(seconds: 9));
      expect(s.phase, MomoPhase.waiting);
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(milliseconds: 50));
      expect(s.phase, MomoPhase.failed);
      expect(s.failure, MomoFailure.timedOut);
      s.dispose();
    });

    testWidgets('an approval that lands in the last moment still counts',
        (tester) async {
      _answer = (o) {
        if (o.path == AppEndpoints.paymentDeposit) return _depositOk;
        // Pending for the regular polls, completed only at the final check.
        if (o.path == AppEndpoints.paymentStatus('o1')) {
          return const FakeResponse(200, {'status': 'completed'});
        }
        return null;
      };
      final s = _session(window: const Duration(seconds: 2));
      await _start(tester, s, phone: '0788123456', provider: MomoProvider.mtn);
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(milliseconds: 50));
      expect(s.phase, MomoPhase.paid);
      s.dispose();
    });

    testWidgets('cancel ends the wait', (tester) async {
      _answer = (o) => o.path == AppEndpoints.paymentDeposit ? _depositOk : null;
      final s = _session();
      await _start(tester, s, phone: '0788123456', provider: MomoProvider.mtn);
      s.cancel();
      expect(s.phase, MomoPhase.failed);
      expect(s.failure, MomoFailure.cancelled);
      // Nothing keeps ticking afterwards.
      await tester.pump(const Duration(minutes: 3));
      s.dispose();
    });

    testWidgets('a provider that does not accept it hands back a message',
        (tester) async {
      _answer = (o) => o.path == AppEndpoints.paymentDeposit
          ? const FakeResponse(200, {'success': false})
          : null;
      final s = _session();
      final err = await _start(tester, s, phone: '0788123456', provider: MomoProvider.mtn);
      expect(err, contains('did not accept this payment'));
      expect(s.phase, MomoPhase.input);
      s.dispose();
    });

    testWidgets('a server error is shown in the server\'s words',
        (tester) async {
      _answer = (o) => o.path == AppEndpoints.paymentDeposit
          ? const FakeResponse(422, {'message': 'Number is not registered for Mobile Money'})
          : null;
      final s = _session();
      final err = await _start(tester, s, phone: '0788123456', provider: MomoProvider.mtn);
      expect(err, 'Number is not registered for Mobile Money');
      expect(s.phase, MomoPhase.input);
      s.dispose();
    });

    testWidgets('the order is created once, just before the first request, '
        'and not again on a retry', (tester) async {
      var placed = 0;
      var attempt = 0;
      _answer = (o) {
        if (o.path == AppEndpoints.paymentDeposit) {
          return ++attempt == 1
              ? const FakeResponse(200, {'success': false})
              : _depositOk;
        }
        return null;
      };
      final s = _session(
        checkoutId: null,
        orderIds: const [],
        placeOrder: (sess) async {
          placed++;
          sess
            ..checkoutId = 'c9'
            ..orderIds = ['o1'];
        },
      );
      expect(placed, 0);
      await _start(tester, s, phone: '0788123456', provider: MomoProvider.mtn);
      await _start(tester, s, phone: '0788123456', provider: MomoProvider.mtn);
      expect(placed, 1);
      expect((_to(AppEndpoints.paymentDeposit).last.data as Map)['checkoutId'], 'c9');
      s.dispose();
    });

    testWidgets('an order that cannot be placed is reported and nothing is '
        'paid', (tester) async {
      final s = _session(
        checkoutId: null,
        orderIds: const [],
        placeOrder: (_) async => throw Exception('Test Meal is sold out'),
      );
      final err = await _start(tester, s, phone: '0788123456', provider: MomoProvider.mtn);
      expect(err, 'Test Meal is sold out');
      expect(_to(AppEndpoints.paymentDeposit), isEmpty);
      s.dispose();
    });
  });

  // ───────────────────────── Waiting and failure screens ─────────────────────────
  group('Check your phone', () {
    Future<PaymentSession> pumpWaiting(
      WidgetTester tester, {
      StreamController<Map<String, dynamic>>? feed,
      List<String> orderIds = const ['o1'],
      Size size = const Size(390, 900),
      double textScale = 1,
    }) async {
      _answer = (o) => o.path == AppEndpoints.paymentDeposit
          ? FakeResponse(200, {'success': true, 'orders': orderIds})
          : null;
      final s = _session(feed: feed, orderIds: orderIds);
      await _start(tester, s, phone: '0788123456', provider: MomoProvider.mtn);
      useSurface(tester, size);
      await tester.pumpWidget(hostScreen(
        initial: '/wait',
        screens: {'/wait': PaymentWaitingScreen(session: s)},
        marks: const ['/orders', '/orders/o1/confirmation'],
        textScale: textScale,
      ));
      await _settle(tester);
      return s;
    }

    testWidgets('shows the prompt, the amount and a live countdown',
        (tester) async {
      await pumpWaiting(tester);
      expect(find.text('CHECK YOUR\nPHONE.'), findsOneWidget);
      expect(find.textContaining('Mobile Money PIN'), findsOneWidget);
      expect(find.text('RWF 5,200'), findsOneWidget);
      expect(find.textContaining('remaining'), findsOneWidget);
      final before = tester.widget<Text>(find.textContaining('remaining')).data;
      await tester.pump(const Duration(seconds: 20));
      final after = tester.widget<Text>(find.textContaining('remaining')).data;
      expect(after, isNot(before));
      await tester.pump(const Duration(minutes: 3));
    });

    testWidgets('Cancel payment leads to the failure screen', (tester) async {
      await pumpWaiting(tester);
      await _tap(tester, find.text('Cancel payment'));
      expect(find.text('PAYMENT NOT COMPLETED'), findsOneWidget);
      expect(find.text('You cancelled the request.'), findsOneWidget);
      expect(find.text('Your ChopNow order is saved'), findsOneWidget);
      expect(find.text('No amount was charged to your account.'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      expect(find.text('Choose another method'), findsOneWidget);
      expect(find.text('Contact support'), findsOneWidget);
    });

    testWidgets('a timeout does not claim nothing was charged', (tester) async {
      await pumpWaiting(tester);
      await tester.pump(const Duration(minutes: 2, seconds: 5));
      await _settle(tester);
      expect(find.text('PAYMENT NOT COMPLETED'), findsOneWidget);
      expect(find.text('The request timed out.'), findsOneWidget);
      expect(find.textContaining('will update on its own'), findsOneWidget);
      expect(find.text('No amount was charged to your account.'), findsNothing);
    });

    testWidgets('Try again asks again and returns to waiting', (tester) async {
      await pumpWaiting(tester);
      await _tap(tester, find.text('Cancel payment'));
      await _tap(tester, find.text('Try again'));
      expect(_to(AppEndpoints.paymentDeposit), hasLength(2));
      expect(find.text('CHECK YOUR\nPHONE.'), findsOneWidget);
      await tester.pump(const Duration(minutes: 3));
    });

    testWidgets('Choose another method: pick Airtel, give a number, pay',
        (tester) async {
      await pumpWaiting(tester);
      await _tap(tester, find.text('Cancel payment'));
      await _tap(tester, find.text('Choose another method'));
      expect(find.text('CHOOSE HOW TO PAY'), findsOneWidget);
      await _tap(tester, find.text('Airtel Money'));
      expect(find.text('ENTER YOUR MOBILE MONEY NUMBER'), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, '0733 123 456');
      await _tap(tester, find.text('Pay RWF 5,200').last);
      await tester.pump(const Duration(seconds: 1));

      final deposit = _to(AppEndpoints.paymentDeposit).last.data as Map;
      expect(deposit['correspondent'], 'AIRTEL_RWA');
      expect(deposit['phoneNumber'], '250733123456');
      expect(find.text('CHECK YOUR\nPHONE.'), findsOneWidget);
      await tester.pump(const Duration(minutes: 3));
    });

    testWidgets('Close takes you to your orders', (tester) async {
      await pumpWaiting(tester);
      await _tap(tester, find.text('Cancel payment'));
      await _tap(tester, find.byIcon(Symbols.close));
      expect(find.text('ROUTE:/orders'), findsOneWidget);
    });

    testWidgets('paid: moves to the order confirmation', (tester) async {
      final feed = StreamController<Map<String, dynamic>>.broadcast();
      await pumpWaiting(tester, feed: feed);
      feed.add({'_id': 'o1', 'status': 'paid'});
      await _settle(tester);
      expect(find.text('ROUTE:/orders/o1/confirmation'), findsOneWidget);
      await feed.close();
    });

    testWidgets('paid for several orders: moves to the orders list',
        (tester) async {
      final feed = StreamController<Map<String, dynamic>>.broadcast();
      await pumpWaiting(tester, feed: feed, orderIds: const ['o1', 'o2']);
      feed.add({'_id': 'o2', 'status': 'paid'});
      await _settle(tester);
      expect(find.text('ROUTE:/orders'), findsOneWidget);
      await feed.close();
    });
  });

  // ───────────────────────── Order confirmation ─────────────────────────
  group('Order confirmation', () {
    Map<String, dynamic> order({
      String method = 'mobile_money',
      String fulfillment = 'pickup',
      double total = 4200,
    }) =>
        {
          '_id': 'o1',
          'orderNumber': 'CN-8492',
          'status': method == 'cash' ? 'pending_payment' : 'paid',
          'fulfillmentType': fulfillment,
          'pricing': {'total': total},
          'payment': {'paymentMethod': method},
          'pickupDetails': {'pickupCode': 'KGL482'},
          'business': {
            '_id': 'b1',
            'name': 'Brioche Bakery Kigali',
            'address': {'street': 'KG 9 Ave, Nyarutarama', 'city': 'Kigali'},
          },
          'items': [
            {
              'listing': {
                '_id': 'l1',
                'title': 'Sourdough',
                'timeWindow': {
                  'availableFrom': DateTime(2026, 11, 22, 17).toUtc().toIso8601String(),
                  'availableUntil': DateTime(2026, 11, 22, 19).toUtc().toIso8601String(),
                },
              },
              'quantity': 1,
              'price': 1800,
            },
          ],
          'deliveryDetails': {
            'address': {'street': 'KG 11 Ave, House 24', 'city': 'Kimironko, Kigali'},
            'recipientPhone': '+250788450120',
            'estimatedDeliveryTime': DateTime(2026, 11, 22, 18, 30).toUtc().toIso8601String(),
          },
        };

    Future<void> pump(
      WidgetTester tester, {
      Map<String, dynamic>? json,
      bool fail = false,
      Size size = const Size(390, 1400),
    }) async {
      _answer = (o) => o.path == AppEndpoints.orderById('o1')
          ? (fail
              ? const FakeResponse(500, {'message': 'boom'})
              : FakeResponse(200, {'order': json ?? order()}))
          : null;
      useSurface(tester, size);
      await tester.pumpWidget(hostScreen(
        initial: '/done',
        screens: {'/done': OrderConfirmationScreen(orderId: 'o1', clock: () => kNow)},
        marks: const ['/orders/o1', '/orders/o1/tracking', '/home', '/orders'],
      ));
      await _settle(tester);
    }

    testWidgets('paid pickup: payment received, code, vendor, address, window',
        (tester) async {
      await pump(tester);
      expect(find.text('PAID \u00b7 PICKUP ORDER'), findsOneWidget);
      expect(find.text('Order #CN-8492'), findsOneWidget);
      expect(find.text('PICKUP CODE'), findsOneWidget);
      expect(find.text('K'), findsOneWidget);
      expect(find.text('G'), findsOneWidget);
      expect(find.text('Brioche Bakery Kigali'), findsOneWidget);
      expect(find.text('KG 9 Ave, Nyarutarama, Kigali'), findsOneWidget);
      expect(find.textContaining('Today, '), findsOneWidget);
      expect(find.text('View order'), findsOneWidget);
      expect(find.text('Back to home'), findsOneWidget);
    });

    testWidgets('tapping the code copies it and says so', (tester) async {
      final copied = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied.add((call.arguments as Map)['text'] as String);
          }
          return null;
        },
      );
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null));
      await pump(tester);
      expect(find.text('Tap to copy'), findsOneWidget);
      expect(find.text('Copied to clipboard'), findsNothing);
      await _tap(tester, find.text('Tap to copy'));
      expect(find.text('Copied to clipboard'), findsOneWidget);
      expect(copied, ['KGL482']);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('paid delivery: order confirmed, address, time, rider call, '
        'Track order', (tester) async {
      await pump(tester, json: order(fulfillment: 'delivery'));
      expect(find.text('PAID \u00b7 DELIVERY ORDER'), findsOneWidget);
      expect(find.text('Delivery address'.toUpperCase()), findsOneWidget);
      expect(find.text('KG 11 Ave, House 24, Kimironko, Kigali'), findsOneWidget);
      expect(find.textContaining('Around '), findsOneWidget);
      expect(find.textContaining('The rider will call +250 788 450 120'), findsOneWidget);
      // No pickup code for a delivery.
      expect(find.text('PICKUP CODE'), findsNothing);
      await _tap(tester, find.text('Track order'));
      expect(find.text('ROUTE:/orders/o1/tracking'), findsOneWidget);
    });

    testWidgets("the courier's minutes are the ride, not a promise from now",
        (tester) async {
      final o = order(fulfillment: 'delivery')
        ..['courier'] = {'distanceKm': 3.9, 'estMinutes': 8};
      (o['deliveryDetails'] as Map).remove('estimatedDeliveryTime');
      await pump(tester, json: o);
      expect(find.text('About 8 min once it is sent out'), findsOneWidget);
    });

    testWidgets('pay in person: order placed with the amount to bring',
        (tester) async {
      await pump(tester, json: order(method: 'cash'));
      expect(find.text('ORDER PLACED \u00b7 PAY IN PERSON'), findsOneWidget);
      expect(find.textContaining('Please pay RWF 4,200 in cash when you collect your order.'), findsOneWidget);
      expect(find.text('PICKUP LOCATION'), findsOneWidget);
      expect(find.text('K'), findsOneWidget);
      expect(find.text('G'), findsOneWidget);
      await _tap(tester, find.text('View order'));
      expect(find.text('ROUTE:/orders/o1'), findsOneWidget);
    });

    testWidgets('Back to home goes home', (tester) async {
      await pump(tester);
      await _tap(tester, find.text('Back to home'));
      expect(find.text('ROUTE:/home'), findsOneWidget);
    });

    testWidgets('a receipt that cannot load still says the order is placed',
        (tester) async {
      await pump(tester, fail: true);
      expect(find.text('YOUR ORDER IS PLACED'), findsOneWidget);
      await _tap(tester, find.text('View my orders'));
      expect(find.text('ROUTE:/orders'), findsOneWidget);
    });

    testWidgets('leaves out rows the server did not send', (tester) async {
      final bare = order()
        ..remove('items')
        ..remove('business')
        ..['pickupDetails'] = <String, dynamic>{};
      await pump(tester, json: bare);
      expect(find.text('PICKUP CODE'), findsNothing);
      expect(find.text('PICKUP WINDOW'), findsNothing);
      expect(find.text('PAID \u00b7 PICKUP ORDER'), findsOneWidget);
    });
  });
}
