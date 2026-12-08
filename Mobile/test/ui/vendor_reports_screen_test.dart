import 'dart:async';

import 'package:chopnow/core/api/api_endpoints.dart';
import 'package:chopnow/features/business/reports/vendor_reports_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/discovery_kit.dart';
import '../helpers/fake_dio_adapter.dart';
import '../helpers/fake_secure_storage.dart';
import '../helpers/load_fonts.dart';
import '../helpers/orders_host.dart';

late List<Map<String, dynamic>> _disputes;
FutureOr<FakeResponse?> Function(RequestOptions)? _override;
late Nav _nav;

Map<String, dynamic> _dispute({
  String id = 'd1',
  String status = 'open',
  Map<String, dynamic>? resolution,
  String order = 'ORD-20261208-C4D78EA7',
  String first = 'Ada',
}) =>
    {
      '_id': id,
      'ticketNumber': 'TKT-AAAA1111',
      'status': status,
      'title': 'Food quality issue',
      'description': 'It came in spoilt and smelling',
      'createdAt':
          kNow.subtract(const Duration(hours: 2)).toUtc().toIso8601String(),
      'customer': {'firstName': first, 'lastName': 'Obi'},
      'order': {'orderNumber': order},
      if (resolution != null) 'resolution': resolution,
    };

Future<void> _open(WidgetTester t, {Size size = const Size(390, 1800)}) async {
  await pumpOrderScreen(
    t,
    VendorReportsScreen(clock: () => kNow),
    _nav,
    size: size,
    extraMarks: const ['/business/more'],
  );
  await settle(t);
  await t.pump(const Duration(milliseconds: 800));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBrandFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    _disputes = [];
    _override = null;
    _nav = Nav();
    installFakeApi(extra: (o) async {
      final custom = await _override?.call(o);
      if (custom != null) return custom;
      if (o.method == 'GET' && o.path == AppEndpoints.disputesBusiness) {
        return FakeResponse(200, {'disputes': _disputes});
      }
      return null;
    });
  });
  tearDown(FakeSecureStorage.uninstall);

  testWidgets('says plainly when nobody has reported anything', (t) async {
    await _open(t);
    expect(find.text('CUSTOMER REPORTS'), findsOneWidget);
    expect(find.text('No customer reports'), findsOneWidget);
    await closeOrderSocket(t);
  });

  testWidgets(
      'shows the order, the customer, what they wrote and that nothing was taken yet',
      (t) async {
    _disputes = [_dispute()];
    await _open(t);
    expect(find.text('Order #ORD-20261208-C4D78EA7'), findsOneWidget);
    expect(find.textContaining('Ada Obi'), findsOneWidget);
    expect(find.textContaining('TKT-AAAA1111'), findsOneWidget);
    expect(find.text('“It came in spoilt and smelling”'), findsOneWidget);
    expect(find.text('Under review'), findsOneWidget);
    expect(find.text('Nothing has been taken from you.'), findsOneWidget);
    await closeOrderSocket(t);
  });

  testWidgets(
      "a refund that was the shop's fault shows the amount taken and the reason",
      (t) async {
    _disputes = [
      _dispute(status: 'resolved', resolution: {
        'action': 'partial_refund',
        'amount': 10,
        'fundedBy': 'vendor',
        'vendorDeduction': 9,
        'comment': 'Confirmed with the customer',
      })
    ];
    await _open(t);
    expect(find.text('Resolved'), findsOneWidget);
    expect(find.text('The customer was refunded 10 RWF'), findsOneWidget);
    expect(find.text('9 RWF was taken from your earnings on this order.'),
        findsOneWidget);
    expect(find.text('Confirmed with the customer'), findsOneWidget);
    await closeOrderSocket(t);
  });

  testWidgets('a refund ChopNow paid says the shop lost nothing', (t) async {
    _disputes = [
      _dispute(status: 'resolved', resolution: {
        'action': 'full_refund',
        'amount': 20,
        'fundedBy': 'platform',
        'vendorDeduction': 0,
      })
    ];
    await _open(t);
    expect(find.textContaining('ChopNow covered this refund'), findsOneWidget);
    await closeOrderSocket(t);
  });

  testWidgets('a failed load can be retried', (t) async {
    _override = (o) async => o.path == AppEndpoints.disputesBusiness
        ? const FakeResponse(500, {'message': 'x'})
        : null;
    await _open(t);
    expect(find.textContaining('your customer reports'), findsWidgets);
    await closeOrderSocket(t);
  });

  for (final size in const [
    Size(320, 1800),
    Size(360, 1800),
    Size(430, 1800)
  ]) {
    testWidgets(
        'does not overflow at ${size.width.toInt()} wide with a large text size',
        (t) async {
      _disputes = [
        _dispute(
            status: 'resolved',
            first: 'Chukwuemeka-Oluwaseun',
            order: 'ORD-20261208-C4D78EA7',
            resolution: {
              'action': 'partial_refund',
              'amount': 1234567,
              'fundedBy': 'vendor',
              'vendorDeduction': 1111111,
              'comment':
                  'A long reason written by the ChopNow team that wraps over several lines to prove nothing overflows.',
            })
      ];
      t.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await _open(t, size: size);
      expect(t.takeException(), isNull);
      await closeOrderSocket(t);
    });
  }
}
