import 'package:chopnow/core/services/auth_service.dart';
import 'package:chopnow/features/onboarding/onboarding_screen.dart';
import 'package:chopnow/features/onboarding/welcome_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_secure_storage.dart';
import '../helpers/load_fonts.dart';
import '../helpers/screen_harness.dart';

Widget _onboardingApp({double textScale = 1}) => hostScreen(
      initial: '/onboarding',
      screens: const {
        '/onboarding': OnboardingScreen(),
        '/welcome': WelcomeScreen(),
      },
      marks: const ['/auth/login', '/auth/register', '/home'],
      textScale: textScale,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(loadBrandFonts);
  setUp(FakeSecureStorage.install);
  tearDown(FakeSecureStorage.uninstall);

  group('Onboarding', () {
    testWidgets('shows slide 1 with header, Skip and Next', (tester) async {
      useSurface(tester, phoneSizes['stitch_390x844']!);
      await tester.pumpWidget(_onboardingApp());
      await tester.pumpAndSettle();

      expect(find.text('ChopNow'), findsOneWidget);
      expect(find.text('Skip'), findsOneWidget);
      expect(find.text('GOOD FOOD,\nNOT WASTE.'), findsOneWidget);
      expect(
        find.textContaining('Rescue surplus food from local'),
        findsOneWidget,
      );
      expect(find.text('Next'), findsOneWidget);
      expect(find.text('Get started'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Next walks through all three slides, last says Get started',
        (tester) async {
      useSurface(tester, phoneSizes['stitch_390x844']!);
      await tester.pumpWidget(_onboardingApp());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('PICKUP OR\nDELIVERY.'), findsOneWidget);
      expect(find.text('Pickup'), findsOneWidget);
      expect(find.text('Delivery'), findsOneWidget);
      expect(find.text('Next'), findsOneWidget);

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('PAY WITH\nMOBILE MONEY.'), findsOneWidget);
      expect(find.text('MTN Mobile Money'), findsOneWidget);
      expect(find.text('Airtel Money'), findsOneWidget);
      expect(find.text('Pay in person'), findsOneWidget);
      expect(find.text('Get started'), findsOneWidget);
      expect(find.text('Next'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('swiping moves between slides', (tester) async {
      useSurface(tester, phoneSizes['stitch_390x844']!);
      await tester.pumpWidget(_onboardingApp());
      await tester.pumpAndSettle();

      await tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
      await tester.pumpAndSettle();
      expect(find.text('PICKUP OR\nDELIVERY.'), findsOneWidget);
    });

    testWidgets('Get started saves onboarding as seen and opens Welcome',
        (tester) async {
      useSurface(tester, phoneSizes['stitch_390x844']!);
      await tester.pumpWidget(_onboardingApp());
      await tester.pumpAndSettle();
      expect(await AuthService.hasCompletedOnboarding(), isFalse);

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Get started'));
      await tester.pumpAndSettle();

      expect(await AuthService.hasCompletedOnboarding(), isTrue);
      expect(find.text('Create account'), findsOneWidget);
    });

    testWidgets('Skip saves onboarding as seen and opens Welcome',
        (tester) async {
      useSurface(tester, phoneSizes['stitch_390x844']!);
      await tester.pumpWidget(_onboardingApp());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();

      expect(await AuthService.hasCompletedOnboarding(), isTrue);
      expect(find.text('Create account'), findsOneWidget);
    });

    for (final entry in phoneSizes.entries) {
      testWidgets('fits ${entry.key} without overflow on every slide',
          (tester) async {
        useSurface(tester, entry.value);
        await tester.pumpWidget(_onboardingApp());
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'slide 1');

        await tester.tap(find.text('Next'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'slide 2');

        await tester.tap(find.text('Next'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'slide 3');

        // The primary button must always be fully on screen and tappable.
        final rect = tester.getRect(find.text('Get started'));
        expect(rect.bottom, lessThanOrEqualTo(entry.value.height));
        expect(rect.left, greaterThanOrEqualTo(0));
      });
    }

    testWidgets('survives 130% system text size on a small phone',
        (tester) async {
      useSurface(tester, phoneSizes['android_small_360x640']!);
      await tester.pumpWidget(_onboardingApp(textScale: 1.3));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Get started'), findsOneWidget);
    });
  });

  group('Welcome', () {
    Future<void> pumpWelcome(WidgetTester tester, Size size) async {
      useSurface(tester, size);
      await tester.pumpWidget(
        hostScreen(
          initial: '/welcome',
          screens: const {'/welcome': WelcomeScreen()},
          marks: const ['/auth/login', '/auth/register', '/home'],
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('shows all content', (tester) async {
      await pumpWelcome(tester, phoneSizes['stitch_390x844']!);
      expect(find.text('GOOD FOOD,\nNOT WASTE.'), findsOneWidget);
      expect(find.textContaining('Surplus food from Kigali shops'), findsOneWidget);
      expect(find.text('Create account'), findsOneWidget);
      expect(find.text('Log in'), findsOneWidget);
      expect(find.text('Continue as guest'), findsOneWidget);
      expect(find.textContaining('By continuing you agree'), findsOneWidget);
    });

    testWidgets('Create account opens registration', (tester) async {
      await pumpWelcome(tester, phoneSizes['stitch_390x844']!);
      await tester.tap(find.text('Create account'));
      await tester.pumpAndSettle();
      expect(find.text('ROUTE:/auth/register'), findsOneWidget);
    });

    testWidgets('Log in opens login', (tester) async {
      await pumpWelcome(tester, phoneSizes['stitch_390x844']!);
      await tester.tap(find.text('Log in'));
      await tester.pumpAndSettle();
      expect(find.text('ROUTE:/auth/login'), findsOneWidget);
    });

    testWidgets('Continue as guest opens home', (tester) async {
      await pumpWelcome(tester, phoneSizes['stitch_390x844']!);
      await tester.tap(find.text('Continue as guest'));
      await tester.pumpAndSettle();
      expect(find.text('ROUTE:/home'), findsOneWidget);
    });

    for (final entry in phoneSizes.entries) {
      testWidgets('fits ${entry.key} without overflow', (tester) async {
        await pumpWelcome(tester, entry.value);
        expect(tester.takeException(), isNull);
        expect(find.text('Continue as guest'), findsOneWidget);
      });
    }
  });
}
