import 'package:chopnow/core/api/api_client.dart';
import 'package:chopnow/core/services/socket_service.dart';
import 'package:chopnow/features/auth/choose_role_screen.dart';
import 'package:chopnow/features/auth/customer_account_screen.dart';
import 'package:chopnow/features/auth/email_verified_screen.dart';
import 'package:chopnow/features/auth/forgot_password_screen.dart';
import 'package:chopnow/features/auth/login_screen.dart';
import 'package:chopnow/features/auth/vendor_business_screen.dart';
import 'package:chopnow/features/auth/vendor_location_screen.dart';
import 'package:chopnow/features/auth/verify_email_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_dio_adapter.dart';
import '../helpers/fake_firebase.dart';
import '../helpers/fake_secure_storage.dart';
import '../helpers/load_fonts.dart';
import '../helpers/screen_harness.dart';

/// Every sign-up / log-in screen, at every supported phone size and at the
/// largest text size the app allows (130%), including the states most likely
/// to overflow: error messages showing, long addresses, countdowns running.
/// A layout problem surfaces as a Flutter overflow exception, so each case
/// just has to finish without one.

class _Case {
  const _Case(this.name, this.screen, {this.act});

  final String name;
  final Widget screen;
  final Future<void> Function(WidgetTester t)? act;
}

Future<void> _settle(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
  await t.pump(const Duration(milliseconds: 50));
}

Future<void> _tapText(WidgetTester t, String text) async {
  final f = find.text(text).first;
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await _settle(t);
}

Future<void> _enter(WidgetTester t, int index, String text) async {
  final f = find.byType(TextField).at(index);
  await t.ensureVisible(f);
  await t.pump();
  await t.enterText(f, text);
  await t.pump();
}

const _draft = VendorDraft(
  businessName: 'Brioche Bakery',
  firstName: 'Jean-Paul',
  lastName: 'Habimana',
  phone: '+250788450120',
  type: 'bakery',
);

