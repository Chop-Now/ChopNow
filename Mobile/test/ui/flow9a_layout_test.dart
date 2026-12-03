import 'package:chopnow/core/api/api_endpoints.dart';
import 'package:chopnow/features/business/verification/application_status_screen.dart';
import 'package:chopnow/features/business/verification/verification_state.dart';
import 'package:chopnow/features/business/verification/verify_details_screen.dart';
import 'package:chopnow/features/business/verification/verify_documents_screen.dart';
import 'package:chopnow/features/business/verification/verify_review_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/discovery_kit.dart';
import '../helpers/fake_dio_adapter.dart';
import '../helpers/fake_secure_storage.dart';
import '../helpers/load_fonts.dart';
import '../helpers/orders_host.dart';
import '../helpers/screen_harness.dart';

/// The vendor verification screens at every phone size and 130% text, with
/// long names, a long reviewer message and a long file name.

late Map<String, dynamic> _shop;

const _long = 'The Very Long Named Brioche Bakery & Patisserie Cafe Kigali Heights Extension Ltd';

Map<String, dynamic> shop({String v = 'unverified', Map<String, dynamic>? extra, String name = 'Brioche Artisan Bakery Ltd', String type = 'bakery'}) => {
      '_id': '65f0c1d2e3a4b5c6d7e8f9a0',
      'name': name,
      'type': type,
      'status': 'active',
      'phone': '+250788345678',
      'address': {'street': 'KG 9 Ave, House 14, Nyarutarama Extension Sector, Kigali, Rwanda'},
      'location': {'type': 'Point', 'coordinates': [30.09, -1.95]},
      'verification': {'status': v, ...?extra},
    };

class _Case {
  const _Case(this.name, this.run);

  final String name;
  final Future<void> Function(WidgetTester t, double scale, Size size) run;
}

Future<void> _show(WidgetTester t, Widget screen, double scale, Size size,
    {void Function(ProviderContainer c)? prepare}) async {
  final c = await pumpOrderScreen(t, screen, Nav(), size: size, scale: scale, extraMarks: const [
    '/business/verify', '/business/verify/documents', '/business/verify/review',
    '/business/pending-review', '/business/dashboard', '/business/approved', '/business/create', '/contact',
  ]);
  await settle(t);
  prepare?.call(c);
  await t.pump();
  await settle(t);
}

void _fillDraft(ProviderContainer c, {bool doc = true, String name = _long}) {
  c.read(verificationDraftProvider.notifier)
    ..setName(name)
    ..setType('bakery')
    ..setPhone('788 345 678')
    ..setPlace(address: 'KG 9 Ave, House 14, Nyarutarama Extension Sector, Kigali, Rwanda', coords: const [30.09, -1.95]);
  if (doc) {
    c.read(verificationDraftProvider.notifier).setDocument(
        const PickedDoc(path: '/tmp/x.pdf', name: 'trading_license_registration_certificate_2026_final_version.pdf', bytes: 2516582));
  }
}

final _cases = <_Case>[
  _Case('step 1', (t, s, z) => _show(t, const VerifyDetailsScreen(), s, z)),
  _Case('step 1 long name', (t, s, z) async {
    _shop = shop(name: _long);
    await _show(t, const VerifyDetailsScreen(), s, z);
  }),
  _Case('step 1 cafe type', (t, s, z) async {
    _shop = shop(type: 'cafe');
    await _show(t, const VerifyDetailsScreen(), s, z);
  }),
  _Case('step 1 with errors', (t, s, z) => _show(t, const VerifyDetailsScreen(), s, z, prepare: (c) {})
      .then((_) async {
    await t.enterText(find.byType(TextField).at(0), '');
    await t.enterText(find.byType(TextField).at(1), '1');
    await t.tap(find.text('Continue to Documents'));
    await settle(t);
  })),
  _Case('step 2 empty', (t, s, z) => _show(t, const VerifyDocumentsScreen(), s, z)),
  _Case('step 2 with file', (t, s, z) => _show(t, const VerifyDocumentsScreen(), s, z, prepare: (c) => _fillDraft(c))),
  _Case('step 3', (t, s, z) => _show(t, const VerifyReviewScreen(), s, z, prepare: (c) => _fillDraft(c))),
  _Case('step 3 no document', (t, s, z) => _show(t, const VerifyReviewScreen(), s, z, prepare: (c) => _fillDraft(c, doc: false))),
  _Case('pending', (t, s, z) async {
    _shop = shop(v: 'pending', name: _long, extra: {'submittedAt': DateTime.now().toUtc().toIso8601String()});
    await _show(t, const ApplicationStatusScreen(), s, z);
  }),
  _Case('not approved long message', (t, s, z) async {
    _shop = shop(v: 'rejected', name: _long, extra: {'rejectionReason': 'Please upload a clearer photo of your business license or trading certificate. The license number was obscured by glare. ' * 3});
    await _show(t, const ApplicationStatusScreen(), s, z);
  }),
  _Case('not approved no message', (t, s, z) async {
    _shop = shop(v: 'rejected');
    await _show(t, const ApplicationStatusScreen(), s, z);
  }),
  _Case('approved', (t, s, z) async {
    _shop = shop(v: 'approved', name: _long, extra: {'approvalMessage': 'Welcome to ChopNow! We are glad to have you.'});
    await _show(t, const VendorApprovedScreen(), s, z);
  }),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBrandFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    _shop = shop();
    installFakeApi(extra: (o) {
      if (o.method == 'GET' && o.path == AppEndpoints.myBusinesses) {
        return FakeResponse(200, {'businesses': [_shop]});
      }
      if (o.method == 'GET' && o.path == '${AppEndpoints.settings}/public') {
        return const FakeResponse(200, {'supportEmail': 'a-rather-long-support-address@chopnow.app', 'supportPhone': '+250 788 000 111'});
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
                matchesGoldenFile('goldens/snap/flow9a_${c.name.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')}.png'));
          }
          await closeOrderSocket(tester);
        });
      }
    }
  }
}
