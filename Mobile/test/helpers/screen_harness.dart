import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:chopnow/core/theme/app_theme.dart';

/// Real phone sizes (logical pixels) the UI must work on: small and large
/// Android, plus the iPhone SE, 8, 15 and Pro Max. The smallest is the
/// iPhone SE 1st gen / compact Android.
const Map<String, Size> phoneSizes = {
  'iphone_se_320x568': Size(320, 568),
  'android_small_360x640': Size(360, 640),
  'iphone_8_375x667': Size(375, 667),
  'stitch_390x844': Size(390, 844),
  'android_large_412x915': Size(412, 915),
  'iphone_pro_max_430x932': Size(430, 932),
};

/// Sets the test surface to [size] logical pixels at [pixelRatio].
void useSurface(WidgetTester tester, Size size, {double pixelRatio = 2}) {
  tester.view.devicePixelRatio = pixelRatio;
  tester.view.physicalSize = size * pixelRatio;
  addTearDown(tester.view.reset);
}

/// Hosts [home] at [initial] inside a real GoRouter. Every route in [marks]
/// becomes a cheap marker screen showing its own label, so navigation can be
/// asserted without building the destination screen.
Widget hostScreen({
  required Map<String, Widget> screens,
  required String initial,
  List<String> marks = const [],
  List<Override> overrides = const [],
  double textScale = 1.0,
}) {
  final router = GoRouter(
    initialLocation: initial,
    routes: [
      for (final e in screens.entries)
        GoRoute(path: e.key, builder: (_, __) => e.value),
      for (final m in marks)
        GoRoute(
          path: m,
          builder: (_, __) => Scaffold(body: Center(child: Text('ROUTE:$m'))),
        ),
    ],
  );
  return ProviderScope(
    overrides: overrides,
    child: MaterialApp.router(
      routerConfig: router,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
        ),
        child: child!,
      ),
    ),
  );
}
