import 'package:dio/dio.dart' show RequestOptions;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chopnow/core/api/api_client.dart';
import 'package:chopnow/core/api/api_endpoints.dart';
import 'package:chopnow/features/business/payouts_screen.dart';

import 'helpers/fake_dio_adapter.dart';
import 'helpers/fake_firebase.dart';
import 'helpers/fake_secure_storage.dart';

/// Changing where a shop's money is paid needs a code emailed to the owner
/// (the server answers 403 PAYOUT_CHANGE_NEEDS_CODE without it). The app does
/// the same two steps as the website: ask for the code, then save with it.

Future<void> settle(WidgetTester tester, {int steps = 10}) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeHandler handler;
  late List<({String method, String path, dynamic data})> calls;
  late FakeResponse Function(RequestOptions) otherRoutes;

  setUp(() async {
    installFakeFirebase();
    FakeSecureStorage.install();
    SharedPreferences.setMockInitialValues({});
    calls = [];
    otherRoutes = (_) => const FakeResponse(200, {'ok': true});
    ApiClient.instance.httpClientAdapter =
        FakeHttpClientAdapter((options) => handler(options));
    handler = (RequestOptions o) {
      calls.add((method: o.method, path: o.path, data: o.data));
      if (o.method == 'GET' && o.path == AppEndpoints.myBusinesses) {
        return const FakeResponse(200, {
          'businesses': [
            {
              '_id': 'b1',
              'name': 'Kigali Bakery',
              'stats': {'balance': 12000},
              'payoutInfo': {
                'preferredMethod': 'mobile',
                'mobileProvider': 'MTN',
                'mobileAccountName': 'Kigali Bakery Ltd',
                'mobilePhone': '0788000000',
              },
            }
          ],
        });
      }
      if (o.method == 'GET' && o.path == AppEndpoints.payoutsMe) {
        return const FakeResponse(200, {'payouts': []});
      }
      return otherRoutes(o);
    };
  });

  tearDown(() async {
    FakeSecureStorage.uninstall();
    try {
      await TestWidgetsFlutterBinding.instance.setSurfaceSize(null);
    } catch (_) {}
  });

  Future<void> pumpScreen(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 2200));
    await tester.pumpWidget(const ProviderScope(
      child: MaterialApp(home: PayoutsScreen()),
    ));
    await settle(tester);
    await tester.tap(find.text('Edit'));
    await settle(tester, steps: 3);
  }

  testWidgets('step 1: Save asks for an emailed code and does not save yet', (tester) async {
    await pumpScreen(tester);

    expect(find.text('Email me a code to save'), findsOneWidget);
    await tester.tap(find.text('Email me a code to save'));
    await settle(tester);

    final request = calls.singleWhere((c) => c.path == AppEndpoints.requestSensitiveChangeOtp);
    expect(request.method, 'POST');
    expect(request.data, {'changeType': 'payout settings'});
    // Nothing is saved until the code is confirmed.
    expect(calls.where((c) => c.method == 'PUT'), isEmpty);
    expect(find.text('Confirm & Save'), findsOneWidget);
    expect(find.textContaining('We emailed you a 6-digit code'), findsOneWidget);
  });

  testWidgets('step 2: a confirmed code is verified first, then the details are saved',
      (tester) async {
    await pumpScreen(tester);
    await tester.tap(find.text('Email me a code to save'));
    await settle(tester);

    await tester.enterText(find.byType(TextField).last, '123456');
    await tester.tap(find.text('Confirm & Save'));
    await settle(tester);

    final order = calls.map((c) => '${c.method} ${c.path}').toList();
    final verifyAt = order.indexOf('POST ${AppEndpoints.verifySensitiveChangeOtp}');
    final saveAt = order.indexOf('PUT /businesses/b1');
    expect(verifyAt, greaterThanOrEqualTo(0));
    expect(saveAt, greaterThan(verifyAt), reason: 'the code must be verified before saving');
    final verify = calls.firstWhere((c) => c.path == AppEndpoints.verifySensitiveChangeOtp);
    expect(verify.data, {'otp': '123456'});
    final save = calls.firstWhere((c) => c.method == 'PUT');
    expect((save.data as Map)['payoutInfo']['preferredMethod'], 'mobile');
    expect(find.text('Payout info updated successfully'), findsOneWidget);
  });

  testWidgets('a code that is not 6 digits is refused without calling the server', (tester) async {
    await pumpScreen(tester);
    await tester.tap(find.text('Email me a code to save'));
    await settle(tester);
    calls.clear();

    await tester.enterText(find.byType(TextField).last, '123');
    await tester.tap(find.text('Confirm & Save'));
    await settle(tester);

    expect(find.text('Enter the 6-digit code from your email'), findsOneWidget);
    expect(calls, isEmpty);
  });

  testWidgets('a wrong or expired code shows the server\'s message and saves nothing',
      (tester) async {
    otherRoutes = (o) {
      if (o.path == AppEndpoints.verifySensitiveChangeOtp) {
        return const FakeResponse(400, {'message': 'Invalid or expired code'});
      }
      return const FakeResponse(200, {'ok': true});
    };
    await pumpScreen(tester);
    await tester.tap(find.text('Email me a code to save'));
    await settle(tester);

    await tester.enterText(find.byType(TextField).last, '000000');
    await tester.tap(find.text('Confirm & Save'));
    await settle(tester);

    expect(find.text('Invalid or expired code'), findsOneWidget);
    expect(calls.where((c) => c.method == 'PUT'), isEmpty);
  });

  testWidgets('cancelling editing starts over: no code box, back to step 1', (tester) async {
    await pumpScreen(tester);
    await tester.tap(find.text('Email me a code to save'));
    await settle(tester);
    expect(find.text('Confirm & Save'), findsOneWidget);

    await tester.tap(find.text('Cancel').first);
    await settle(tester, steps: 5);
    await tester.tap(find.text('Edit'));
    await settle(tester, steps: 3);

    expect(find.text('Confirm & Save'), findsNothing);
    expect(find.text('Email me a code to save'), findsOneWidget);
  });
}
