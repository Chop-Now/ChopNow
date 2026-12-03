import 'package:chopnow/core/api/api_endpoints.dart';
import 'package:chopnow/features/business/payouts/vendor_payouts_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/discovery_kit.dart';
import '../helpers/fake_dio_adapter.dart';
import '../helpers/fake_secure_storage.dart';
import '../helpers/load_fonts.dart';
import '../helpers/orders_host.dart';
import '../helpers/screen_harness.dart';

/// The Payouts screen and its sheets at every phone size and 130% text, with
/// huge amounts and long names.

late Map<String, dynamic> _shop;
late Map<String, dynamic> _payouts;

const _longName = 'Brioche Artisan Bakery & Patisserie Kigali Heights Extension Ltd';

DateTime clock() => kNow;

Map<String, dynamic> shop({Map<String, dynamic>? info}) => {
      '_id': 'b1',
      'name': _longName,
      'type': 'bakery',
      'status': 'active',
      'address': {'street': 'KG 9 Ave, Nyarutarama'},
      'verification': {'status': 'approved'},
      if (info != null) 'payoutInfo': info,
    };

const _momo = {
  'preferredMethod': 'mobile',
  'mobileProvider': 'Airtel',
  'mobilePhone': '+250722345678',
  'mobileAccountName': _longName,
};

class _Case {
  const _Case(this.name, this.run);

  final String name;
  final Future<void> Function(WidgetTester t, double scale, Size size) run;
}

Future<void> _show(WidgetTester t, double scale, Size size) async {
  await pumpOrderScreen(t, const VendorPayoutsScreen(clock: clock), Nav(), size: size, scale: scale, extraMarks: const ['/notifications', '/business/more']);
  await settle(t);
  await t.pump(const Duration(milliseconds: 600));
}

final _cases = <_Case>[
  _Case('balance and history', (t, s, z) async {
    _shop = shop(info: _momo);
    _payouts = {
      'availableBalance': 987654321,
      'heldAmount': 123456789,
      'pendingAmount': 14200000,
      'minimumWithdrawal': 5000,
      'holdDays': 3,
      'intervalDays': 7,
      'releases': [
        {'amount': 123456789, 'availableAt': '2026-11-28T10:00:00Z'}
      ],
      'payouts': [
        for (final st in ['completed', 'requested', 'processing', 'failed', 'cancelled'])
          {'status': st, 'amount': 54200000, 'createdAt': '2026-10-14T10:00:00Z', 'failureReason': 'The mobile money wallet for this number could not be found'},
      ],
    };
    await _show(t, s, z);
  }),
  _Case('blocked until next week', (t, s, z) async {
    _shop = shop(info: _momo);
    _payouts = {
      'availableBalance': 68400,
      'pendingAmount': 0,
      'minimumWithdrawal': 5000,
      'intervalDays': 7,
      'nextRequestAt': kNow.add(const Duration(days: 3)).toUtc().toIso8601String(),
      'payouts': const [],
    };
    await _show(t, s, z);
  }),
  _Case('no destination, empty', (t, s, z) async {
    _shop = shop();
    _payouts = {'availableBalance': 0, 'payouts': const []};
    await _show(t, s, z);
  }),
  _Case('bank destination', (t, s, z) async {
    _shop = shop(info: {
      'preferredMethod': 'bank',
      'bankName': 'Bank of Kigali Commercial Division',
      'accountHolder': _longName,
      'accountNumber': '00112233445566',
    });
    _payouts = {'availableBalance': 68400, 'minimumWithdrawal': 5000, 'payouts': const []};
    await _show(t, s, z);
  }),
  _Case('request sheet', (t, s, z) async {
    _shop = shop(info: _momo);
    _payouts = {'availableBalance': 68400, 'minimumWithdrawal': 5000, 'payouts': const []};
    await _show(t, s, z);
    await t.tap(find.text('Request payout'));
    await settle(t);
  }),
  _Case('request sheet with error', (t, s, z) async {
    _shop = shop(info: _momo);
    _payouts = {'availableBalance': 68400, 'minimumWithdrawal': 5000, 'payouts': const []};
    await _show(t, s, z);
    await t.tap(find.text('Request payout'));
    await settle(t);
    await t.enterText(find.byType(TextField).last, '999999999');
    await settle(t);
  }),
  _Case('method sheet mobile', (t, s, z) async {
    _shop = shop(info: _momo);
    _payouts = {'availableBalance': 0, 'payouts': const []};
    await _show(t, s, z);
    await t.tap(find.text('Change method'));
    await settle(t);
  }),
  _Case('method sheet bank with errors', (t, s, z) async {
    _shop = shop();
    _payouts = {'availableBalance': 0, 'payouts': const []};
    await _show(t, s, z);
    await t.tap(find.text('Add payout method'));
    await settle(t);
    await t.tap(find.text('Bank'));
    await settle(t);
    await t.tap(find.text('Send me a code'));
    await settle(t);
  }),
  _Case('method sheet code step', (t, s, z) async {
    _shop = shop(info: _momo);
    _payouts = {'availableBalance': 0, 'payouts': const []};
    await _show(t, s, z);
    await t.tap(find.text('Change method'));
    await settle(t);
    await t.tap(find.text('Send me a code'));
    await settle(t);
  }),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBrandFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    _shop = shop();
    _payouts = {};
    installFakeApi(extra: (o) {
      if (o.method == 'GET' && o.path == AppEndpoints.myBusinesses) return FakeResponse(200, {'businesses': [_shop]});
      if (o.method == 'GET' && o.path == AppEndpoints.payoutsMe) return FakeResponse(200, _payouts);
      if (o.method == 'POST') return const FakeResponse(200, {'message': 'ok'});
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
                matchesGoldenFile('goldens/snap/flow9c_payouts_${c.name.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')}.png'));
          }
          await closeOrderSocket(tester);
        });
      }
    }
  }
}
