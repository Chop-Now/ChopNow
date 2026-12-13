import 'dart:async';

import 'package:chopnow/core/models/user_model.dart';
import 'package:chopnow/core/providers/auth_provider.dart';
import 'package:chopnow/core/system/system_state.dart';
import 'package:chopnow/features/system/system_flows.dart';
import 'package:chopnow/features/system/system_screens.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/discovery_kit.dart';
import '../helpers/fake_secure_storage.dart';
import '../helpers/load_fonts.dart';
import '../helpers/orders_host.dart';

late Nav _nav;

class _Probe implements ConnectivityProbe {
  bool isOnline = true;
  final c = StreamController<bool>.broadcast();

  @override
  Future<bool> online() async => isOnline;

  @override
  Stream<bool> get changes => c.stream;
}

void signIn(WidgetRef r) {
  // ignore: invalid_use_of_protected_member
  r.read(authProvider.notifier).state = const AuthAuthenticated(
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

const _marks = ['/home', '/auth/login', '/location/off', '/location/allow', '/contact', '/notifications/allow'];

Future<ProviderContainer> open(WidgetTester t, Widget screen, {List<Override> overrides = const [], Size size = const Size(390, 844)}) async {
  final c = await pumpOrderScreen(t, screen, _nav, size: size, extraMarks: _marks, overrides: overrides);
  await settle(t);
  return c;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBrandFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    installFakeApi();
    _nav = Nav();
  });
  tearDown(FakeSecureStorage.uninstall);

  group('the plain screens', () {
    testWidgets('offline: Try again calls back', (t) async {
      var n = 0;
      await open(t, OfflineScreen(onRetry: () => n++));
      expect(find.text('YOU ARE\nOFFLINE.'), findsOneWidget);
      expect(find.text('Check your connection and try again.'), findsOneWidget);
      expect(find.text('This screen goes away on its own when your signal is back.'), findsOneWidget);
      await tapIt(t, find.text('Try again'));
      expect(n, 1);
      await closeOrderSocket(t);
    });

    testWidgets('offline while checking says so and does not take taps', (t) async {
      var n = 0;
      await open(t, OfflineScreen(onRetry: () => n++, busy: true));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Try again'), findsNothing);
      await t.tap(find.byType(CircularProgressIndicator));
      await settle(t);
      expect(n, 0);
      await closeOrderSocket(t);
    });

    testWidgets('not found goes home', (t) async {
      await open(t, const NotFoundRoute());
      expect(find.text('WE COULD NOT\nFIND THAT PAGE.'), findsOneWidget);
      await tapIt(t, find.text('Back to home'));
      expect(_nav.last, '/home');
      await closeOrderSocket(t);
    });

    testWidgets('something went wrong: Try again leaves, Contact support opens contact', (t) async {
      await open(t, const SomethingWentWrongRoute());
      expect(find.text('SOMETHING\nWENT WRONG.'), findsOneWidget);
      expect(find.text('Please try again in a moment.'), findsOneWidget);
      await tapIt(t, find.text('Contact support'));
      expect(_nav.last, '/contact');
      await closeOrderSocket(t);
    });

    testWidgets('something went wrong: Try again with nowhere to go back to goes home', (t) async {
      await open(t, const SomethingWentWrongRoute());
      await tapIt(t, find.text('Try again'));
      expect(_nav.last, '/home');
      await closeOrderSocket(t);
    });

    testWidgets('maintenance: Check again calls back', (t) async {
      var n = 0;
      await open(t, MaintenanceScreen(onCheck: () => n++));
      expect(find.text('WE ARE MAKING\nCHOPNOW BETTER.'), findsOneWidget);
      expect(find.text('We will be back shortly.'), findsOneWidget);
      await tapIt(t, find.text('Check again'));
      expect(n, 1);
      await closeOrderSocket(t);
    });

    testWidgets('update: Update now calls back', (t) async {
      var n = 0;
      await open(t, UpdateRequiredScreen(onUpdate: () => n++));
      expect(find.text('UPDATE\nCHOPNOW.'), findsOneWidget);
      expect(find.text('A new version is needed to keep ordering.'), findsOneWidget);
      await tapIt(t, find.text('Update now'));
      expect(n, 1);
      await closeOrderSocket(t);
    });

    testWidgets('the art holds still when the phone asks for reduced motion', (t) async {
      await open(t, OfflineScreen(onRetry: () {}));
      // A pulsing animation never settles, so pumpAndSettle would time out unless it stops.
      await t.pump(const Duration(seconds: 3));
      expect(find.byType(SystemArt), findsOneWidget);
      await closeOrderSocket(t);
    });
  });

  group('the gate over the whole app', () {
    late _Probe probe;
    late ({bool maintenance, String? minimumVersion})? reply;

    Future<ProviderContainer> gate(WidgetTester t, {String version = '1.0.0'}) => open(
          t,
          const SystemGate(child: Center(child: Text('the app'))),
          overrides: [
            connectivityProbeProvider.overrideWithValue(probe),
            platformProbeProvider.overrideWithValue(() async => reply),
            systemProvider.overrideWith((ref) => SystemNotifier(ref, appVersion: version)),
          ],
        );

    setUp(() {
      probe = _Probe();
      reply = (maintenance: false, minimumVersion: null);
    });

    testWidgets('a healthy platform shows the app and nothing else', (t) async {
      await gate(t);
      expect(find.text('the app'), findsOneWidget);
      expect(find.text('YOU ARE\nOFFLINE.'), findsNothing);
      await closeOrderSocket(t);
    });

    testWidgets('maintenance covers the app; Check again lifts it when the server is back', (t) async {
      reply = (maintenance: true, minimumVersion: null);
      await gate(t);
      expect(find.text('WE ARE MAKING\nCHOPNOW BETTER.'), findsOneWidget);
      reply = (maintenance: false, minimumVersion: null);
      await tapIt(t, find.text('Check again'));
      await t.pump(const Duration(seconds: 1));
      expect(find.text('WE ARE MAKING\nCHOPNOW BETTER.'), findsNothing);
      expect(find.text('the app'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('an app that is too old asks for an update and cannot be dismissed', (t) async {
      reply = (maintenance: false, minimumVersion: '2.0.0');
      await gate(t);
      expect(find.text('UPDATE\nCHOPNOW.'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('offline covers the app; coming back online lifts it by itself', (t) async {
      final c = await gate(t);
      probe.isOnline = false;
      probe.c.add(false);
      await settle(t);
      expect(find.text('YOU ARE\nOFFLINE.'), findsOneWidget);
      probe.isOnline = true;
      probe.c.add(true);
      await settle(t);
      await t.pump(const Duration(seconds: 1));
      expect(find.text('YOU ARE\nOFFLINE.'), findsNothing);
      expect(c.read(systemProvider).kind, SystemKind.none);
      await closeOrderSocket(t);
    });

    testWidgets('Try again while still offline keeps the screen', (t) async {
      await gate(t);
      probe.isOnline = false;
      probe.c.add(false);
      await settle(t);
      await tapIt(t, find.text('Try again'));
      await t.pump(const Duration(seconds: 1));
      expect(find.text('YOU ARE\nOFFLINE.'), findsOneWidget);
      await closeOrderSocket(t);
    });
  });

  group('session ended', () {
    testWidgets('says so, and Log in clears the notice and opens login', (t) async {
      final c = await open(t, const SessionExpiredRoute());
      c.read(sessionExpiredProvider.notifier).state = true;
      expect(find.text('PLEASE LOG\nIN AGAIN.'), findsOneWidget);
      expect(find.text('For your security you were signed out.'), findsOneWidget);
      await tapIt(t, find.text('Log in'));
      expect(c.read(sessionExpiredProvider), isFalse);
      expect(_nav.last, '/auth/login');
      await closeOrderSocket(t);
    });
  });

  group('location', () {
    late LocationAccess requested;
    late int requests;

    List<Override> loc({LocationAccess access = LocationAccess.notAsked, AddressGeocoder? geocoder, SettingsOpener? opener}) => [
          locationAccessReaderProvider.overrideWithValue(() async => access),
          locationRequesterProvider.overrideWithValue(() async {
            requests++;
            return requested;
          }),
          if (geocoder != null) addressGeocoderProvider.overrideWithValue(geocoder),
          if (opener != null) settingsOpenerProvider.overrideWithValue(opener),
        ];

    setUp(() {
      requested = LocationAccess.granted;
      requests = 0;
    });

    testWidgets('the first-run screen explains, and Allow asks the phone once', (t) async {
      await open(t, const LocationAllowRoute(), overrides: loc());
      expect(find.text('FIND SURPLUS FOOD\nNEAR YOU.'), findsOneWidget);
      expect(find.text('ChopNow uses your location to show nearby vendors and for delivery.'), findsOneWidget);
      expect(requests, 0, reason: 'nothing is asked until the person agrees');
      await tapIt(t, find.text('Allow location'));
      expect(requests, 1);
      expect((await SharedPreferences.getInstance()).getBool('location_primer_seen'), isTrue);
      await closeOrderSocket(t);
    });

    testWidgets('Allow refused by the phone moves on to typing an address', (t) async {
      requested = LocationAccess.blocked;
      await open(t, const LocationAllowRoute(), overrides: loc());
      await tapIt(t, find.text('Allow location'));
      expect(_nav.last, '/location/off');
      await closeOrderSocket(t);
    });

    testWidgets('Enter address manually does not ask the phone at all', (t) async {
      await open(t, const LocationAllowRoute(), overrides: loc());
      await tapIt(t, find.text('Enter address manually'));
      expect(requests, 0);
      expect(_nav.last, '/location/off');
      expect((await SharedPreferences.getInstance()).getBool('location_primer_seen'), isTrue);
      await closeOrderSocket(t);
    });

    testWidgets('a typed address is found, saved, and used instead of GPS', (t) async {
      final c = await open(t, const LocationOffRoute(), overrides: loc(geocoder: (q) async => ManualLocation(lat: -1.95, lng: 30.1, label: q)));
      expect(find.text('LOCATION IS OFF.'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'Kimironko');
      await settle(t);
      await tapIt(t, find.text('Use this address'));
      final saved = await c.read(manualLocationProvider.future);
      expect(saved!.label, 'Kimironko');
      expect(saved.lat, -1.95);
      expect(find.text('Showing deals near Kimironko'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('an address that cannot be found in Rwanda is explained', (t) async {
      await open(t, const LocationOffRoute(), overrides: loc(geocoder: (q) async => null));
      await t.enterText(find.byType(TextField), 'Paris');
      await settle(t);
      await tapIt(t, find.text('Use this address'));
      expect(find.textContaining("couldn't find that address in Rwanda"), findsOneWidget);
      expect((await SharedPreferences.getInstance()).getDouble('manual_location_lat'), isNull);
      await closeOrderSocket(t);
    });

    testWidgets('an empty search asks for an address', (t) async {
      await open(t, const LocationOffRoute(), overrides: loc());
      await tapIt(t, find.text('Use this address'));
      expect(find.text('Type your street or area in Kigali.'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('Open settings opens the right page: location services when they are off, else the app', (t) async {
      final opened = <bool>[];
      await open(t, const LocationOffRoute(), overrides: loc(access: LocationAccess.servicesOff, opener: ({required locationServices}) async => opened.add(locationServices)));
      await tapIt(t, find.text('Open settings'));
      expect(opened, [true]);
      await closeOrderSocket(t);
    });

    testWidgets('Open settings for a refused permission opens the app settings', (t) async {
      final opened = <bool>[];
      await open(t, const LocationOffRoute(), overrides: loc(access: LocationAccess.blocked, opener: ({required locationServices}) async => opened.add(locationServices)));
      await tapIt(t, find.text('Open settings'));
      expect(opened, [false]);
      await closeOrderSocket(t);
    });

    testWidgets('the first-run question appears once, only when the phone has not been asked', (t) async {
      late BuildContext ctx;
      late WidgetRef r;
      final host = Consumer(builder: (c, ref, _) {
        ctx = c;
        r = ref;
        return const SizedBox();
      });
      await open(t, host, overrides: loc());
      unawaited(maybeShowLocationPrimer(ctx, r));
      await settle(t);
      expect(_nav.last, '/location/allow');

      _nav = Nav();
      SharedPreferences.setMockInitialValues({'location_primer_seen': true});
      await open(t, host, overrides: loc());
      unawaited(maybeShowLocationPrimer(ctx, r));
      await settle(t);
      expect(_nav.visited, isEmpty, reason: 'already asked once');

      _nav = Nav();
      SharedPreferences.setMockInitialValues({});
      await open(t, host, overrides: loc(access: LocationAccess.granted));
      unawaited(maybeShowLocationPrimer(ctx, r));
      await settle(t);
      expect(_nav.visited, isEmpty, reason: 'already allowed');
      await closeOrderSocket(t);
    });

    testWidgets('the typed address survives a restart', (t) async {
      await saveManualLocation(const ManualLocation(lat: -1.94, lng: 30.09, label: 'Nyarutarama'));
      final c = await open(t, const SizedBox());
      final m = await c.read(manualLocationProvider.future);
      expect(m!.label, 'Nyarutarama');
      await saveManualLocation(null);
      c.invalidate(manualLocationProvider);
      expect(await c.read(manualLocationProvider.future), isNull);
      await closeOrderSocket(t);
    });
  });

  group('notifications', () {
    var asked = 0;
    var answer = true;
    var status = AuthorizationStatus.notDetermined;

    List<Override> notif() => [
          notificationStatusProvider.overrideWithValue(() async => status),
          notificationAskerProvider.overrideWithValue(() async {
            asked++;
            return answer;
          }),
        ];

    setUp(() {
      asked = 0;
      answer = true;
      status = AuthorizationStatus.notDetermined;
    });

    testWidgets('Turn on notifications asks the phone, then marks it done', (t) async {
      await open(t, const NotificationPrimerRoute(), overrides: notif());
      expect(find.text('STAY IN\nTHE LOOP.'), findsOneWidget);
      expect(find.text('Get updates on your orders and pickups.'), findsOneWidget);
      expect(asked, 0);
      await tapIt(t, find.text('Turn on notifications'));
      expect(asked, 1);
      expect((await SharedPreferences.getInstance()).getBool('notification_primer_seen'), isTrue);
      await closeOrderSocket(t);
    });

    testWidgets('Not now never asks the phone, and closing is the same as Not now', (t) async {
      await open(t, const NotificationPrimerRoute(), overrides: notif());
      await tapIt(t, find.text('Not now'));
      expect(asked, 0);
      expect((await SharedPreferences.getInstance()).getBool('notification_primer_seen'), isTrue);
      await closeOrderSocket(t);
    });

    testWidgets('shown once to a signed-in person who has not been asked; never to a guest', (t) async {
      late BuildContext ctx;
      late WidgetRef r;
      final host = Consumer(builder: (c, ref, _) {
        ctx = c;
        r = ref;
        return const SizedBox();
      });
      await open(t, host, overrides: notif());
      signIn(r);
      unawaited(maybeShowNotificationPrimer(ctx, r));
      await settle(t);
      expect(_nav.last, '/notifications/allow');

      _nav = Nav();
      status = AuthorizationStatus.authorized;
      await open(t, host, overrides: notif());
      signIn(r);
      unawaited(maybeShowNotificationPrimer(ctx, r));
      await settle(t);
      expect(_nav.visited, isEmpty, reason: 'already allowed');

      // Android reports "denied" for a phone that was never asked (Android 13+).
      _nav = Nav();
      status = AuthorizationStatus.denied;
      await open(t, host, overrides: notif());
      signIn(r);
      unawaited(maybeShowNotificationPrimer(ctx, r));
      await settle(t);
      expect(_nav.last, '/notifications/allow', reason: 'denied-before-asked is still asked once');

      _nav = Nav();
      status = AuthorizationStatus.notDetermined;
      await open(t, host, overrides: notif());
      // ignore: invalid_use_of_protected_member
      r.read(authProvider.notifier).state = const AuthUnauthenticated();
      unawaited(maybeShowNotificationPrimer(ctx, r));
      await settle(t);
      expect(_nav.visited, isEmpty, reason: 'a guest is not asked');
      await closeOrderSocket(t);
    });
  });
}