final List<_Case> _cases = [
  const _Case('choose role', ChooseRoleScreen()),
  const _Case('customer account', CustomerAccountScreen()),
  _Case(
    'customer account with errors',
    const CustomerAccountScreen(),
    act: (t) => _tapText(t, 'Create account'),
  ),
  const _Case('rider account', CustomerAccountScreen(role: 'rider')),
  const _Case('vendor step 1', VendorBusinessScreen()),
  _Case(
    'vendor step 1 with errors',
    const VendorBusinessScreen(),
    act: (t) => _tapText(t, 'Continue to Step 2'),
  ),
  _Case(
    'vendor step 1 filled',
    const VendorBusinessScreen(),
    act: (t) async {
      await _enter(t, 0, 'Brioche Bakery Kigali Nyarutarama Branch');
      await _enter(t, 1, 'Jean-Paul Habimana Nshimiyimana');
      await _enter(t, 2, '788 450 120');
      await _tapText(t, 'Supermarket');
    },
  ),
  const _Case('vendor step 2', VendorLocationScreen(draft: _draft)),
  _Case(
    'vendor step 2 with errors',
    const VendorLocationScreen(draft: _draft),
    act: (t) => _tapText(t, 'Create vendor account'),
  ),
  _Case(
    'vendor step 2 with a very long address and a location note',
    VendorLocationScreen(
      draft: _draft,
      locate: () async => throw const LocationUnavailable(
        'Location access is blocked for ChopNow. Allow it in your phone '
        'settings, or type your address below.',
      ),
    ),
    act: (t) async {
      await _enter(
        t,
        0,
        'KG 674 Street, Kimironko Sector, Gasabo District, Kigali City, Rwanda',
      );
      await _tapText(t, 'Use my current location');
    },
  ),
  const _Case('login', LoginScreen()),
  _Case(
    'login wrong credentials',
    const LoginScreen(),
    act: (t) async {
      await _enter(t, 0, 'ama@chopnow.rw');
      await _enter(t, 1, 'Wrong1234');
      await _tapText(t, 'Log in');
      await t.pump(const Duration(seconds: 1));
    },
  ),
  _Case(
    'login with empty fields',
    const LoginScreen(),
    act: (t) => _tapText(t, 'Log in'),
  ),
  const _Case('forgot step 1', ForgotPasswordScreen()),
  _Case(
    'forgot step 2',
    const ForgotPasswordScreen(),
    act: (t) async {
      await _enter(t, 0, 'a.very.long.email.address@subdomain.example-company.com');
      await _tapText(t, 'Send code');
    },
  ),
  _Case(
    'forgot step 2 with a wrong code',
    const ForgotPasswordScreen(),
    act: (t) async {
      await _enter(t, 0, 'ama@chopnow.rw');
      await _tapText(t, 'Send code');
      await _tapText(t, 'Verify code');
    },
  ),
  _Case(
    'forgot step 3',
    const ForgotPasswordScreen(),
    act: (t) async {
      await _enter(t, 0, 'ama@chopnow.rw');
      await _tapText(t, 'Send code');
      await _enter(t, 0, '123456');
      await t.pump(const Duration(seconds: 1));
      await _settle(t);
      await _enter(t, 0, 'Abcdefg1');
      await _enter(t, 1, 'Abcdefg2');
    },
  ),
  _Case(
    'password reset done',
    const ForgotPasswordScreen(),
    act: (t) async {
      await _enter(t, 0, 'ama@chopnow.rw');
      await _tapText(t, 'Send code');
      await _enter(t, 0, '123456');
      await t.pump(const Duration(seconds: 1));
      await _settle(t);
      await _enter(t, 0, 'Abcdefg1');
      await _enter(t, 1, 'Abcdefg1');
      await _tapText(t, 'Update password');
      await t.pump(const Duration(seconds: 1));
    },
  ),
  const _Case(
    'verify email',
    VerifyEmailScreen(
      args: VerifyEmailArgs(
        email: 'a.very.long.email.address@subdomain.example-company.com',
      ),
    ),
  ),
  _Case(
    'verify email after resend',
    const VerifyEmailScreen(args: VerifyEmailArgs(email: 'ama@chopnow.rw')),
    act: (t) => _tapText(t, 'Resend link now'),
  ),
  const _Case('email verified', EmailVerifiedScreen()),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(loadBrandFonts);
  setUp(() {
    installFakeFirebase();
    FakeSecureStorage.install();
    ApiClient.instance.httpClientAdapter = FakeHttpClientAdapter((o) {
      if (o.path.contains('login')) {
        return const FakeResponse(
            401, {'message': 'Invalid email or password.'});
      }
      if (o.path.contains('verify-reset-otp')) {
        return o.data is Map && (o.data as Map)['otp'] == '123456'
            ? const FakeResponse(200, {'message': 'ok'})
            : const FakeResponse(
                400, {'message': 'Invalid or expired verification code'});
      }
      return const FakeResponse(200, {'message': 'ok'});
    });
  });
  tearDown(FakeSecureStorage.uninstall);

  for (final c in _cases) {
    for (final size in phoneSizes.entries) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets('${c.name} @ ${size.key} text x$scale', (tester) async {
          useSurface(tester, size.value);
          await tester.pumpWidget(
            hostScreen(
              initial: '/screen',
              screens: {'/screen': c.screen},
              marks: const [
                '/auth/login',
                '/auth/register',
                '/home',
                '/auth/verify-email',
              ],
              textScale: scale,
            ),
          );
          await _settle(tester);
          await c.act?.call(tester);
          await _settle(tester);

          expect(tester.takeException(), isNull);
          // SNAP=true: one picture per screen at 390 wide, for comparing with the designs.
          if (const bool.fromEnvironment('SNAP') && size.key == 'stitch_390x844' && scale == 1.0) {
            await expectLater(find.byType(MaterialApp),
                matchesGoldenFile('goldens/snap/auth_${c.name.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')}.png'));
          }

          // Nothing may poke past the side edges (the 20px margin is part of
          // the design, so content must stay inside the screen).
          final width = size.value.width;
          for (final e in tester.allWidgets.whereType<EditableText>()) {
            final box = tester.renderObject<RenderBox>(find.byWidget(e));
            final right = box.localToGlobal(Offset(box.size.width, 0)).dx;
            expect(right, lessThanOrEqualTo(width + 0.5),
                reason: 'a text field runs off the screen');
          }

          SocketService().disconnect();
        });
      }
    }
  }
}
