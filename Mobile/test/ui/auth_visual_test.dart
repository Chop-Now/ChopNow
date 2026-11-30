@Tags(['golden'])
library;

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

/// Visual snapshots of flow 2 (sign-up, log-in, reset) at the Stitch frame
/// width (390). Long forms use a taller frame so the whole screen is visible.
/// Run with:
///   flutter test --run-skipped --tags golden --update-goldens test/ui/auth_visual_test.dart
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBrandFonts);
  setUp(() {
    installFakeFirebase();
    FakeSecureStorage.install();
    ApiClient.instance.httpClientAdapter = FakeHttpClientAdapter((o) {
      if (o.path.contains('/users/login')) {
        return const FakeResponse(
            401, {'message': 'Invalid email or password.'});
      }
      return const FakeResponse(200, {'message': 'ok'});
    });
  });
  tearDown(FakeSecureStorage.uninstall);

  Future<void> settle(WidgetTester t) async {
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 50));
  }

  Future<void> enter(WidgetTester t, int i, String text) async {
    await t.enterText(find.byType(TextField).at(i), text);
    await t.pump();
  }

  Future<void> tapText(WidgetTester t, String text) async {
    final f = find.text(text).first;
    await t.ensureVisible(f);
    await t.pump();
    await t.tap(f);
    await settle(t);
  }

  void snap(
    String name,
    Widget screen, {
    double height = 844,
    Future<void> Function(WidgetTester t)? act,
  }) {
    testWidgets(name, (tester) async {
      useSurface(tester, Size(390, height));
      await tester.pumpWidget(
        hostScreen(
          initial: '/screen',
          screens: {'/screen': screen},
          marks: const ['/home', '/auth/login', '/auth/verify-email'],
        ),
      );
      await settle(tester);
      await act?.call(tester);
      await settle(tester);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/auth_$name.png'),
      );
      SocketService().disconnect();
      await tester.pump(const Duration(seconds: 21));
    });
  }

  const draft = VendorDraft(
    businessName: 'Brioche Bakery',
    firstName: 'Jean-Paul',
    lastName: 'Habimana',
    phone: '+250788450120',
    type: 'bakery',
  );

  snap('01_choose_role', const ChooseRoleScreen());
  snap('02_customer_account', const CustomerAccountScreen(), height: 1180);
  snap('03_vendor_step1', const VendorBusinessScreen(), height: 1000);
  snap(
    '03b_vendor_step1_filled',
    const VendorBusinessScreen(),
    height: 1000,
    act: (t) async {
      await enter(t, 0, 'Brioche Bakery');
      await enter(t, 1, 'Jean-Paul Habimana');
      await enter(t, 2, '788 450 120');
      await tapText(t, 'Bakery');
    },
  );
  snap(
    '04_vendor_step2',
    VendorLocationScreen(
      draft: draft,
      locate: () async => const ShopFix(
        coordinates: [30.1, -1.95],
        address: 'KG 9 Ave, Nyarutarama, Kigali',
      ),
    ),
    height: 1130,
    act: (t) async {
      await tapText(t, 'Use my current location');
      await enter(t, 1, 'business@example.com');
    },
  );
  snap(
    '05_verify_email',
    const VerifyEmailScreen(args: VerifyEmailArgs(email: 'name@example.com')),
  );
  snap('06_email_verified', const EmailVerifiedScreen());
  snap('07_login', const LoginScreen());
  snap(
    '08_login_error',
    const LoginScreen(),
    act: (t) async {
      await enter(t, 0, 'name@example.com');
      await enter(t, 1, 'wrongpass1');
      await tapText(t, 'Log in');
      await t.pump(const Duration(seconds: 1));
    },
  );
  snap('09_forgot_step1', const ForgotPasswordScreen());
  snap(
    '10_forgot_step2',
    const ForgotPasswordScreen(),
    act: (t) async {
      await enter(t, 0, 'name@example.com');
      await tapText(t, 'Send code');
      await enter(t, 0, '48');
    },
  );
  snap(
    '11_forgot_step3',
    const ForgotPasswordScreen(),
    height: 960,
    act: (t) async {
      await enter(t, 0, 'name@example.com');
      await tapText(t, 'Send code');
      await enter(t, 0, '123456');
      await t.pump(const Duration(seconds: 1));
      await settle(t);
      await enter(t, 0, 'Abcdef1');
    },
  );
  snap(
    '12_password_reset',
    const ForgotPasswordScreen(),
    act: (t) async {
      await enter(t, 0, 'name@example.com');
      await tapText(t, 'Send code');
      await enter(t, 0, '123456');
      await t.pump(const Duration(seconds: 1));
      await settle(t);
      await enter(t, 0, 'Abcdefg1');
      await enter(t, 1, 'Abcdefg1');
      await tapText(t, 'Update password');
      await t.pump(const Duration(seconds: 1));
    },
  );
}
