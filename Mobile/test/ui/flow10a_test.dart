import 'dart:async';

import 'package:chopnow/core/api/api_endpoints.dart';
import 'package:chopnow/core/models/user_model.dart';
import 'package:chopnow/core/providers/auth_provider.dart';
import 'package:chopnow/features/business/verification/verification_state.dart' show PickedDoc;
import 'package:chopnow/features/rider/onboarding/become_rider_screen.dart';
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
import '../helpers/screen_harness.dart';

late Nav _nav;
late List<RequestOptions> _calls;
FutureOr<FakeResponse?> Function(RequestOptions)? _override;
final _sent = <({Map<String, String> fields, String vehicle, String id})>[];
Object? _sendError;
PickedDoc? _nextDoc;
final _picks = <bool>[];

DateTime clock() => kNow;

AppUser user({String status = 'none', Map<String, dynamic>? details, String phone = '0788345678', List<String> roles = const ['consumer']}) => AppUser(
      id: '65f0c1d2e3a4b5c6d7e85192',
      firstName: 'Ama',
      lastName: 'K',
      email: 'a@b.rw',
      phone: phone,
      roles: roles,
      activeRole: roles.first,
      addresses: const [],
      riderStatus: status,
      riderDetails: details,
    );

Future<ProviderContainer> open(WidgetTester t, {AppUser? u, Size size = const Size(390, 3000), double scale = 1.0}) async {
  final c = await pumpOrderScreen(
    t,
    const BecomeRiderScreen(clock: clock),
    _nav,
    size: size,
    scale: scale,
    extraMarks: const ['/profile', '/home', '/auth/login', '/rider/dashboard'],
    overrides: [
      riderDocPickerProvider.overrideWithValue(({required camera}) async {
        _picks.add(camera);
        return _nextDoc;
      }),
      riderApplicationSenderProvider.overrideWithValue(({required fields, required vehiclePhotoPath, required idPhotoPath}) async {
        if (_sendError != null) throw _sendError!;
        _sent.add((fields: fields, vehicle: vehiclePhotoPath, id: idPhotoPath));
      }),
    ],
  );
  await t.pump(const Duration(milliseconds: 50));
  // ignore: invalid_use_of_protected_member
  c.read(authProvider.notifier).state = AuthAuthenticated(token: 't', user: u ?? user());
  await t.pump();
  await settle(t);
  return c;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBrandFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    _nav = Nav();
    _override = null;
    _sent.clear();
    _picks.clear();
    _sendError = null;
    _nextDoc = const PickedDoc(path: '/tmp/id.jpg', name: 'national_id_front.jpg', bytes: 1887436);
    _calls = installFakeApi(extra: (o) async {
      final custom = await _override?.call(o);
      if (custom != null) return custom;
      if (o.path == AppEndpoints.profile) return const FakeResponse(200, {'user': {}});
      return null;
    });
  });
  tearDown(FakeSecureStorage.uninstall);

  Future<void> goToDetails(WidgetTester t, {String vehicle = 'Motorcycle'}) async {
    await tapIt(t, find.text('Become a rider'));
    await tapIt(t, find.text(vehicle));
    await tapIt(t, find.text('Continue to Step 2'));
  }

  group('landing and vehicle', () {
    testWidgets('the landing page invites, and Log in goes to login', (t) async {
      await open(t);
      expect(find.text('Deliver and earn'), findsOneWidget);
      expect(find.text('Deliver surplus food orders around Kigali.'), findsOneWidget);
      await tapIt(t, find.text('Log in'));
      expect(_nav.last, '/auth/login');
      await closeOrderSocket(t);
    });

    testWidgets('step 1 needs a vehicle', (t) async {
      await open(t);
      await tapIt(t, find.text('Become a rider'));
      expect(find.text('Step 1 of 3'), findsOneWidget);
      await tapIt(t, find.text('Continue to Step 2'));
      expect(find.text('Choose how you will deliver.'), findsOneWidget);
      await tapIt(t, find.text('Bicycle'));
      await tapIt(t, find.text('Continue to Step 2'));
      expect(find.text('Step 2 of 3'), findsOneWidget);
      await closeOrderSocket(t);
    });
  });

  group('identity', () {
    testWidgets('a bicycle needs no plate; a motorcycle does', (t) async {
      await open(t);
      await goToDetails(t, vehicle: 'Bicycle');
      expect(find.text('Vehicle plate number *'), findsNothing);
      await closeOrderSocket(t);
    });

    testWidgets('a motorcycle shows the plate field and checks the ID and plate', (t) async {
      await open(t);
      await goToDetails(t);
      expect(find.text('Vehicle plate number *'), findsOneWidget);
      await tapIt(t, find.text('Continue to Step 3'));
      expect(find.text('Enter your National ID number.'), findsOneWidget);
      expect(find.text('Enter your plate number.'), findsOneWidget);
      await t.enterText(find.byType(TextField).at(0), '12345');
      await settle(t);
      await tapIt(t, find.text('Continue to Step 3'));
      expect(find.textContaining('16-digit'), findsWidgets);
      await closeOrderSocket(t);
    });

    testWidgets('a phone number is asked for only when the account has none', (t) async {
      await open(t, u: user(phone: ''));
      await goToDetails(t, vehicle: 'Bicycle');
      expect(find.text('Your phone number *'), findsOneWidget);
      await t.enterText(find.byType(TextField).at(1), '');
      await t.enterText(find.byType(TextField).at(0), '1199080012345678');
      await settle(t);
      await tapIt(t, find.text('Continue to Step 3'));
      expect(find.text('Enter a Rwandan mobile number, like 788 123 456.'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('Back goes one step at a time', (t) async {
      await open(t);
      await goToDetails(t, vehicle: 'Bicycle');
      await t.tap(find.bySemanticsLabel('Go back'));
      await settle(t);
      expect(find.text('Step 1 of 3'), findsOneWidget);
      await closeOrderSocket(t);
    });
  });

  group('photos and submitting', () {
    Future<void> toDocs(WidgetTester t, {String vehicle = 'Motorcycle'}) async {
      await goToDetails(t, vehicle: vehicle);
      final f = find.byType(TextField);
      await t.enterText(f.at(0), '1199 0800 1234 5678');
      if (vehicle != 'Bicycle') await t.enterText(f.at(1), 'ra 123 a');
      await settle(t);
      await tapIt(t, find.text('Continue to Step 3'));
    }

    testWidgets('both photos are needed; each is named when missing', (t) async {
      await open(t);
      await toDocs(t);
      expect(find.text('Step 3 of 3'), findsOneWidget);
      await tapIt(t, find.text('Submit for verification'));
      expect(find.text('Add a photo of your vehicle or its registration.'), findsOneWidget);
      expect(find.text('Add a photo of your National ID or passport.'), findsOneWidget);
      expect(_sent, isEmpty);
      await closeOrderSocket(t);
    });

    testWidgets('camera or file, and the choice is remembered on the card', (t) async {
      await open(t);
      await toDocs(t);
      await tapIt(t, find.text('Take photo').first);
      await tapIt(t, find.text('Upload file').last);
      expect(_picks, [true, false]);
      expect(find.text('national_id_front.jpg'), findsNWidgets(2));
      expect(find.text('(1.8 MB)'), findsNWidgets(2));
      expect(find.text('Retake photo'), findsNWidgets(2));
      await closeOrderSocket(t);
    });

    testWidgets('a file that is too big or the wrong kind is refused', (t) async {
      _nextDoc = const PickedDoc(path: '/tmp/x.exe', name: 'virus.exe', bytes: 100);
      await open(t);
      await toDocs(t);
      await tapIt(t, find.text('Take photo').first);
      expect(find.text('Please choose a PDF, PNG or JPG file.'), findsOneWidget);
      _nextDoc = const PickedDoc(path: '/tmp/big.jpg', name: 'big.jpg', bytes: 12 * 1024 * 1024);
      await tapIt(t, find.text('Take photo').first);
      expect(find.textContaining('over 10 MB'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('a complete application sends the details the server wants', (t) async {
      _override = (o) async => null;
      await open(t);
      await toDocs(t);
      await tapIt(t, find.text('Take photo').first);
      await tapIt(t, find.text('Take photo').last);
      await tapIt(t, find.text('Submit for verification'));
      expect(_sent, hasLength(1));
      expect(_sent.single.fields, {
        'phone': '+250788345678',
        'vehicleType': 'motorcycle',
        'nationalId': '1199080012345678',
        'licensePlate': 'RA 123 A',
      });
      expect(_calls.where((c) => c.path == AppEndpoints.profile), isNotEmpty, reason: 'the account is re-read to pick up "pending"');
      await closeOrderSocket(t);
    });

    testWidgets("a bicycle application carries no plate", (t) async {
      await open(t);
      await toDocs(t, vehicle: 'Bicycle');
      await tapIt(t, find.text('Take photo').first);
      await tapIt(t, find.text('Take photo').last);
      await tapIt(t, find.text('Submit for verification'));
      expect(_sent.single.fields.containsKey('licensePlate'), isFalse);
      await closeOrderSocket(t);
    });

    testWidgets("the server's refusal is shown and nothing is lost", (t) async {
      _sendError = DioException(
        requestOptions: RequestOptions(path: '/x'),
        response: Response(requestOptions: RequestOptions(path: '/x'), statusCode: 400, data: {'message': 'Your application is already pending review'}),
        type: DioExceptionType.badResponse,
      );
      await open(t);
      await toDocs(t);
      await tapIt(t, find.text('Take photo').first);
      await tapIt(t, find.text('Take photo').last);
      await tapIt(t, find.text('Submit for verification'));
      expect(find.text('Your application is already pending review'), findsOneWidget);
      expect(find.text('Submit for verification'), findsOneWidget);
      await closeOrderSocket(t);
    });
  });

  group('status', () {
    testWidgets('pending: reference, vehicle, time and how to reach support', (t) async {
      await open(t, u: user(status: 'pending', details: {'vehicleType': 'motorcycle', 'licensePlate': 'RA 123 A', 'appliedAt': kNow.toUtc().toIso8601String()}));
      expect(find.text('Application pending review'), findsOneWidget);
      expect(find.text('We will notify you in the app once reviewed.'), findsOneWidget);
      expect(find.text('#RDR-5192'), findsOneWidget);
      expect(find.text('Motorcycle • RA 123 A'), findsOneWidget);
      expect(find.textContaining('Today,'), findsOneWidget);
      await tapIt(t, find.text('Back to home'));
      expect(_nav.last, '/home');
      await closeOrderSocket(t);
    });

    testWidgets('not approved: the reviewer message, and Update my details reopens the steps', (t) async {
      await open(t, u: user(status: 'rejected', details: {'vehicleType': 'bicycle', 'rejectedReason': 'Please upload a clearer photo of your National ID.'}));
      expect(find.text('Application not approved'), findsOneWidget);
      expect(find.text('“Please upload a clearer photo of your National ID.”'), findsOneWidget);
      await tapIt(t, find.text('Update my details'));
      expect(find.text('Step 1 of 3'), findsOneWidget);
      // The vehicle is remembered.
      await tapIt(t, find.text('Continue to Step 2'));
      expect(find.text('Step 2 of 3'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('approved: opens the rider home (adding the role if needed)', (t) async {
      _override = (o) async => o.path == AppEndpoints.addRole
          ? const FakeResponse(200, {
              'user': {
                '_id': 'u1',
                'firstName': 'Ama',
                'lastName': 'K',
                'email': 'a@b.rw',
                'roles': ['consumer', 'rider'],
                'activeRole': 'rider',
                'riderStatus': 'approved',
              }
            })
          : null;
      await open(t, u: user(status: 'approved'));
      expect(find.text("You're approved!"), findsOneWidget);
      await tapIt(t, find.text('Open rider home'));
      expect(_nav.last, '/rider/dashboard');
      await closeOrderSocket(t);
    });
  });

  group('layout', () {
    final states = <String, AppUser Function()>{
      'landing': () => user(),
      'pending': () => user(status: 'pending', details: {'vehicleType': 'motorcycle', 'licensePlate': 'RA 123 A', 'appliedAt': kNow.toUtc().toIso8601String()}),
      'not approved': () => user(status: 'rejected', details: {'rejectedReason': 'Please upload a clearer photo of your National ID. The ID number was obscured by glare. ' * 3}),
      'approved': () => user(status: 'approved'),
    };
    for (final e in states.entries) {
      for (final size in phoneSizes.entries) {
        for (final scale in const [1.0, 1.3]) {
          testWidgets('${e.key} @ ${size.key} text x$scale', (t) async {
            await open(t, u: e.value(), size: Size(size.value.width, 3000), scale: scale);
            final ex = t.takeException();
            if (ex != null) fail(ex is FlutterError ? ex.toStringDeep() : '$ex');
            await closeOrderSocket(t);
          });
        }
      }
    }

    for (final size in phoneSizes.entries) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets('step 2 with errors @ ${size.key} text x$scale', (t) async {
          await open(t, size: Size(size.value.width, 3000), scale: scale);
          await tapIt(t, find.text('Become a rider'));
          await tapIt(t, find.text('Motorcycle'));
          await tapIt(t, find.text('Continue to Step 2'));
          await tapIt(t, find.text('Continue to Step 3'));
          final ex = t.takeException();
          if (ex != null) fail(ex is FlutterError ? ex.toStringDeep() : '$ex');
          await closeOrderSocket(t);
        });

        testWidgets('step 3 with errors and a long file name @ ${size.key} text x$scale', (t) async {
          _nextDoc = const PickedDoc(path: '/tmp/x.jpg', name: 'national_id_front_and_back_scan_final_version_2026_high_resolution.jpg', bytes: 1887436);
          await open(t, size: Size(size.value.width, 3000), scale: scale);
          await tapIt(t, find.text('Become a rider'));
          await tapIt(t, find.text('Motorcycle'));
          await tapIt(t, find.text('Continue to Step 2'));
          await t.enterText(find.byType(TextField).at(0), '1199080012345678');
          await t.enterText(find.byType(TextField).at(1), 'RA 123 A');
          await settle(t);
          await tapIt(t, find.text('Continue to Step 3'));
          await tapIt(t, find.text('Take photo').first);
          await tapIt(t, find.text('Submit for verification'));
          final ex = t.takeException();
          if (ex != null) fail(ex is FlutterError ? ex.toStringDeep() : '$ex');
          await closeOrderSocket(t);
        });
      }
    }
  });
}
