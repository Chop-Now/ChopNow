import 'dart:async';
import 'dart:io';

import 'package:chopnow/core/api/api_endpoints.dart';
import 'package:chopnow/features/business/verification/application_status_screen.dart';
import 'package:chopnow/features/business/verification/verification_state.dart';
import 'package:chopnow/features/business/verification/verify_details_screen.dart';
import 'package:chopnow/features/business/verification/verify_documents_screen.dart';
import 'package:chopnow/features/business/verification/verify_review_screen.dart';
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
FutureOr<FakeResponse?> Function(RequestOptions)? _override;
late List<RequestOptions> _calls;
late Nav _nav;

class _FakeLocator implements ShopLocator {
  _FakeLocator({this.here, this.error, this.lookupResult});

  final ({List<double> coords, String address})? here;
  final String? error;
  final List<double>? lookupResult;
  final lookups = <String>[];

  @override
  Future<({List<double> coords, String address})> current() async {
    if (error != null) throw error!;
    return here!;
  }

  @override
  Future<List<double>?> lookup(String address) async {
    lookups.add(address);
    return lookupResult;
  }
}

Map<String, dynamic> shopJson({
  String verification = 'unverified',
  Map<String, dynamic>? extra,
  String name = 'Brioche Artisan Bakery Ltd',
  String type = 'bakery',
}) =>
    {
      '_id': 'b1',
      'name': name,
      'type': type,
      'status': 'active',
      'phone': '+250788345678',
      'address': {'street': 'KG 9 Ave, House 14, Nyarutarama'},
      'location': {
        'type': 'Point',
        'coordinates': [30.09, -1.95]
      },
      'verification': {'status': verification, ...?extra},
    };

const _marks = [
  '/business/verify',
  '/business/verify/documents',
  '/business/verify/review',
  '/business/pending-review',
  '/business/dashboard',
  '/business/approved',
  '/business/create',
  '/contact',
];

Iterable<RequestOptions> _sent(String method, String path) =>
    _calls.where((c) => c.method == method && c.path == path);

late _FakeLocator _locator;
PickedDoc? _nextDoc;

