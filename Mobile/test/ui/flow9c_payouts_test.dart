import 'dart:async';

import 'package:chopnow/core/api/api_endpoints.dart';
import 'package:chopnow/core/providers/vendor_provider.dart';
import 'package:chopnow/features/business/payouts/vendor_payouts_screen.dart';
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

late Map<String, dynamic> _shop;
late Map<String, dynamic> _payouts;
FutureOr<FakeResponse?> Function(RequestOptions)? _override;
late List<RequestOptions> _calls;
late Nav _nav;
final _shared = <({String csv, String subject})>[];

Map<String, dynamic> shopJson({Map<String, dynamic>? payoutInfo}) => {
      '_id': 'b1',
      'name': 'Brioche Artisan Bakery',
      'type': 'bakery',
      'status': 'active',
      'address': {'street': 'KG 9 Ave, Nyarutarama'},
      'verification': {'status': 'approved'},
      if (payoutInfo != null) 'payoutInfo': payoutInfo,
    };

const _momo = {
  'preferredMethod': 'mobile',
  'mobileProvider': 'MTN',
  'mobilePhone': '+250788345678',
  'mobileAccountName': 'Brioche Artisan Bakery Ltd',
};

Map<String, dynamic> payoutsJson({
  num available = 68400,
  num pending = 14200,
  num held = 0,
  String? next,
  List<Map<String, dynamic>>? payouts,
  List<Map<String, dynamic>>? releases,
}) =>
    {
      'balance': available + held,
      'availableBalance': available,
      'heldAmount': held,
      'pendingAmount': pending,
      'minimumWithdrawal': 5000,
      'holdDays': 3,
      'intervalDays': 7,
      if (next != null) 'nextRequestAt': next,
      'releases': releases ?? const [],
      'payouts': payouts ??
          [
            {'_id': 'p1', 'status': 'completed', 'amount': 54200, 'createdAt': '2026-10-14T10:00:00Z'},
            {'_id': 'p2', 'status': 'requested', 'amount': 14200, 'createdAt': '2026-10-02T10:00:00Z'},
            {'_id': 'p3', 'status': 'failed', 'amount': 45000, 'createdAt': '2026-09-25T10:00:00Z', 'failureReason': 'Wallet not found'},
          ],
    };

Iterable<RequestOptions> _sent(String method, String path) => _calls.where((c) => c.method == method && c.path == path);

DateTime clock() => kNow;

