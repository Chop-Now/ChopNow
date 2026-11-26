@Tags(['golden'])
library;

import 'package:chopnow/features/onboarding/onboarding_screen.dart';
import 'package:chopnow/features/onboarding/splash_screen.dart';
import 'package:chopnow/features/onboarding/welcome_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_secure_storage.dart';
import '../helpers/load_fonts.dart';
import '../helpers/screen_harness.dart';

/// Visual snapshots of the onboarding flow at the Stitch frame size (390x844)
/// and the smallest supported phone. Run with:
///   flutter test --run-skipped --tags golden --update-goldens test/ui
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBrandFonts);
  setUp(FakeSecureStorage.install);
  tearDown(FakeSecureStorage.uninstall);

  Future<void> precache(WidgetTester tester) async {
    await tester.runAsync(() async {
      final context = tester.element(find.byType(Scaffold).first);
      for (final path in [
        'assets/images/onboarding_market.jpg',
        'assets/images/onboarding_courier.jpg',
      ]) {
        await precacheImage(AssetImage(path), context);
      }
    });
    await tester.pumpAndSettle();
  }

  for (final size in ['stitch_390x844', 'iphone_se_320x568', 'android_small_360x640', 'iphone_8_375x667']) {
    testWidgets('onboarding slides $size', (tester) async {
      useSurface(tester, phoneSizes[size]!);
      await tester.pumpWidget(
        hostScreen(
          initial: '/onboarding',
          screens: const {'/onboarding': OnboardingScreen()},
          marks: const ['/welcome'],
        ),
      );
      await tester.pumpAndSettle();
      await precache(tester);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/onboarding_1_$size.png'),
      );

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/onboarding_2_$size.png'),
      );

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/onboarding_3_$size.png'),
      );
    });

    testWidgets('welcome $size', (tester) async {
      useSurface(tester, phoneSizes[size]!);
      await tester.pumpWidget(
        hostScreen(
          initial: '/welcome',
          screens: const {'/welcome': WelcomeScreen()},
        ),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/welcome_$size.png'),
      );
    });
  }

  testWidgets('splash 390x844', (tester) async {
    useSurface(tester, phoneSizes['stitch_390x844']!);
    await tester.pumpWidget(
      hostScreen(
        initial: '/splash',
        screens: const {'/splash': SplashScreen()},
        marks: const ['/onboarding', '/welcome', '/home'],
      ),
    );
    await tester.pump(const Duration(milliseconds: 900));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/splash_stitch_390x844.png'),
    );
    await tester.pumpAndSettle(const Duration(seconds: 3));
  });
}
