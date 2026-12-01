import 'package:chopnow/features/system/system_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/discovery_kit.dart';
import '../helpers/fake_secure_storage.dart';
import '../helpers/load_fonts.dart';
import '../helpers/orders_host.dart';
import '../helpers/screen_harness.dart';

/// Every system screen at every phone size, 100% and 130% text, including the
/// short iPhone SE, where the keyboard-free layout must still scroll, not clip.

void _noop() {}

final _cases = <String, Widget Function()>{
  'offline': () => const OfflineScreen(onRetry: _noop),
  'offline checking': () => const OfflineScreen(onRetry: _noop, busy: true),
  'not found': () => const NotFoundScreen(onHome: _noop),
  'something went wrong': () => const SomethingWentWrongScreen(onRetry: _noop, onContact: _noop),
  'maintenance': () => const MaintenanceScreen(onCheck: _noop),
  'update': () => const UpdateRequiredScreen(onUpdate: _noop),
  'session ended': () => const SessionExpiredScreen(onLogin: _noop),
  'location ask': () => const LocationAllowScreen(onAllow: _noop, onManual: _noop),
  'location ask with problem': () => const LocationAllowScreen(
        onAllow: _noop,
        onManual: _noop,
        problem: 'Location stayed off. You can enter an address instead, and change this any time in your phone settings.',
      ),
  'location off': () => LocationOffScreen(controller: TextEditingController(), onSearch: _noop, onSettings: _noop, onBack: _noop),
  'location off with problem': () => LocationOffScreen(
        controller: TextEditingController(text: 'KG 9 Ave, Nyarutarama Extension Sector'),
        onSearch: _noop,
        onSettings: _noop,
        onBack: _noop,
        problem: "We couldn't find that address in Rwanda. Try a nearby street or area.",
      ),
  'notifications': () => const NotificationPrimerScreen(onTurnOn: _noop, onNotNow: _noop),
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBrandFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    installFakeApi();
  });
  tearDown(FakeSecureStorage.uninstall);

  for (final e in _cases.entries) {
    for (final size in phoneSizes.entries) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets('${e.key} @ ${size.key} text x$scale', (t) async {
          // The real phone height, not a tall surface: these screens must fit or scroll.
          await pumpOrderScreen(t, e.value(), Nav(), size: size.value, scale: scale);
          await settle(t);
          final ex = t.takeException();
          if (ex != null) fail(ex is FlutterError ? ex.toStringDeep() : '$ex');
          // SNAP=true: one picture per screen at 390 wide, for comparing with the designs.
          if (const bool.fromEnvironment('SNAP') && size.key == 'stitch_390x844' && scale == 1.0) {
            await expectLater(find.byType(MaterialApp),
                matchesGoldenFile('goldens/snap/flow11_${c.name.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')}.png'));
          }
          await closeOrderSocket(t);
        });
      }
    }
  }
}