Future<ProviderContainer> open(WidgetTester t, Widget screen, {Size size = const Size(390, 2600)}) async {
  final c = await pumpOrderScreen(
    t,
    screen,
    _nav,
    size: size,
    extraMarks: _marks,
    overrides: [
      shopLocatorProvider.overrideWithValue(_locator),
      documentPickerProvider.overrideWithValue(() async => _nextDoc),
    ],
  );
  await settle(t);
  return c;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBrandFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    _shop = shopJson();
    _override = null;
    _nav = Nav();
    _locator = _FakeLocator(lookupResult: const [30.1, -1.96]);
    _nextDoc = null;
    _calls = installFakeApi(extra: (o) async {
      final custom = await _override?.call(o);
      if (custom != null) return custom;
      if (o.method == 'GET' && o.path == AppEndpoints.myBusinesses) {
        return FakeResponse(200, {'businesses': [_shop]});
      }
      if (o.method == 'GET' && o.path == '${AppEndpoints.settings}/public') {
        return const FakeResponse(200, {'supportEmail': 'help@chopnow.app', 'supportPhone': '+250 788 000 111'});
      }
      if (o.method == 'PUT' && o.path == AppEndpoints.businessById('b1')) {
        return const FakeResponse(200, {'message': 'ok'});
      }
      return null;
    });
  });
  tearDown(FakeSecureStorage.uninstall);

  // ───────────────────────── Step 1 ─────────────────────────
  group('Step 1: business details', () {
    testWidgets('starts with the shop on file, with its type picked', (t) async {
      await open(t, const VerifyDetailsScreen());
      expect(find.text('STEP 1 OF 3'), findsOneWidget);
      expect(find.text('BUSINESS DETAILS.'), findsOneWidget);
      expect(find.text('Farmer'), findsOneWidget);
      expect(find.text('Bakery'), findsOneWidget);
      final fields = t.widgetList<TextField>(find.byType(TextField)).toList();
      expect(fields[0].controller!.text, 'Brioche Artisan Bakery Ltd');
      expect(fields[1].controller!.text, '0788 345 678');
      expect(fields[2].controller!.text, 'KG 9 Ave, House 14, Nyarutarama');
      expect(find.text('Location set on the map.'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('nothing changed: Continue goes on without saving', (t) async {
      await open(t, const VerifyDetailsScreen());
      await tapIt(t, find.text('Continue to Documents'));
      expect(_sent('PUT', AppEndpoints.businessById('b1')), isEmpty);
      expect(_nav.last, '/business/verify/documents');
      await closeOrderSocket(t);
    });

    testWidgets('changed name, type and phone are saved, the phone in +250 form', (t) async {
      await open(t, const VerifyDetailsScreen());
      await t.enterText(find.byType(TextField).at(0), 'Brioche Patisserie');
      await t.enterText(find.byType(TextField).at(1), '0722 111 222');
      await tapIt(t, find.text('Restaurant'));
      await tapIt(t, find.text('Continue to Documents'));

      final body = _sent('PUT', AppEndpoints.businessById('b1')).single.data as Map;
      expect(body['name'], 'Brioche Patisserie');
      expect(body['type'], 'restaurant');
      expect(body['phone'], '+250722111222');
      expect(_nav.last, '/business/verify/documents');
      await closeOrderSocket(t);
    });

    testWidgets('missing or wrong details stop it before anything is sent', (t) async {
      await open(t, const VerifyDetailsScreen());
      await t.enterText(find.byType(TextField).at(0), '');
      await t.enterText(find.byType(TextField).at(1), '123');
      await tapIt(t, find.text('Continue to Documents'));
      expect(find.text('Please enter your registered business name.'), findsOneWidget);
      expect(find.text('Enter a Rwandan mobile number, like 788 123 456.'), findsOneWidget);
      expect(_sent('PUT', AppEndpoints.businessById('b1')), isEmpty);
      expect(_nav.visited, isEmpty);
      await closeOrderSocket(t);
    });

    testWidgets('"Use my current location" fills the address and sets the point', (t) async {
      _locator = _FakeLocator(here: (coords: const [30.11, -1.94], address: 'KG 7 Ave, Kacyiru'));
      await open(t, const VerifyDetailsScreen());
      await tapIt(t, find.text('Use my current location'));
      expect(t.widgetList<TextField>(find.byType(TextField)).toList()[2].controller!.text, 'KG 7 Ave, Kacyiru');
      expect(find.text('Location set on the map.'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('a location problem is said plainly', (t) async {
      _locator = _FakeLocator(error: 'Location services are off. Turn them on, or type the address.');
      await open(t, const VerifyDetailsScreen());
      await tapIt(t, find.text('Use my current location'));
      expect(find.text('Location services are off. Turn them on, or type the address.'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('typing a new address drops the old pin', (t) async {
      await open(t, const VerifyDetailsScreen());
      expect(find.text('Location set on the map.'), findsOneWidget);
      await t.enterText(find.byType(TextField).at(2), 'KN 5 Rd, Nyamirambo');
      await t.pump();
      expect(find.text('Location set on the map.'), findsNothing);
      await closeOrderSocket(t);
    });

    testWidgets('the server refusing the save is shown', (t) async {
      _override = (o) => (o.method == 'PUT' && o.path == AppEndpoints.businessById('b1'))
          ? const FakeResponse(400, {'message': 'Please provide a valid phone number'})
          : null;
      await open(t, const VerifyDetailsScreen());
      await t.enterText(find.byType(TextField).at(0), 'New Name');
      await tapIt(t, find.text('Continue to Documents'));
      expect(find.text('Please provide a valid phone number'), findsOneWidget);
      expect(_nav.visited, isEmpty);
      await closeOrderSocket(t);
    });

    testWidgets('a shop already under review goes straight to its status', (t) async {
      _shop = shopJson(verification: 'pending');
      await open(t, const VerifyDetailsScreen());
      expect(_nav.last, '/business/pending-review');
      await closeOrderSocket(t);
    });

    testWidgets('no shop yet: offers to add one', (t) async {
      _override = (o) => (o.method == 'GET' && o.path == AppEndpoints.myBusinesses)
          ? const FakeResponse(200, {'businesses': []})
          : null;
      await open(t, const VerifyDetailsScreen());
      expect(find.text('ADD YOUR SHOP FIRST'), findsOneWidget);
      await tapIt(t, find.text('Add my shop'));
      expect(_nav.last, '/business/create');
      await closeOrderSocket(t);
    });
  });

  // ───────────────────────── Step 2 ─────────────────────────
  group('Step 2: documents', () {
    testWidgets('Continue is off until a document is chosen', (t) async {
      await open(t, const VerifyDocumentsScreen());
      expect(find.text('STEP 2 OF 3'), findsOneWidget);
      await tapIt(t, find.text('Continue to Step 3'));
      expect(_nav.visited, isEmpty);

      _nextDoc = const PickedDoc(path: '/tmp/license.pdf', name: 'trading_license_2024.pdf', bytes: 2516582);
      await tapIt(t, find.text('Select from Device'));
      expect(find.text('trading_license_2024.pdf'), findsOneWidget);
      expect(find.text('2.4 MB · Uploaded'), findsOneWidget);
      expect(find.text('Replace certificate'), findsOneWidget);

      await tapIt(t, find.text('Continue to Step 3'));
      expect(_nav.last, '/business/verify/review');
      await closeOrderSocket(t);
    });

    testWidgets('a file of the wrong kind or size is refused with a reason', (t) async {
      await open(t, const VerifyDocumentsScreen());
      _nextDoc = const PickedDoc(path: '/tmp/n.docx', name: 'notes.docx', bytes: 1000);
      await tapIt(t, find.text('Select from Device'));
      expect(find.text('Please choose a PDF, PNG or JPG file.'), findsOneWidget);
      expect(find.text('notes.docx'), findsNothing);

      _nextDoc = const PickedDoc(path: '/tmp/b.pdf', name: 'huge.pdf', bytes: 20 * 1024 * 1024);
      await tapIt(t, find.text('Select from Device'));
      expect(find.text('That file is over 10 MB. Please choose a smaller one.'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('cancelling the chooser changes nothing; replacing swaps the file', (t) async {
      await open(t, const VerifyDocumentsScreen());
      _nextDoc = null;
      await tapIt(t, find.text('Select from Device'));
      expect(find.text('Replace certificate'), findsNothing);

      _nextDoc = const PickedDoc(path: '/tmp/a.pdf', name: 'first.pdf', bytes: 1000);
      await tapIt(t, find.text('Select from Device'));
      expect(find.text('first.pdf'), findsOneWidget);
      _nextDoc = const PickedDoc(path: '/tmp/b.png', name: 'second.png', bytes: 2000);
      await tapIt(t, find.text('Replace certificate'));
      expect(find.text('second.png'), findsOneWidget);
      expect(find.text('first.pdf'), findsNothing);
      await closeOrderSocket(t);
    });
  });

  // ───────────────────────── Step 3 ─────────────────────────
  group('Step 3: review and submit', () {
    testWidgets('shows what will be sent, and Submit waits for the confirmation', (t) async {
      final file = File('${Directory.systemTemp.path}/chopnow_test_license.pdf')..writeAsBytesSync([1, 2, 3]);
      final c = await open(t, const VerifyReviewScreen());
      final n = c.read(verificationDraftProvider.notifier);
      n.setName('Brioche Artisan Bakery Ltd');
      n.setType('bakery');
      n.setPhone('788 345 678');
      n.setPlace(address: 'KG 9 Ave, House 14', coords: const [30.09, -1.95]);
      n.setDocument(PickedDoc(path: file.path, name: 'trading_license_2024.pdf', bytes: 3));
      await t.pump();

      expect(find.text('STEP 3 OF 3'), findsOneWidget);
      expect(find.text('Brioche Artisan Bakery Ltd'), findsOneWidget);
      expect(find.text('Bakery'), findsOneWidget);
      expect(find.text('+250 788 345 678'), findsOneWidget);
      expect(find.text('KG 9 Ave, House 14'), findsOneWidget);
      expect(find.text('trading_license_2024.pdf'), findsOneWidget);

      await tapIt(t, find.text('Submit for review'));
      expect(_sent('POST', AppEndpoints.businessKyc('b1')), isEmpty); // not confirmed yet

      await tapIt(t, find.textContaining('I confirm that all information'));
      await t.runAsync(() async {
        await t.tap(find.text('Submit for review'));
        // Wait for the upload to reach the fake server AND for the app to move on
        // (real time, so a busy machine does not make this flaky), for up to 10 s.
        for (var i = 0;
            i < 200 &&
                (_sent('POST', AppEndpoints.businessKyc('b1')).isEmpty ||
                    _nav.last != '/business/pending-review');
            i++) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
      });
      await settle(t);

      final call = _sent('POST', AppEndpoints.businessKyc('b1')).single;
      final form = call.data as FormData;
      final fields = {for (final f in form.fields) f.key: f.value};
      expect(fields['phone'], '+250788345678');
      expect(fields['address'], 'KG 9 Ave, House 14');
      expect(fields['location'], '{"lat": -1.95, "lng": 30.09}');
      expect(form.files.single.key, 'documents');
      expect(form.files.single.value.filename, 'trading_license_2024.pdf');
      expect(_nav.last, '/business/pending-review');
      file.deleteSync();
      await closeOrderSocket(t);
    });

    testWidgets('a server refusal is shown and nothing moves on', (t) async {
      final file = File('${Directory.systemTemp.path}/chopnow_test_license2.pdf')..writeAsBytesSync([1, 2, 3]);
      _override = (o) => (o.method == 'POST' && o.path == AppEndpoints.businessKyc('b1'))
          ? const FakeResponse(400, {'message': 'Please upload one verification document.'})
          : null;
      final c = await open(t, const VerifyReviewScreen());
      c.read(verificationDraftProvider.notifier)
        ..setName('Brioche')
        ..setType('bakery')
        ..setPhone('788 345 678')
        ..setPlace(address: 'KG 9 Ave', coords: const [30.09, -1.95])
        ..setDocument(PickedDoc(path: file.path, name: 'l.pdf', bytes: 3));
      await t.pump();
      await tapIt(t, find.textContaining('I confirm that all information'));
      await t.runAsync(() async {
        await t.tap(find.text('Submit for review'));
        await Future<void>.delayed(const Duration(milliseconds: 1000));
      });
      await settle(t);
      expect(find.text('Please upload one verification document.'), findsOneWidget);
      expect(_nav.visited, isEmpty);
      file.deleteSync();
      await closeOrderSocket(t);
    });

    testWidgets('no point and no way to find one: says so, sends nothing', (t) async {
      _locator = _FakeLocator(lookupResult: null);
      final file = File('${Directory.systemTemp.path}/chopnow_test_license3.pdf')..writeAsBytesSync([1]);
      final c = await open(t, const VerifyReviewScreen());
      c.read(verificationDraftProvider.notifier)
        ..setName('Brioche')
        ..setType('bakery')
        ..setPhone('788 345 678')
        ..setAddress('Somewhere nobody can find')
        ..setDocument(PickedDoc(path: file.path, name: 'l.pdf', bytes: 1));
      await t.pump();
      await tapIt(t, find.textContaining('I confirm that all information'));
      await t.runAsync(() async {
        await t.tap(find.text('Submit for review'));
        await Future<void>.delayed(const Duration(milliseconds: 1000));
      });
      await settle(t);
      expect(find.textContaining('shop location'), findsWidgets);
      expect(_sent('POST', AppEndpoints.businessKyc('b1')), isEmpty);
      expect(_locator.lookups, isNotEmpty);
      file.deleteSync();
      await closeOrderSocket(t);
    });

    testWidgets('Edit takes you back to the right step', (t) async {
      final c = await open(t, const VerifyReviewScreen());
      c.read(verificationDraftProvider.notifier).setName('Brioche');
      await t.pump();
      await tapIt(t, find.text('Edit').last);
      expect(_nav.last, '/business/verify/documents');
      await closeOrderSocket(t);
    });
  });

  // ───────────────────────── After sending ─────────────────────────
  group('Application status', () {
    testWidgets('pending: reference, shop, when sent, and a way out', (t) async {
      _shop = shopJson(verification: 'pending', extra: {'submittedAt': DateTime.now().toUtc().toIso8601String()});
      await open(t, const ApplicationStatusScreen(clock: DateTime.now));
      expect(find.text('APPLICATION PENDING REVIEW.'), findsOneWidget);
      expect(find.text('We will notify you in the app once reviewed.'), findsOneWidget);
      expect(find.text('VND-B1'), findsOneWidget);
      expect(find.text('Brioche Artisan Bakery Ltd'), findsOneWidget);
      expect(find.textContaining('Submitted today'), findsOneWidget);
      expect(find.text('help@chopnow.app'), findsOneWidget);
      await tapIt(t, find.text('Back to home'));
      expect(_nav.last, '/home');
      await closeOrderSocket(t);
    });

    testWidgets('pending: reads the shop again and moves on by itself once approved', (t) async {
      _shop = shopJson(verification: 'pending', extra: {'submittedAt': DateTime.now().toUtc().toIso8601String()});
      await open(t, const ApplicationStatusScreen(refreshEvery: Duration(seconds: 5)));
      expect(find.text('APPLICATION PENDING REVIEW.'), findsOneWidget);
      // The team approves while the screen is open.
      _shop = shopJson(verification: 'approved');
      await t.pump(const Duration(seconds: 6));
      await settle(t);
      expect(_nav.last, '/business/dashboard');
      await closeOrderSocket(t);
    });

    testWidgets('not approved: the reviewer\'s words, and Update my details', (t) async {
      _shop = shopJson(
          verification: 'rejected',
          extra: {'rejectionReason': 'Please upload a clearer photo of your license.'});
      await open(t, const ApplicationStatusScreen());
      expect(find.text('ACTION REQUIRED'), findsOneWidget);
      expect(find.text('APPLICATION NOT APPROVED'), findsOneWidget);
      expect(find.textContaining('Please upload a clearer photo'), findsOneWidget);
      expect(find.textContaining('Ref #VND-'), findsOneWidget);
      await tapIt(t, find.text('Update my details'));
      expect(_nav.last, '/business/verify');
      await closeOrderSocket(t);
    });

    testWidgets('more information wanted is worded differently', (t) async {
      _shop = shopJson(verification: 'info_requested', extra: {'infoRequestMessage': 'Send your TIN certificate.'});
      await open(t, const ApplicationStatusScreen());
      expect(find.text('WE NEED A LITTLE MORE'), findsOneWidget);
      expect(find.textContaining('Send your TIN certificate.'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('approved shops skip this screen', (t) async {
      _shop = shopJson(verification: 'approved');
      await open(t, const ApplicationStatusScreen());
      expect(_nav.last, '/business/dashboard');
      await closeOrderSocket(t);
    });

    testWidgets('You are approved: shown once, then the dashboard', (t) async {
      _shop = shopJson(verification: 'approved', extra: {'approvalMessage': 'Welcome to ChopNow!'});
      await open(t, const VendorApprovedScreen());
      expect(find.text('YOU ARE\nAPPROVED.'), findsOneWidget);
      expect(find.text('VERIFIED VENDOR'), findsOneWidget);
      expect(find.text('Brioche Artisan Bakery Ltd'), findsOneWidget);
      expect(find.text('Welcome to ChopNow!'), findsOneWidget);
      expect(find.text('Set rescue prices, quantities and pickup windows'), findsOneWidget);
      expect(await approvalSeen('b1'), isFalse);

      await tapIt(t, find.text('Go to my dashboard'));
      expect(_nav.last, '/business/dashboard');
      expect(await approvalSeen('b1'), isTrue);
      await closeOrderSocket(t);
    });
  });
}
