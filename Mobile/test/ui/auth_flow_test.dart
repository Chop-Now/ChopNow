import 'package:chopnow/ui/widgets/cn_shop_pin.dart';
import 'package:chopnow/core/api/api_client.dart';
import 'package:chopnow/core/api/api_endpoints.dart';
import 'package:chopnow/core/services/auth_service.dart';
import 'package:chopnow/core/utils/app_features.dart';
import 'package:chopnow/core/services/socket_service.dart';
import 'package:chopnow/features/auth/choose_role_screen.dart';
import 'package:chopnow/features/auth/customer_account_screen.dart';
import 'package:chopnow/features/auth/email_verified_screen.dart';
import 'package:chopnow/features/auth/forgot_password_screen.dart';
import 'package:chopnow/features/auth/login_screen.dart';
import 'package:chopnow/features/auth/vendor_business_screen.dart';
import 'package:chopnow/features/auth/vendor_location_screen.dart';
import 'package:chopnow/features/auth/verify_email_screen.dart';
import 'package:chopnow/ui/widgets/cn_password_widgets.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_dio_adapter.dart';
import '../helpers/fake_firebase.dart';
import '../helpers/fake_secure_storage.dart';
import '../helpers/load_fonts.dart';
import '../helpers/screen_harness.dart';

/// Tall enough that a whole form is on screen, so behaviour tests never fail
/// on "tapped something scrolled out of view". Layout at real phone sizes is
/// covered by auth_layout_test.dart.
const Size _tall = Size(390, 2400);

late FakeHandler _handler;
final List<RequestOptions> _calls = [];

Map<String, dynamic> _userJson({
  String email = 'ama@chopnow.rw',
  String activeRole = 'consumer',
  List<String> roles = const ['consumer'],
  bool verified = false,
}) =>
    {
      '_id': 'u1',
      'firstName': 'Ama',
      'lastName': 'Kalisa',
      'email': email,
      'roles': roles,
      'activeRole': activeRole,
      'addresses': [],
      'emailVerified': verified,
    };

Map<String, dynamic> _session({
  String email = 'ama@chopnow.rw',
  String activeRole = 'consumer',
  List<String> roles = const ['consumer'],
  bool verified = false,
}) =>
    {
      'token': 'access-1',
      'refreshToken': 'refresh-1',
      'user': _userJson(
        email: email,
        activeRole: activeRole,
        roles: roles,
        verified: verified,
      ),
    };

List<String> get _paths => _calls.map((c) => c.path).toList();

Future<void> _settle(WidgetTester t) async {
  // Not pumpAndSettle: screens with a running countdown never go idle.
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
  // One more frame so a route change started by the response has been built.
  await t.pump(const Duration(milliseconds: 50));
}

/// Signing in opens the real Socket.IO client, which keeps a 20 second
/// connection timer. Close it and let that timer run out, so the test ends
/// with nothing pending.
void testAuth(String description, Future<void> Function(WidgetTester) body) {
  testWidgets(description, (tester) async {
    await body(tester);
    SocketService().disconnect();
    await tester.pump(const Duration(seconds: 21));
  });
}

Future<void> _enter(WidgetTester t, int index, String text) async {
  final f = find.byType(TextField).at(index);
  await t.ensureVisible(f);
  await t.pump();
  await t.enterText(f, text);
  await t.pump();
}

Future<void> _tapText(WidgetTester t, String text, {int index = 0}) async {
  final f = find.text(text).at(index);
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await _settle(t);
}

