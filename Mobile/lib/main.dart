import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'firebase_options.dart';
import 'core/theme/app_theme.dart';
import 'core/router/router.dart';
import 'core/services/notification_service.dart';
import 'shared/widgets/notifications/in_app_notification_overlay.dart';
import 'features/system/system_flows.dart';

// H18: without this, a crash in the field is invisible to the team - it
// just looks like a user "the app closed" report with no stack trace, no
// device info, nothing to act on. Firebase is already integrated for
// notifications, so Crashlytics is the lowest-friction way to get real
// crash visibility (the same Firebase project just needs Crashlytics turned
// on in its console - no new project/SDK setup required).
void main() async {
  runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();

    // The bundled fonts are under the SIL Open Font License, which asks for
    // its text to ship with the app: show it in the licences screen.
    LicenseRegistry.addLicense(() async* {
      yield LicenseEntryWithLineBreaks(
        const ['Anton, Inter, JetBrains Mono, Poppins'],
        await rootBundle.loadString('assets/licenses/fonts-OFL.txt'),
      );
    });

    // A screen that fails to build shows a kind message, not a grey box.
    ErrorWidget.builder = friendlyErrorWidget;

    // ── 1. Initialize Firebase ────────────────────────────────────────────────
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );

    // Flutter framework errors (widget build/layout/paint errors, etc.).
    FlutterError.onError = (details) {
      FirebaseCrashlytics.instance.recordFlutterFatalError(details);
    };

    // Errors thrown outside the Flutter framework's own error zone (async
    // gaps, isolate-level errors) that FlutterError.onError never sees.
    PlatformDispatcher.instance.onError = (error, stack) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      return true;
    };

    // Disable in debug builds so local development errors don't pollute
    // Crashlytics with noise from work-in-progress code.
    await FirebaseCrashlytics.instance
        .setCrashlyticsCollectionEnabled(!kDebugMode);

    // ── 2. Initialize push notification service ────────────────────────────────
    await NotificationService.instance.initialize();

    // ── 3. Lock to portrait orientation ──────────────────────────────────────
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);

    // ── 4. Premium transparent status bar ──────────────────────────────────────
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ));

    runApp(
      const ProviderScope(
        child: ChopNowApp(),
      ),
    );
  }, (error, stack) {
    // Anything that escapes the zone entirely (e.g. thrown before Firebase
    // finished initializing above) still gets recorded, guarded so a
    // Crashlytics failure itself can never crash error reporting.
    try {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    } catch (_) {
      if (kDebugMode) debugPrint('Uncaught error: $error\n$stack');
    }
  });
}

class ChopNowApp extends ConsumerWidget {
  const ChopNowApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: 'ChopNow',
      debugShowCheckedModeBanner: false,
      // The approved design is light only; there is no dark variant.
      theme: AppTheme.light,
      themeMode: ThemeMode.light,
      routerConfig: router,
      builder: (context, child) {
        // Respect the person's text-size setting but cap it at 130% so the
        // layouts built for the design stay intact on very large settings.
        final media = MediaQuery.of(context);
        final capped = media.textScaler.clamp(
          minScaleFactor: 0.9,
          maxScaleFactor: 1.3,
        );
        // Wrap the entire app in the premium in-app notification overlay
        return MediaQuery(
          data: media.copyWith(textScaler: capped),
          child: SystemGate(
            child: NotificationOverlayWrapper(
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        );
      },
    );
  }
}
