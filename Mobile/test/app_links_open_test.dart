import 'package:chopnow/core/utils/app_links.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// On Android 11+ `canLaunchUrl` answers "no" for any scheme missing from the
/// manifest <queries>, so Call / Email / Directions did nothing. `AppLinks.open`
/// must launch directly and must never throw.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('plugins.flutter.io/url_launcher');
  final launched = <String>[];

  tearDown(() {
    launched.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
  });

  void install({required bool canLaunch, bool launchOk = true, bool throwOnLaunch = false}) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'canLaunch') return canLaunch;
      if (call.method == 'launch') {
        if (throwOnLaunch) throw PlatformException(code: 'ACTIVITY_NOT_FOUND');
        launched.add((call.arguments as Map)['url'] as String);
        return launchOk;
      }
      return null;
    });
  }

  test('opens a link even when canLaunch says no (Android 11+ without queries)', () async {
    install(canLaunch: false);
    expect(await AppLinks.open('tel:+250781727394'), isTrue);
    expect(launched, ['tel:+250781727394']);
  });

  test('says false, never throws, when no app can open the link', () async {
    install(canLaunch: true, throwOnLaunch: true);
    expect(await AppLinks.open('sms:+250788000111'), isFalse);
  });

  test('says false when the platform declines', () async {
    install(canLaunch: true, launchOk: false);
    expect(await AppLinks.open('https://chopnow.app'), isFalse);
  });
}