Future<void> _pumpApp(
  WidgetTester tester, {
  required Widget screen,
  List<String> marks = const [],
  double textScale = 1,
  Size size = _tall,
}) async {
  useSurface(tester, size);
  await tester.pumpWidget(
    hostScreen(
      initial: '/screen',
      screens: {'/screen': screen},
      marks: marks,
      textScale: textScale,
    ),
  );
  await _settle(tester);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(loadBrandFonts);

  setUp(() {
    installFakeFirebase();
    FakeSecureStorage.install();
    _calls.clear();
    _handler = (o) => throw StateError('Unstubbed request: ${o.method} ${o.path}');
    ApiClient.instance.httpClientAdapter = FakeHttpClientAdapter((o) {
      _calls.add(o);
      return _handler(o);
    });
  });
  tearDown(FakeSecureStorage.uninstall);

  // ───────────────────────── Choose role ─────────────────────────
  group('Choose role', () {
    testAuth('customer is preselected and Continue opens the account form',
        (tester) async {
      await _pumpApp(
        tester,
        screen: const ChooseRoleScreen(),
        marks: const ['/auth/register/account'],
      );
      expect(find.text('CHOOSE HOW YOU\nWILL USE CHOPNOW.'), findsOneWidget);
      expect(find.text('Customer'), findsOneWidget);
      expect(find.text('Vendor'), findsOneWidget);
      // The rider app is not in this build: only customer and vendor are offered.
      expect(find.text('Rider'), findsNothing);

      await _tapText(tester, 'Continue');
      expect(find.text('ROUTE:/auth/register/account'), findsOneWidget);
    });

    testAuth('Rider is offered only when the rider app is switched on',
        (tester) async {
      AppFeatures.setRiderApp(true);
      addTearDown(() => AppFeatures.setRiderApp(false));
      await _pumpApp(
        tester,
        screen: const ChooseRoleScreen(),
        marks: const ['/auth/register/account'],
      );
      expect(find.text('Rider'), findsOneWidget);
    });

    testAuth('Vendor goes to the vendor form', (tester) async {
      await _pumpApp(
        tester,
        screen: const ChooseRoleScreen(),
        marks: const ['/auth/register/vendor'],
      );
      await _tapText(tester, 'Vendor');
      await _tapText(tester, 'Continue');
      expect(find.text('ROUTE:/auth/register/vendor'), findsOneWidget);
    });

    testAuth('"Log in" goes to login', (tester) async {
      await _pumpApp(
        tester,
        screen: const ChooseRoleScreen(),
        marks: const ['/auth/login'],
      );
      await _tapText(tester, 'Log in');
      expect(find.text('ROUTE:/auth/login'), findsOneWidget);
    });
  });

  // ───────────────────────── Customer account ─────────────────────────
  group('Customer account', () {
    Future<void> fill(WidgetTester t,
        {String password = 'Chop1234', String confirm = 'Chop1234'}) async {
      await _enter(t, 0, 'Ama');
      await _enter(t, 1, 'Kalisa');
      await _enter(t, 2, 'ama@chopnow.rw');
      await _enter(t, 3, password);
      await _enter(t, 4, confirm);
    }

    testAuth('an empty form shows every problem and sends nothing',
        (tester) async {
      await _pumpApp(tester, screen: const CustomerAccountScreen());
      await _tapText(tester, 'Create account');

      expect(find.text('Please enter your first name.'), findsOneWidget);
      expect(find.text('Please enter your last name.'), findsOneWidget);
      expect(find.text('Please enter your email address.'), findsOneWidget);
      expect(find.text('Please enter a password.'), findsOneWidget);
      expect(find.text('Please agree to the terms to continue.'), findsOneWidget);
      expect(_calls, isEmpty);
    });

    testAuth('a weak password and a mismatch are explained', (tester) async {
      await _pumpApp(tester, screen: const CustomerAccountScreen());
      await fill(tester, password: 'short', confirm: 'different');
      await tester.tap(find.byType(CnCheckBox));
      await tester.pump();
      await _tapText(tester, 'Create account');

      expect(find.text('Use at least 8 characters.'), findsOneWidget);
      expect(find.text('The passwords do not match.'), findsOneWidget);
      expect(_calls, isEmpty);
    });

    testAuth('a new account goes to verify-email and sends the right body',
        (tester) async {
      _handler = (o) => FakeResponse(201, _session());
      await _pumpApp(
        tester,
        screen: const CustomerAccountScreen(),
        marks: const ['/auth/verify-email', '/home'],
      );
      await fill(tester);
      await tester.tap(find.byType(CnCheckBox));
      await tester.pump();
      await _tapText(tester, 'Create account');
      await tester.pump(const Duration(seconds: 1));

      expect(_paths, [AppEndpoints.register]);
      final body = _calls.single.data as Map;
      expect(body['firstName'], 'Ama');
      expect(body['lastName'], 'Kalisa');
      expect(body['email'], 'ama@chopnow.rw');
      expect(body['password'], 'Chop1234');
      expect(body.containsKey('phone'), isFalse);
      expect(find.text('ROUTE:/auth/verify-email'), findsOneWidget);
    });

    testAuth('an already verified account skips the verify screen',
        (tester) async {
      _handler = (o) => FakeResponse(201, _session(verified: true));
      await _pumpApp(
        tester,
        screen: const CustomerAccountScreen(),
        marks: const ['/auth/verify-email', '/home'],
      );
      await fill(tester);
      await tester.tap(find.byType(CnCheckBox));
      await tester.pump();
      await _tapText(tester, 'Create account');
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('ROUTE:/home'), findsOneWidget);
    });

    testAuth('a rider signs up, gets the rider role and is sent to the '
        'rider form', (tester) async {
      _handler = (o) {
        if (o.path == AppEndpoints.register) {
          return FakeResponse(201, _session(verified: true));
        }
        if (o.path == AppEndpoints.addRole) {
          return FakeResponse(200, {
            'user': _userJson(
              roles: ['consumer', 'rider'],
              activeRole: 'rider',
              verified: true,
            ),
          });
        }
        throw StateError('Unexpected ${o.path}');
      };
      await _pumpApp(
        tester,
        screen: const CustomerAccountScreen(role: 'rider'),
        marks: const ['/become-rider', '/home'],
      );
      await fill(tester);
      await tester.tap(find.byType(CnCheckBox));
      await tester.pump();
      await _tapText(tester, 'Create account');
      await tester.pump(const Duration(seconds: 1));

      expect(_paths, [AppEndpoints.register, AppEndpoints.addRole]);
      expect(_calls.last.data, {'role': 'rider', 'switchToNew': true});
      expect(find.text('ROUTE:/become-rider'), findsOneWidget);
    });

    testAuth("the server's refusal is shown in a banner", (tester) async {
      _handler = (o) =>
          const FakeResponse(409, {'message': 'Email already in use'});
      await _pumpApp(tester, screen: const CustomerAccountScreen());
      await fill(tester);
      await tester.tap(find.byType(CnCheckBox));
      await tester.pump();
      await _tapText(tester, 'Create account');
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('Email already in use'), findsOneWidget);
    });
  });

  // ───────────────────────── Vendor step 1 ─────────────────────────
  group('Vendor step 1', () {
    testAuth('empty form shows all problems and does not continue',
        (tester) async {
      await _pumpApp(
        tester,
        screen: const VendorBusinessScreen(),
        marks: const ['/auth/register/vendor/location'],
      );
      expect(find.text('STEP 1 OF 2'), findsOneWidget);
      await _tapText(tester, 'Continue to Step 2');

      expect(find.text('Please enter your business name.'), findsOneWidget);
      expect(find.text('Please enter a first and last name.'), findsOneWidget);
      expect(find.text('Please enter a phone number.'), findsOneWidget);
      expect(find.text('Please choose your business type.'), findsOneWidget);
      expect(find.text('ROUTE:/auth/register/vendor/location'), findsNothing);
    });

    testAuth('a non-Rwandan phone number is refused', (tester) async {
      await _pumpApp(tester, screen: const VendorBusinessScreen());
      await _enter(tester, 0, 'Brioche Bakery');
      await _enter(tester, 1, 'Jean-Paul');
      await _enter(tester, 2, 'Habimana');
      await _enter(tester, 3, '123');
      await _tapText(tester, 'Bakery');
      await _tapText(tester, 'Continue to Step 2');
      expect(
        find.text('Enter a Rwandan mobile number, like 788 000 000.'),
        findsOneWidget,
      );
    });

    testAuth('a complete form continues to step 2', (tester) async {
      await _pumpApp(
        tester,
        screen: const VendorBusinessScreen(),
        marks: const ['/auth/register/vendor/location'],
      );
      await _enter(tester, 0, 'Brioche Bakery');
      await _enter(tester, 1, 'Jean-Paul');
      await _enter(tester, 2, 'Habimana');
      await _enter(tester, 3, '788 450 120');
      await _tapText(tester, 'Bakery');
      await _tapText(tester, 'Continue to Step 2');
      expect(find.text('ROUTE:/auth/register/vendor/location'), findsOneWidget);
    });
  });

  // ───────────────────────── Vendor step 2 ─────────────────────────
  group('Vendor step 2', () {
    const draft = VendorDraft(
      businessName: 'Brioche Bakery',
      firstName: 'Jean-Paul',
      lastName: 'Habimana',
      phone: '+250788450120',
      type: 'bakery',
    );

    Future<ShopFix> gps() async => const ShopFix(
          coordinates: [30.1, -1.95],
          address: 'KG 9 Ave, Nyarutarama',
        );

    Future<List<double>?> found(String _) async => [30.0912, -1.9301];

    FakeHandler happyPath({bool verified = false}) => (o) {
          if (o.path == AppEndpoints.register) {
            return FakeResponse(201, _session(verified: verified));
          }
          if (o.path == AppEndpoints.addRole) {
            return FakeResponse(200, {
              'user': _userJson(
                roles: ['consumer', 'business_owner'],
                activeRole: 'business_owner',
                verified: verified,
              ),
            });
          }
          if (o.path == AppEndpoints.businesses) {
            return const FakeResponse(201, {
              '_id': 'b1',
              'name': 'Brioche Bakery',
              'type': 'bakery',
            });
          }
          throw StateError('Unexpected ${o.path}');
        };

    Future<void> fillAccount(WidgetTester t) async {
      await _enter(t, 0, 'KG 674 St, Kimironko');
      await _enter(t, 1, 'bakery@chopnow.rw');
      await _enter(t, 2, 'Chop1234');
      await _enter(t, 3, 'Chop1234');
    }

    Widget screen({
      ShopLocator? locate,
      ShopGeocoder? geocode,
    }) =>
        VendorLocationScreen(
          draft: draft,
          locate: locate ?? gps,
          geocode: geocode ?? found,
        );

    testAuth('an empty form shows problems and sends nothing',
        (tester) async {
      await _pumpApp(tester, screen: screen());
      expect(find.text('STEP 2 OF 2 \u00b7 FINAL STEP'), findsOneWidget);
      await _tapText(tester, 'Create vendor account');

      expect(find.text('Please enter your shop address.'), findsOneWidget);
      expect(find.text('Please enter your business email.'), findsOneWidget);
      expect(find.text('Please enter a password.'), findsOneWidget);
      expect(_calls, isEmpty);
    });

    testAuth('"Use my current location" fills the address', (tester) async {
      await _pumpApp(tester, screen: screen());
      await _tapText(tester, 'Use my current location');

      // The address field now holds the place the phone found.
      expect(find.text('KG 9 Ave, Nyarutarama'), findsWidgets);
    });

    testAuth('a refused location is explained, the form still works',
        (tester) async {
      await _pumpApp(
        tester,
        screen: screen(
          locate: () async => throw const LocationUnavailable(
            'Location is turned off. Turn it on, or type your address below.',
          ),
        ),
      );
      await _tapText(tester, 'Use my current location');
      expect(
        find.text(
          'Location is turned off. Turn it on, or type your address below.',
        ),
        findsOneWidget,
      );
    });

    testAuth('creates the account, the vendor role and the shop with the '
        'looked-up location', (tester) async {
      _handler = happyPath();
      await _pumpApp(
        tester,
        screen: screen(),
        marks: const ['/auth/verify-email', '/business/dashboard'],
      );
      await fillAccount(tester);
      await _tapText(tester, 'Create vendor account');
      await tester.pump(const Duration(seconds: 1));

      expect(_paths, [
        AppEndpoints.register,
        AppEndpoints.addRole,
        AppEndpoints.businesses,
      ]);

      final register = _calls[0].data as Map;
      expect(register['firstName'], 'Jean-Paul');
      expect(register['lastName'], 'Habimana');
      expect(register['email'], 'bakery@chopnow.rw');
      expect(register['phone'], '+250788450120');

      // A vendor must land on the vendor side, not stay a customer.
      expect(_calls[1].data, {'role': 'business_owner', 'switchToNew': true});

      final shop = _calls[2].data as Map;
      expect(shop['name'], 'Brioche Bakery');
      expect(shop['type'], 'bakery');
      expect(shop['contact'], {
        'email': 'ama@chopnow.rw',
        'phone': '+250788450120',
      });
      final address = shop['address'] as Map;
      expect(address['street'], 'KG 674 St, Kimironko');
      expect(address['city'], 'Kigali');
      expect(address['location'], {
        'type': 'Point',
        'coordinates': [30.0912, -1.9301],
      });

      expect(find.text('ROUTE:/auth/verify-email'), findsOneWidget);
    });

    testAuth('a verified owner goes straight to the dashboard',
        (tester) async {
      _handler = happyPath(verified: true);
      await _pumpApp(
        tester,
        screen: screen(),
        marks: const ['/auth/verify-email', '/business/dashboard'],
      );
      await fillAccount(tester);
      await _tapText(tester, 'Create vendor account');
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('ROUTE:/business/dashboard'), findsOneWidget);
    });

    testAuth('never invents a location when the address cannot be found',
        (tester) async {
      _handler = happyPath();
      await _pumpApp(
        tester,
        screen: screen(geocode: (_) async => null),
        marks: const ['/auth/verify-email'],
      );
      await fillAccount(tester);
      await _tapText(tester, 'Create vendor account');
      await tester.pump(const Duration(seconds: 1));

      final address = (_calls.last.data as Map)['address'] as Map;
      expect(address.containsKey('location'), isFalse);
      expect(address['street'], 'KG 674 St, Kimironko');
    });

    testAuth('uses the phone\'s GPS point when the address was not edited',
        (tester) async {
      _handler = happyPath();
      await _pumpApp(
        tester,
        screen: screen(
          geocode: (_) async => throw StateError('should not look up'),
        ),
        marks: const ['/auth/verify-email'],
      );
      await _tapText(tester, 'Use my current location');
      await _enter(tester, 1, 'bakery@chopnow.rw');
      await _enter(tester, 2, 'Chop1234');
      await _enter(tester, 3, 'Chop1234');
      await _tapText(tester, 'Create vendor account');
      await tester.pump(const Duration(seconds: 1));

      final address = (_calls.last.data as Map)['address'] as Map;
      expect(address['location'], {
        'type': 'Point',
        'coordinates': [30.1, -1.95],
      });
    });

    testAuth('tapping the map moves the pin, and that point is what the shop gets',
        (tester) async {
      _handler = happyPath();
      await _pumpApp(
        tester,
        screen: screen(
          geocode: (_) async => throw StateError('should not look up'),
        ),
        marks: const ['/auth/verify-email'],
      );
      // No pin until a spot is chosen.
      expect(find.text('Pin appears here'), findsOneWidget);
      await tester.tap(find.byType(FlutterMap));
      await tester.pump(const Duration(milliseconds: 600)); // the map waits for a double tap
      expect(find.text('Tap the map to move the pin'), findsOneWidget);
      expect(find.byType(CnShopPin), findsOneWidget);

      await fillAccount(tester);
      await _tapText(tester, 'Create vendor account');
      await tester.pump(const Duration(seconds: 1));

      final address = (_calls.last.data as Map)['address'] as Map;
      final point = (address['location'] as Map)['coordinates'] as List;
      // The middle of the map is Kigali.
      expect(point[0], closeTo(30.06, 0.05));
      expect(point[1], closeTo(-1.94, 0.05));
    });

    testAuth('a refused sign-up shows the reason and makes no shop',
        (tester) async {
      _handler = (o) =>
          const FakeResponse(409, {'message': 'Email already in use'});
      await _pumpApp(tester, screen: screen());
      await fillAccount(tester);
      await _tapText(tester, 'Create vendor account');
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('Email already in use'), findsOneWidget);
      expect(_paths, [AppEndpoints.register]);
    });

    testAuth('if the shop fails after the account exists, retry only saves '
        'the shop (no second sign-up)', (tester) async {
      var shopAttempts = 0;
      final ok = happyPath();
      _handler = (o) {
        if (o.path == AppEndpoints.businesses && ++shopAttempts == 1) {
          return const FakeResponse(500, {'message': 'Server busy'});
        }
        return ok(o);
      };
      await _pumpApp(
        tester,
        screen: screen(),
        marks: const ['/auth/verify-email'],
      );
      await fillAccount(tester);
      await _tapText(tester, 'Create vendor account');
      await tester.pump(const Duration(seconds: 1));

      expect(find.textContaining('Your account is ready'), findsOneWidget);
      expect(find.text('Save my shop'), findsOneWidget);

      await _tapText(tester, 'Save my shop');
      await tester.pump(const Duration(seconds: 1));

      expect(_paths.where((p) => p == AppEndpoints.register).length, 1);
      expect(_paths.where((p) => p == AppEndpoints.businesses).length, 2);
      expect(find.text('ROUTE:/auth/verify-email'), findsOneWidget);
    });
  });

  // ───────────────────────── Login ─────────────────────────
  group('Login', () {
    const marks = [
      '/home',
      '/business/dashboard',
      '/rider/dashboard',
      '/auth/verify-email',
      '/auth/forgot-password',
      '/auth/register',
    ];

    testAuth('shows the design: heading, Google, fields, links',
        (tester) async {
      await _pumpApp(tester, screen: const LoginScreen(), marks: marks);
      expect(find.text('WELCOME BACK'), findsOneWidget);
      expect(find.text('Continue with Google'), findsOneWidget);
      expect(find.text('Email'), findsOneWidget);
      expect(find.text('Password'), findsOneWidget);
      expect(find.text('Forgot password?'), findsOneWidget);
      expect(find.text('Log in'), findsOneWidget);
      expect(find.text('Create account'), findsOneWidget);
    });

    testAuth('empty and malformed input is explained, nothing is sent',
        (tester) async {
      await _pumpApp(tester, screen: const LoginScreen(), marks: marks);
      await _tapText(tester, 'Log in');
      expect(find.text('Please enter your email address.'), findsOneWidget);
      expect(find.text('Please enter your password.'), findsOneWidget);

      await _enter(tester, 0, 'not-an-email');
      await _tapText(tester, 'Log in');
      expect(
        find.text('Enter a valid email, like name@example.com.'),
        findsOneWidget,
      );
      expect(_calls, isEmpty);
    });

    testAuth('wrong credentials use the design wording', (tester) async {
      _handler = (o) => const FakeResponse(401, {
            'message': 'Invalid email or password. If you signed up with '
                'Google, use "Continue with Google".',
          });
      await _pumpApp(tester, screen: const LoginScreen(), marks: marks);
      await _enter(tester, 0, 'ama@chopnow.rw');
      await _enter(tester, 1, 'Wrong1234');
      await _tapText(tester, 'Log in');
      await tester.pump(const Duration(seconds: 1));

      expect(
        find.textContaining('Incorrect email or password. Please try again.'),
        findsOneWidget,
      );
      // Typing again clears it.
      await _enter(tester, 1, 'Wrong12345');
      expect(find.textContaining('Incorrect email or password'), findsNothing);
    });

    testAuth('other failures are a notice above the button, not a field '
        'error', (tester) async {
      _handler = (o) =>
          const FakeResponse(429, {'message': 'Too many attempts. Try later.'});
      await _pumpApp(tester, screen: const LoginScreen(), marks: marks);
      await _enter(tester, 0, 'ama@chopnow.rw');
      await _enter(tester, 1, 'Chop1234');
      await _tapText(tester, 'Log in');
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('Too many attempts. Try later.'), findsOneWidget);
      expect(find.textContaining('Incorrect email or password'), findsNothing);
    });

    for (final c in const [
      ('consumer', '/home'),
      ('business_owner', '/business/dashboard'),
      // The rider app is not in this build: a rider account lands on the customer home.
      ('rider', '/home'),
    ]) {
      testAuth('a ${c.$1} lands on ${c.$2}', (tester) async {
        _handler = (o) => FakeResponse(
              200,
              _session(activeRole: c.$1, roles: ['consumer', c.$1]),
            );
        await _pumpApp(tester, screen: const LoginScreen(), marks: marks);
        await _enter(tester, 0, 'ama@chopnow.rw');
        await _enter(tester, 1, 'Chop1234');
        await _tapText(tester, 'Log in');
        await tester.pump(const Duration(seconds: 1));

        final body = _calls.first.data as Map;
        expect(body, {'email': 'ama@chopnow.rw', 'password': 'Chop1234'});
        expect(find.text('ROUTE:${c.$2}'), findsOneWidget);
      });
    }

    testAuth('with the rider app switched on, a rider lands on the rider home',
        (tester) async {
      AppFeatures.setRiderApp(true);
      addTearDown(() => AppFeatures.setRiderApp(false));
      _handler = (o) => FakeResponse(
            200,
            _session(activeRole: 'rider', roles: ['consumer', 'rider']),
          );
      await _pumpApp(tester, screen: const LoginScreen(), marks: marks);
      await _enter(tester, 0, 'ama@chopnow.rw');
      await _enter(tester, 1, 'Chop1234');
      await _tapText(tester, 'Log in');
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('ROUTE:/rider/dashboard'), findsOneWidget);
    });

    testAuth('an unverified email is sent to the verify screen',
        (tester) async {
      _handler = (o) => const FakeResponse(403, {
            'message': 'Please verify your email address before logging in.',
            'code': 'EMAIL_NOT_VERIFIED',
            'email': 'ama@chopnow.rw',
          });
      await _pumpApp(tester, screen: const LoginScreen(), marks: marks);
      await _enter(tester, 0, 'ama@chopnow.rw');
      await _enter(tester, 1, 'Chop1234');
      await _tapText(tester, 'Log in');
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('ROUTE:/auth/verify-email'), findsOneWidget);
    });

    testAuth('Forgot password and Create account navigate', (tester) async {
      await _pumpApp(tester, screen: const LoginScreen(), marks: marks);
      await _tapText(tester, 'Forgot password?');
      expect(find.text('ROUTE:/auth/forgot-password'), findsOneWidget);
    });

    testAuth('Create account opens the role chooser', (tester) async {
      await _pumpApp(tester, screen: const LoginScreen(), marks: marks);
      await _tapText(tester, 'Create account');
      expect(find.text('ROUTE:/auth/register'), findsOneWidget);
    });
  });

  // ───────────────────────── Forgot password ─────────────────────────
  group('Forgot password', () {
    Future<void> toCodeStep(WidgetTester t) async {
      _handler = (o) => const FakeResponse(200, {'message': 'ok'});
      await _enter(t, 0, 'ama@chopnow.rw');
      await _tapText(t, 'Send code');
    }

    testAuth('step 1 rejects a bad email', (tester) async {
      await _pumpApp(
        tester,
        screen: const ForgotPasswordScreen(),
        marks: const ['/auth/login'],
      );
      expect(find.text('RESET YOUR\nPASSWORD.'), findsOneWidget);
      await _enter(tester, 0, 'nope');
      await _tapText(tester, 'Send code');
      expect(
        find.text('Please enter a valid email address.'),
        findsOneWidget,
      );
      expect(_calls, isEmpty);
    });

    testAuth('an email typed on the login screen is carried over',
        (tester) async {
      await _pumpApp(
        tester,
        screen: const ForgotPasswordScreen(initialEmail: 'ama@chopnow.rw'),
      );
      expect(find.text('ama@chopnow.rw'), findsOneWidget);
    });

    testAuth('Send code posts the email and shows the code step',
        (tester) async {
      await _pumpApp(tester, screen: const ForgotPasswordScreen());
      await toCodeStep(tester);

      expect(_calls.single.path, AppEndpoints.forgotPassword);
      expect(_calls.single.data, {'email': 'ama@chopnow.rw'});
      expect(find.text('STEP 2 OF 3 · ENTER THE CODE'), findsOneWidget);
      expect(find.text('STEP 2 OF 3 · ENTER THE CODE'), findsOneWidget);
      expect(
        find.text('Code sent! Check your inbox for your 6-digit code.'),
        findsOneWidget,
      );
      expect(find.textContaining('0:45'), findsOneWidget);
    });

    testAuth('Verify code with fewer than 6 digits asks for all six',
        (tester) async {
      await _pumpApp(tester, screen: const ForgotPasswordScreen());
      await toCodeStep(tester);
      await _enter(tester, 0, '123');
      await _tapText(tester, 'Verify code');
      expect(find.text('Please enter the 6-digit code.'), findsOneWidget);
      expect(_paths, [AppEndpoints.forgotPassword]);
    });

    testAuth('a wrong code is reported and stays on the step',
        (tester) async {
      await _pumpApp(tester, screen: const ForgotPasswordScreen());
      await toCodeStep(tester);
      _handler = (o) => const FakeResponse(
          400, {'message': 'Invalid or expired verification code'});
      await _enter(tester, 0, '111111');
      await tester.pump(const Duration(seconds: 1));

      expect(_calls.last.path, AppEndpoints.verifyResetOtp);
      expect(_calls.last.data, {'email': 'ama@chopnow.rw', 'otp': '111111'});
      expect(
        find.text('Invalid or expired verification code'),
        findsOneWidget,
      );
      expect(find.text('STEP 2 OF 3 · ENTER THE CODE'), findsOneWidget);
    });

    testAuth('the countdown ends and the code can be sent again',
        (tester) async {
      await _pumpApp(tester, screen: const ForgotPasswordScreen());
      await toCodeStep(tester);
      expect(find.text('Resend code'), findsNothing);

      await tester.pump(const Duration(seconds: 46));
      expect(find.text('Resend code'), findsOneWidget);

      await _tapText(tester, 'Resend code');
      expect(_paths.where((p) => p == AppEndpoints.forgotPassword).length, 2);
      expect(
        find.text('A new code is on its way. Check your inbox.'),
        findsOneWidget,
      );
      expect(find.textContaining('0:45'), findsOneWidget);
    });

    testAuth('Change email goes back to step 1', (tester) async {
      await _pumpApp(tester, screen: const ForgotPasswordScreen());
      await toCodeStep(tester);
      await _tapText(tester, 'Change email');
      expect(find.text('RESET YOUR\nPASSWORD.'), findsOneWidget);
    });

    testAuth('full reset: code, new password, success, back to log in',
        (tester) async {
      await _pumpApp(
        tester,
        screen: const ForgotPasswordScreen(),
        marks: const ['/auth/login'],
      );
      await toCodeStep(tester);

      _handler = (o) => const FakeResponse(200, {'message': 'ok'});
      await _enter(tester, 0, '123456');
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('STEP 3 OF 3 · CREATE A NEW PASSWORD'), findsOneWidget);

      // Requirements tick as the password improves.
      await _enter(tester, 0, 'abcdefgh');
      await _enter(tester, 0, 'Abcdefg1');
      final rules = tester.widgetList<CnRuleRow>(find.byType(CnRuleRow));
      expect(rules.every((r) => r.met), isTrue);

      // A mismatch is flagged live.
      await _enter(tester, 1, 'Abcdefg2');
      expect(find.text('Passwords do not match yet'), findsOneWidget);

      await _enter(tester, 1, 'Abcdefg1');
      expect(find.text('Passwords do not match yet'), findsNothing);
      await _tapText(tester, 'Update password');
      await tester.pump(const Duration(seconds: 1));

      expect(_calls.last.path, AppEndpoints.resetPassword);
      expect(_calls.last.data, {
        'email': 'ama@chopnow.rw',
        'otp': '123456',
        'newPassword': 'Abcdefg1',
      });
      expect(find.text('PASSWORD RESET.'), findsOneWidget);
      expect(
        find.text('You can now log in with your new password.'),
        findsOneWidget,
      );

      await _tapText(tester, 'Back to log in');
      expect(find.text('ROUTE:/auth/login'), findsOneWidget);
    });

    testAuth('a password the server would refuse is stopped here',
        (tester) async {
      await _pumpApp(tester, screen: const ForgotPasswordScreen());
      await toCodeStep(tester);
      await _enter(tester, 0, '123456');
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(milliseconds: 400));

      // No lowercase letter: the server rejects it, so the button stays
      // inactive and the checklist shows the missing rule.
      await _enter(tester, 0, 'ABCDEFG1');
      await _enter(tester, 1, 'ABCDEFG1');
      final before = _calls.length;
      await _tapText(tester, 'Update password');
      final rows =
          tester.widgetList<CnRuleRow>(find.byType(CnRuleRow)).toList();
      expect(rows.map((r) => r.text),
          contains('A lowercase letter'));
      expect(rows.singleWhere((r) => !r.met).text, 'A lowercase letter');
      expect(_calls.length, before);

      // Fixing it turns the button on.
      await _enter(tester, 0, 'Abcdefg1');
      await _enter(tester, 1, 'Abcdefg1');
      _handler = (o) => const FakeResponse(200, {'message': 'ok'});
      await _tapText(tester, 'Update password');
      await tester.pump(const Duration(seconds: 1));
      expect(_calls.last.path, AppEndpoints.resetPassword);
    });

    testAuth('an expired code at the last step shows the server message',
        (tester) async {
      await _pumpApp(tester, screen: const ForgotPasswordScreen());
      await toCodeStep(tester);
      await _enter(tester, 0, '123456');
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(milliseconds: 400));

      _handler = (o) => const FakeResponse(
          400, {'message': 'Invalid or expired reset token/code'});
      await _enter(tester, 0, 'Abcdefg1');
      await _enter(tester, 1, 'Abcdefg1');
      await _tapText(tester, 'Update password');
      await tester.pump(const Duration(seconds: 1));
      expect(
        find.text('Invalid or expired reset token/code'),
        findsOneWidget,
      );
      expect(find.text('Password reset'), findsNothing);
    });
  });

  // ───────────────────────── Verify email ─────────────────────────
  group('Verify email', () {
    const args = VerifyEmailArgs(email: 'ama@chopnow.rw', next: '/home');
    var verified = false;

    Future<void> signIn() async {
      verified = false;
      await AuthService.saveAccessToken('access-1');
      _handler = (o) {
        if (o.path == AppEndpoints.profile) {
          return FakeResponse(200, {'user': _userJson(verified: verified)});
        }
        if (o.path == AppEndpoints.resendVerification) {
          return const FakeResponse(200, {'message': 'sent'});
        }
        throw StateError('Unexpected ${o.path}');
      };
    }

    testAuth('shows the address the link went to', (tester) async {
      await signIn();
      await _pumpApp(
        tester,
        screen: const VerifyEmailScreen(args: args),
        marks: const ['/auth/email-verified', '/home', '/auth/login'],
      );
      expect(find.text('VERIFY YOUR\nEMAIL.'), findsOneWidget);
      expect(find.textContaining('ama@chopnow.rw'), findsOneWidget);
      expect(find.text('I have verified my email'), findsOneWidget);
    });

    testAuth('Resend sends the link and starts a countdown', (tester) async {
      await signIn();
      await _pumpApp(
        tester,
        screen: const VerifyEmailScreen(args: args),
        marks: const ['/auth/email-verified', '/home'],
      );
      await _tapText(tester, 'Resend link now');
      expect(_calls.last.path, AppEndpoints.resendVerification);
      expect(_calls.last.data, {'email': 'ama@chopnow.rw'});
      expect(
        find.text('A new link is on its way. Check your inbox.'),
        findsOneWidget,
      );
      expect(find.text('Resend link in 0:45'), findsOneWidget);
    });

    testAuth('not yet verified: a hint, and no navigation', (tester) async {
      await signIn();
      await _pumpApp(
        tester,
        screen: const VerifyEmailScreen(args: args),
        marks: const ['/auth/email-verified', '/home'],
      );
      await _tapText(tester, 'I have verified my email');
      expect(find.textContaining('We cannot see your verification yet'),
          findsOneWidget);
      expect(find.text('ROUTE:/auth/email-verified'), findsNothing);
    });

    testAuth('verified: moves on to the celebration', (tester) async {
      await signIn();
      await _pumpApp(
        tester,
        screen: const VerifyEmailScreen(args: args),
        marks: const ['/auth/email-verified', '/home'],
      );
      verified = true;
      await _tapText(tester, 'I have verified my email');
      expect(find.text('ROUTE:/auth/email-verified'), findsOneWidget);
    });

    testAuth('Skip for now continues to the app', (tester) async {
      await signIn();
      await _pumpApp(
        tester,
        screen: const VerifyEmailScreen(args: args),
        marks: const ['/auth/email-verified', '/home'],
      );
      await _tapText(tester, 'Skip for now');
      expect(find.text('ROUTE:/home'), findsOneWidget);
    });

    testAuth('signed out: the main button returns to log in',
        (tester) async {
      _handler = (o) => const FakeResponse(200, {'message': 'ok'});
      await _pumpApp(
        tester,
        screen: const VerifyEmailScreen(args: args),
        marks: const ['/auth/login', '/home'],
      );
      expect(find.text('Skip for now'), findsNothing);
      await _tapText(tester, 'Back to log in');
      expect(find.text('ROUTE:/auth/login'), findsOneWidget);
    });
  });

  // ───────────────────────── Email verified ─────────────────────────
  group('Email verified', () {
    testAuth('Continue goes where it was told', (tester) async {
      await _pumpApp(
        tester,
        screen: const EmailVerifiedScreen(next: '/business/dashboard'),
        marks: const ['/business/dashboard'],
      );
      expect(find.text('EMAIL VERIFIED.'), findsOneWidget);
      await _tapText(tester, 'Continue');
      expect(find.text('ROUTE:/business/dashboard'), findsOneWidget);
    });

    testAuth('the close button does the same', (tester) async {
      await _pumpApp(
        tester,
        screen: const EmailVerifiedScreen(),
        marks: const ['/home'],
      );
      await tester.tap(find.text('Dismiss'));
      await _settle(tester);
      expect(find.text('ROUTE:/home'), findsOneWidget);
    });
  });
}