Future<ProviderContainer> open(WidgetTester t, {Size size = const Size(390, 3200)}) async {
  final c = await pumpOrderScreen(
    t,
    const VendorPayoutsScreen(clock: clock),
    _nav,
    size: size,
    extraMarks: const ['/notifications', '/business/more'],
    overrides: [
      statementSharerProvider.overrideWithValue((csv, subject) async => _shared.add((csv: csv, subject: subject))),
    ],
  );
  await settle(t);
  await t.pump(const Duration(milliseconds: 600));
  return c;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBrandFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    _shop = shopJson(payoutInfo: _momo);
    _payouts = payoutsJson();
    _override = null;
    _nav = Nav();
    _shared.clear();
    _calls = installFakeApi(extra: (o) async {
      final custom = await _override?.call(o);
      if (custom != null) return custom;
      if (o.method == 'GET' && o.path == AppEndpoints.myBusinesses) return FakeResponse(200, {'businesses': [_shop]});
      if (o.method == 'GET' && o.path == AppEndpoints.payoutsMe) return FakeResponse(200, _payouts);
      if (o.method == 'GET' && o.path == AppEndpoints.payoutsLedger) {
        return const FakeResponse(200, {
          'entries': [
            {'createdAt': '2026-10-14T10:00:00Z', 'description': 'Order earning', 'amount': 3240, 'balanceAfter': 3240, 'order': {'orderNumber': 'CN-8501'}},
          ]
        });
      }
      if (o.method == 'POST' && o.path == AppEndpoints.payoutsRequest) return const FakeResponse(201, {'message': 'ok'});
      if (o.method == 'POST' && o.path == AppEndpoints.requestSensitiveChangeOtp) return const FakeResponse(200, {'message': 'sent'});
      if (o.method == 'POST' && o.path == AppEndpoints.verifySensitiveChangeOtp) return const FakeResponse(200, {'message': 'ok'});
      if (o.method == 'PUT' && o.path == AppEndpoints.businessById('b1')) return const FakeResponse(200, {'ok': true});
      return null;
    });
  });
  tearDown(FakeSecureStorage.uninstall);

  group('the balance', () {
    testWidgets('shows what is available, pending and held, with the rules', (t) async {
      _payouts = payoutsJson(held: 9000, releases: [
        {'amount': 9000, 'availableAt': '2026-11-28T10:00:00Z'}
      ]);
      await open(t);
      expect(find.text('Payouts'), findsOneWidget);
      expect(find.text('AVAILABLE FOR PAYOUT'), findsOneWidget);
      expect(find.text('68,400'), findsOneWidget);
      expect(find.text('Pending: 14,200 RWF'), findsOneWidget);
      expect(find.text('On hold: 9,000 RWF'), findsOneWidget);
      expect(find.textContaining('Minimum payout 5,000 RWF'), findsOneWidget);
      expect(find.textContaining('Next release: 9,000 RWF on 28 Nov 2026'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('nothing available: the button is off and says why', (t) async {
      _payouts = payoutsJson(available: 0, pending: 0, payouts: const []);
      await open(t);
      expect(find.text('There is nothing available to pay out yet.'), findsOneWidget);
      await t.tap(find.text('Request payout'));
      await settle(t);
      expect(find.text('Request a payout'), findsNothing);
      await closeOrderSocket(t);
    });

    testWidgets('a request made this week blocks the next one and says when', (t) async {
      _payouts = payoutsJson(next: kNow.add(const Duration(days: 3)).toUtc().toIso8601String());
      await open(t);
      expect(find.text('You can request your next payout in 3 days.'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('a failed load offers Try again', (t) async {
      var fail = true;
      _override = (o) async => (fail && o.path == AppEndpoints.payoutsMe) ? const FakeResponse(500, {'message': 'down'}) : null;
      await open(t);
      expect(find.text("We couldn't load your payouts"), findsOneWidget);
      fail = false;
      await tapIt(t, find.text('Try again'));
      expect(find.text('68,400'), findsOneWidget);
      await closeOrderSocket(t);
    });
  });

  group('history', () {
    testWidgets('lists each payout with its status; a failed one says why', (t) async {
      await open(t);
      expect(find.text('Disbursement History'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(find.text('54,200 RWF'), findsOneWidget);
      expect(find.text('Paid'), findsOneWidget);
      expect(find.text('Pending'), findsOneWidget);
      expect(find.text('Failed'), findsOneWidget);
      expect(find.text('Wallet not found'), findsOneWidget);
      expect(find.text('14 Oct 2026'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('no payouts yet', (t) async {
      _payouts = payoutsJson(payouts: const []);
      await open(t);
      expect(find.textContaining('No payouts yet'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('Download statement shares the balance history as CSV', (t) async {
      await open(t);
      await tapIt(t, find.text('Download statement'));
      expect(_shared, hasLength(1));
      expect(_shared.single.subject, 'ChopNow payout statement');
      expect(_shared.single.csv, contains('ChopNow statement for Brioche Artisan Bakery'));
      expect(_shared.single.csv, contains('CN-8501'));
      await closeOrderSocket(t);
    });

    testWidgets('an empty history is said, not shared', (t) async {
      _override = (o) async => o.path == AppEndpoints.payoutsLedger ? const FakeResponse(200, {'entries': []}) : null;
      await open(t);
      await tapIt(t, find.text('Download statement'));
      expect(_shared, isEmpty);
      expect(find.text('Nothing to put in a statement yet.'), findsOneWidget);
      await closeOrderSocket(t);
    });
  });

  group('requesting a payout', () {
    testWidgets('a good amount is sent with the saved method, and the list refreshes', (t) async {
      await open(t);
      await tapIt(t, find.text('Request payout'));
      expect(find.text('Request a payout'), findsOneWidget);
      expect(find.text('Available now: 68,400 RWF'), findsOneWidget);
      expect(find.text('Mobile Money (MTN MoMo)'), findsWidgets);
      await t.enterText(find.byType(TextField).last, '20000');
      await settle(t);
      await tapIt(t, find.text('Request 20,000 RWF'));
      final body = _sent('POST', AppEndpoints.payoutsRequest).single.data as Map;
      expect(body['amount'], 20000);
      expect(body['method'], 'mobile');
      expect(find.text('Payout requested. We will let you know when it is paid.'), findsOneWidget);
      expect(_sent('GET', AppEndpoints.payoutsMe).length, greaterThan(1), reason: 'the screen reloads after a request');
      await closeOrderSocket(t);
    });

    testWidgets('too little, too much and nothing are refused before anything is sent', (t) async {
      await open(t);
      await tapIt(t, find.text('Request payout'));
      await t.enterText(find.byType(TextField).last, '1000');
      await settle(t);
      expect(find.text('The minimum payout is 5,000 RWF.'), findsOneWidget);
      await t.enterText(find.byType(TextField).last, '90000');
      await settle(t);
      expect(find.text('You can request up to 68,400 RWF now.'), findsOneWidget);
      await tapIt(t, find.text('Request 90,000 RWF'));
      expect(_sent('POST', AppEndpoints.payoutsRequest), isEmpty);
      await closeOrderSocket(t);
    });

    testWidgets('"Request everything available" fills the amount', (t) async {
      await open(t);
      await tapIt(t, find.text('Request payout'));
      await tapIt(t, find.text('Request everything available'));
      expect(find.text('Request 68,400 RWF'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets("the server's refusal is shown and the sheet stays", (t) async {
      _override = (o) async => o.method == 'POST' && o.path == AppEndpoints.payoutsRequest
          ? const FakeResponse(400, {'message': 'You can only request one payout every 7 days'})
          : null;
      await open(t);
      await tapIt(t, find.text('Request payout'));
      await t.enterText(find.byType(TextField).last, '20000');
      await settle(t);
      await tapIt(t, find.text('Request 20,000 RWF'));
      expect(find.text('You can only request one payout every 7 days'), findsOneWidget);
      expect(find.text('Request a payout'), findsOneWidget);
      await closeOrderSocket(t);
    });
  });

  group('the payout method', () {
    testWidgets('shows the saved destination', (t) async {
      await open(t);
      expect(find.text('Default Payout Destination'), findsOneWidget);
      expect(find.text('Mobile Money (MTN MoMo)'), findsOneWidget);
      expect(find.text('Brioche Artisan Bakery Ltd • +250788345678'), findsOneWidget);
      expect(find.text('Active'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('with none saved, requesting is off and Add payout method is offered', (t) async {
      _shop = shopJson();
      await open(t);
      expect(find.text('Not set up yet'), findsOneWidget);
      expect(find.text('Add payout method'), findsOneWidget);
      expect(find.text('Add your payout details first.'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('step 1: asking to save emails a code and does not save yet', (t) async {
      await open(t);
      await tapIt(t, find.text('Change method'));
      expect(find.text('Payout method'), findsOneWidget);
      await tapIt(t, find.text('Send me a code'));
      final req = _sent('POST', AppEndpoints.requestSensitiveChangeOtp).single;
      expect(req.data, {'changeType': 'payout settings'});
      expect(_sent('PUT', AppEndpoints.businessById('b1')), isEmpty);
      expect(find.text('Save payout method'), findsOneWidget);
      expect(find.text('We emailed you a 6-digit code. Enter it to save.'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('step 2: the code is verified first, then the details are saved, keeping the other method', (t) async {
      _shop = shopJson(payoutInfo: {..._momo, 'bankName': 'Bank of Kigali', 'accountNumber': '0011223344', 'accountHolder': 'Brioche'});
      await open(t);
      await tapIt(t, find.text('Change method'));
      await tapIt(t, find.text('Airtel Money'));
      await tapIt(t, find.text('Send me a code'));
      await t.enterText(find.byType(TextField).last, '123456');
      await settle(t);
      await tapIt(t, find.text('Save payout method'));

      final order = _calls.map((c) => '${c.method} ${c.path}').toList();
      final verifyAt = order.indexOf('POST ${AppEndpoints.verifySensitiveChangeOtp}');
      final saveAt = order.indexOf('PUT ${AppEndpoints.businessById('b1')}');
      expect(verifyAt, greaterThanOrEqualTo(0));
      expect(saveAt, greaterThan(verifyAt), reason: 'the code must be verified before saving');
      expect(_sent('POST', AppEndpoints.verifySensitiveChangeOtp).single.data, {'otp': '123456'});
      final info = (_sent('PUT', AppEndpoints.businessById('b1')).single.data as Map)['payoutInfo'] as Map;
      expect(info['preferredMethod'], 'mobile');
      expect(info['mobileProvider'], 'Airtel');
      expect(info['mobilePhone'], '+250788345678');
      expect(info['bankName'], 'Bank of Kigali', reason: 'the other method is kept');
      expect(find.text('Payout details updated'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('a code that is not 6 digits is refused without calling the server', (t) async {
      await open(t);
      await tapIt(t, find.text('Change method'));
      await tapIt(t, find.text('Send me a code'));
      _calls.clear();
      await t.enterText(find.byType(TextField).last, '123');
      await settle(t);
      await tapIt(t, find.text('Save payout method'));
      expect(find.text('Enter the 6-digit code from your email.'), findsOneWidget);
      expect(_calls, isEmpty);
      await closeOrderSocket(t);
    });

    testWidgets("a wrong or expired code shows the server's message and saves nothing", (t) async {
      _override = (o) async => o.path == AppEndpoints.verifySensitiveChangeOtp ? const FakeResponse(400, {'message': 'Invalid or expired code'}) : null;
      await open(t);
      await tapIt(t, find.text('Change method'));
      await tapIt(t, find.text('Send me a code'));
      await t.enterText(find.byType(TextField).last, '123456');
      await settle(t);
      await tapIt(t, find.text('Save payout method'));
      expect(find.text('Invalid or expired code'), findsOneWidget);
      expect(_sent('PUT', AppEndpoints.businessById('b1')), isEmpty);
      await closeOrderSocket(t);
    });

    testWidgets('a bad mobile number or a missing name stops it before a code is sent', (t) async {
      _shop = shopJson();
      await open(t);
      await tapIt(t, find.text('Add payout method'));
      await t.enterText(find.byType(TextField).first, '123');
      await settle(t);
      await tapIt(t, find.text('Send me a code'));
      expect(find.text('Enter a Rwandan mobile number, like 788 123 456.'), findsOneWidget);
      expect(find.text('Enter the name the number is registered in.'), findsOneWidget);
      expect(_sent('POST', AppEndpoints.requestSensitiveChangeOtp), isEmpty);
      await closeOrderSocket(t);
    });

    testWidgets('a bank account is saved with its details', (t) async {
      _shop = shopJson();
      await open(t);
      await tapIt(t, find.text('Add payout method'));
      await tapIt(t, find.text('Bank'));
      final fields = find.byType(TextField);
      await t.enterText(fields.at(0), 'Bank of Kigali');
      await t.enterText(fields.at(1), 'Brioche Ltd');
      await t.enterText(fields.at(2), '0011223344');
      await settle(t);
      await tapIt(t, find.text('Send me a code'));
      await t.enterText(find.byType(TextField).last, '654321');
      await settle(t);
      await tapIt(t, find.text('Save payout method'));
      final info = (_sent('PUT', AppEndpoints.businessById('b1')).single.data as Map)['payoutInfo'] as Map;
      expect(info['preferredMethod'], 'bank');
      expect(info['bankName'], 'Bank of Kigali');
      expect(info['accountHolder'], 'Brioche Ltd');
      expect(info['accountNumber'], '0011223344');
      await closeOrderSocket(t);
    });
  });
}
