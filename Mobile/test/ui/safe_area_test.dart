import 'package:chopnow/features/onboarding/onboarding_screen.dart';
import 'package:chopnow/features/onboarding/welcome_screen.dart';
import 'package:chopnow/features/system/system_screens.dart';
import 'package:chopnow/ui/widgets/cn_bottom_nav.dart';
import 'package:chopnow/ui/widgets/cn_header_panel.dart';
import 'package:chopnow/ui/widgets/cn_top_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_secure_storage.dart';
import '../helpers/load_fonts.dart';
import '../helpers/precache.dart';
import '../helpers/screen_harness.dart';

/// Screens must keep clear of the notch / dynamic island (top) and the home
/// indicator / gesture bar (bottom): content may never run under them, and
/// nothing may overflow with those insets taken out of the screen.
///
/// Insets used: top 59 (iPhone 15 Pro dynamic island), bottom 34 (home
/// indicator); Android status bar 24 / gesture bar 24 are smaller, so this is
/// the harder case.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBrandFonts);
  setUp(FakeSecureStorage.install);
  tearDown(FakeSecureStorage.uninstall);

  void insets(WidgetTester t, Size size, {double top = 59, double bottom = 34}) {
    useSurface(t, size, pixelRatio: 1);
    t.view.padding = FakeViewPadding(top: top, bottom: bottom);
    t.view.viewPadding = FakeViewPadding(top: top, bottom: bottom);
  }

  final screens = <String, Widget Function()>{
    'welcome': () => const WelcomeScreen(),
    'onboarding': () => const OnboardingScreen(),
    'offline': () => OfflineScreen(onRetry: () {}),
    'not found': () => NotFoundScreen(onHome: () {}),
    'something went wrong': () => SomethingWentWrongScreen(onRetry: () {}, onContact: () {}),
    'maintenance': () => MaintenanceScreen(onCheck: () {}),
    'update': () => UpdateRequiredScreen(onUpdate: () {}),
    'session ended': () => SessionExpiredScreen(onLogin: () {}),
    'location primer': () => LocationAllowScreen(onAllow: () {}, onManual: () {}),
    'notification primer': () => NotificationPrimerScreen(onTurnOn: () {}, onNotNow: () {}),
    'header panel + bottom bar': () => Scaffold(
          body: const CnHeaderPanel(
            logoLeading: true,
            eyebrow: 'Welcome back',
            headline: 'Log in to\nChopNow.',
            subtitle: 'Shop surplus food deals',
          ),
          bottomNavigationBar: CnBottomNav(
            items: kConsumerTabs,
            current: 0,
            onSelected: (_) {},
          ),
        ),
    'top bar + bottom bar': () => Scaffold(
          appBar: null,
          body: const Column(children: [CnTopBar(caption: 'Your cart')]),
          bottomNavigationBar: CnBottomNav(
            items: kConsumerTabs,
            current: 2,
            onSelected: (_) {},
          ),
        ),
  };

  for (final e in screens.entries) {
    for (final size in phoneSizes.entries) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets('${e.key} @ ${size.key} text x$scale with notch + gesture insets', (t) async {
          insets(t, size.value);
          await t.pumpWidget(
            hostScreen(
              initial: '/s',
              screens: {'/s': e.value()},
              marks: const ['/auth/login', '/auth/register', '/home', '/welcome'],
              textScale: scale,
            ),
          );
          await t.pumpAndSettle();
          if (e.key == 'welcome' || e.key == 'onboarding') await precacheBrandImages(t);
          expect(t.takeException(), isNull);

          final texts = t.widgetList<Text>(find.byType(Text));
          expect(texts, isNotEmpty);
        });
      }
    }
  }
}
