import 'package:chopnow/core/models/user_model.dart';
import 'package:chopnow/core/providers/auth_provider.dart';
import 'package:chopnow/core/services/socket_service.dart';
import 'package:chopnow/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'screen_harness.dart';

/// Records where a screen sent the person, and with what.
class Nav {
  /// The marker routes opened, in order, e.g. `/orders/o1/review`.
  final List<String> visited = [];

  /// The `extra` handed to the last marker route.
  Object? extra;

  /// Text copied to the clipboard.
  final List<String> copied = [];

  /// Links opened through url_launcher (tel:, mailto:, https:).
  final List<String> launched = [];

  String? get last => visited.isEmpty ? null : visited.last;
}

/// The routes the order screens navigate to. Each shows `ROUTE:<location>`.
const List<String> kOrderMarks = [
  '/orders/:id',
  '/orders/:id/review',
  '/orders/:id/tracking',
  '/orders/:id/dispute',
  '/orders/:id/dispute/submitted',
  '/orders',
  '/home',
  '/cart',
  '/business/:id/profile',
  '/impact',
  '/profile',
  '/profile/addresses',
  '/notifications',
  '/search',
  '/auth/login',
  '/payment/waiting',
];

const _urlLauncher = MethodChannel('plugins.flutter.io/url_launcher');

/// Hosts [screen] at `/screen` inside a real router, signs a customer in (when
/// [signedIn]), and records navigation, clipboard and launched links in [nav].
///
/// Call `closeOrderSocket` at the end of the test.
Future<ProviderContainer> pumpOrderScreen(
  WidgetTester t,
  Widget screen,
  Nav nav, {
  // Tall, so a long screen is built whole (a ListView builds only what is on
  // screen). The layout tests use real phone sizes.
  Size size = const Size(390, 2600),
  double scale = 1.0,
  bool signedIn = true,
  String initial = '/screen',
  List<Override> overrides = const [],
  List<String> extraMarks = const [],
}) async {
  useSurface(t, size);

  final messenger = t.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'Clipboard.setData') {
      nav.copied.add((call.arguments as Map)['text'] as String);
    }
    return null;
  });
  messenger.setMockMethodCallHandler(_urlLauncher, (call) async {
    if (call.method == 'canLaunch') return true;
    if (call.method == 'launch') {
      nav.launched.add((call.arguments as Map)['url'] as String);
      return true;
    }
    return null;
  });
  addTearDown(() {
    messenger.setMockMethodCallHandler(SystemChannels.platform, null);
    messenger.setMockMethodCallHandler(_urlLauncher, null);
  });

  final router = GoRouter(
    initialLocation: initial,
    routes: [
      GoRoute(path: '/screen', builder: (_, __) => screen),
      for (final m in [...kOrderMarks, ...extraMarks])
        GoRoute(
          path: m,
          builder: (_, state) {
            nav.visited.add(state.uri.path);
            nav.extra = state.extra;
            return Scaffold(body: Center(child: Text('ROUTE:${state.uri.path}')));
          },
        ),
    ],
  );

  await t.pumpWidget(ProviderScope(
    overrides: overrides,
    child: MaterialApp.router(
      routerConfig: router,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
    ),
  ));
  await t.pump();
  final container = ProviderScope.containerOf(t.element(find.byType(MaterialApp)));
  if (signedIn) {
    // ignore: invalid_use_of_protected_member
    container.read(authProvider.notifier).state = const AuthAuthenticated(
      token: 't',
      user: AppUser(
        id: 'u1',
        firstName: 'Ama',
        lastName: 'K',
        email: 'a@b.rw',
        phone: '0788000000',
        roles: ['consumer'],
        activeRole: 'consumer',
        addresses: [],
      ),
    );
  }
  return container;
}

/// Signing in opens the real Socket.IO client, which keeps a 20 second timer.
/// Close it and let any countdown finish so the test ends with nothing pending.
Future<void> closeOrderSocket(WidgetTester t) async {
  SocketService().disconnect();
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 21));
}

/// Pumps until the fake network and short animations have settled.
Future<void> settle(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
  await t.pump(const Duration(milliseconds: 100));
  await t.pump(const Duration(milliseconds: 100));
}

/// Scrolls [f] into view and taps it.
Future<void> tapIt(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pump();
  await t.pump();
  await t.tap(f);
  await settle(t);
}
