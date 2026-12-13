import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/providers/auth_provider.dart';
import '../../core/services/notification_service.dart';
import '../../core/system/system_state.dart';
import '../../core/utils/app_links.dart';
import '../../core/utils/delivery_spot.dart' show deliverySpotProblem;
import '../home/discovery_providers.dart' show currentPositionProvider, listingsProvider;
import 'system_screens.dart';

// ── Covering the whole app: offline, maintenance, update ──────────────────────

/// Covers the app with the right screen when the phone is offline, the
/// platform is down for maintenance, or this version is too old. Put it
/// around the router in `MaterialApp.builder`.
class SystemGate extends ConsumerStatefulWidget {
  const SystemGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<SystemGate> createState() => _SystemGateState();
}

class _SystemGateState extends ConsumerState<SystemGate> {
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(systemProvider.notifier).check();
    });
  }

  Future<void> _check() async {
    setState(() => _busy = true);
    try {
      await ref.read(systemProvider.notifier).check();
      // Say "checking" long enough to be seen, so the button never looks dead.
      await Future<void>.delayed(const Duration(milliseconds: 600));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(systemProvider);
    final cover = switch (state.kind) {
      SystemKind.none => null,
      SystemKind.offline => OfflineScreen(onRetry: _check, busy: _busy),
      SystemKind.maintenance => MaintenanceScreen(onCheck: _check, busy: _busy),
      SystemKind.updateRequired => UpdateRequiredScreen(onUpdate: () => AppLinks.open(AppLinks.storePage)),
    };
    return Stack(
      children: [
        widget.child,
        if (cover != null) Positioned.fill(child: cover),
      ],
    );
  }
}

// ── Session ended ─────────────────────────────────────────────────────────────

class SessionExpiredRoute extends ConsumerWidget {
  const SessionExpiredRoute({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SessionExpiredScreen(onLogin: () {
        ref.read(sessionExpiredProvider.notifier).state = false;
        context.go('/auth/login');
      });
}

// ── Not found / error ─────────────────────────────────────────────────────────

class NotFoundRoute extends StatelessWidget {
  const NotFoundRoute({super.key});

  @override
  Widget build(BuildContext context) => NotFoundScreen(onHome: () => context.go('/home'));
}

class SomethingWentWrongRoute extends StatelessWidget {
  const SomethingWentWrongRoute({super.key});

  @override
  Widget build(BuildContext context) => SomethingWentWrongScreen(
        onRetry: () => context.canPop() ? context.pop() : context.go('/home'),
        onContact: () => context.push('/contact'),
      );
}

// ── Location ──────────────────────────────────────────────────────────────────

enum LocationAccess { granted, notAsked, blocked, servicesOff }

typedef LocationAccessReader = Future<LocationAccess> Function();

/// Where location stands, without asking. Replaceable in tests.
final locationAccessReaderProvider = Provider<LocationAccessReader>((ref) {
  return () async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return LocationAccess.servicesOff;
      final p = await Geolocator.checkPermission();
      return switch (p) {
        LocationPermission.whileInUse || LocationPermission.always => LocationAccess.granted,
        LocationPermission.deniedForever => LocationAccess.blocked,
        _ => LocationAccess.notAsked,
      };
    } catch (_) {
      return LocationAccess.granted; // cannot tell: never nag
    }
  };
});

/// Asks the phone for location permission (its own prompt). Replaceable in tests.
typedef LocationRequester = Future<LocationAccess> Function();

final locationRequesterProvider = Provider<LocationRequester>((ref) {
  return () async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return LocationAccess.servicesOff;
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
      return switch (p) {
        LocationPermission.whileInUse || LocationPermission.always => LocationAccess.granted,
        LocationPermission.deniedForever => LocationAccess.blocked,
        _ => LocationAccess.notAsked,
      };
    } catch (_) {
      return LocationAccess.blocked;
    }
  };
});

/// Opens the phone's settings page for ChopNow or for location. Replaceable in tests.
typedef SettingsOpener = Future<void> Function({required bool locationServices});

final settingsOpenerProvider = Provider<SettingsOpener>((ref) {
  return ({required bool locationServices}) async {
    try {
      if (locationServices) {
        await Geolocator.openLocationSettings();
      } else {
        await Geolocator.openAppSettings();
      }
    } catch (_) {}
  };
});

const _primerSeenKey = 'location_primer_seen';

Future<bool> locationPrimerSeen() async {
  try {
    return (await SharedPreferences.getInstance()).getBool(_primerSeenKey) ?? false;
  } catch (_) {
    return true;
  }
}

Future<void> markLocationPrimerSeen() async {
  try {
    await (await SharedPreferences.getInstance()).setBool(_primerSeenKey, true);
  } catch (_) {}
}

/// An address the person typed instead of sharing their location.
class ManualLocation {
  const ManualLocation({required this.lat, required this.lng, required this.label});

  final double lat;
  final double lng;
  final String label;
}

const _manualKeys = ('manual_location_lat', 'manual_location_lng', 'manual_location_label');

final manualLocationProvider = FutureProvider<ManualLocation?>((ref) async {
  try {
    final p = await SharedPreferences.getInstance();
    final lat = p.getDouble(_manualKeys.$1), lng = p.getDouble(_manualKeys.$2);
    if (lat == null || lng == null) return null;
    return ManualLocation(lat: lat, lng: lng, label: p.getString(_manualKeys.$3) ?? '');
  } catch (_) {
    return null;
  }
});

Future<void> saveManualLocation(ManualLocation? m) async {
  try {
    final p = await SharedPreferences.getInstance();
    if (m == null) {
      await p.remove(_manualKeys.$1);
      await p.remove(_manualKeys.$2);
      await p.remove(_manualKeys.$3);
    } else {
      await p.setDouble(_manualKeys.$1, m.lat);
      await p.setDouble(_manualKeys.$2, m.lng);
      await p.setString(_manualKeys.$3, m.label);
    }
  } catch (_) {}
}

/// Finds a typed address in Rwanda. Null when it cannot be found there.
/// Replaceable in tests.
typedef AddressGeocoder = Future<ManualLocation?> Function(String query);

final addressGeocoderProvider = Provider<AddressGeocoder>((ref) {
  return (query) async {
    final q = query.trim();
    if (q.length < 3) return null;
    try {
      final found = await locationFromAddress('$q, Kigali, Rwanda');
      for (final l in found) {
        // The same bounds the delivery code uses: never a point outside Rwanda.
        if (deliverySpotProblem([l.longitude, l.latitude]) == null) {
          return ManualLocation(lat: l.latitude, lng: l.longitude, label: q);
        }
      }
    } catch (_) {}
    return null;
  };
});

/// The first-run location question, then the phone's own prompt.
class LocationAllowRoute extends ConsumerStatefulWidget {
  const LocationAllowRoute({super.key});

  @override
  ConsumerState<LocationAllowRoute> createState() => _LocationAllowState();
}

class _LocationAllowState extends ConsumerState<LocationAllowRoute> {
  bool _busy = false;

  Future<void> _allow() async {
    setState(() => _busy = true);
    final r = await ref.read(locationRequesterProvider)();
    await markLocationPrimerSeen();
    if (!mounted) return;
    setState(() => _busy = false);
    if (r == LocationAccess.granted) {
      ref.invalidate(currentPositionProvider);
      ref.invalidate(listingsProvider);
      context.canPop() ? context.pop() : context.go('/home');
    } else {
      // Not granted: offer the typed address instead.
      context.pushReplacement('/location/off');
    }
  }

  Future<void> _manual() async {
    await markLocationPrimerSeen();
    if (mounted) context.pushReplacement('/location/off');
  }

  @override
  Widget build(BuildContext context) => LocationAllowScreen(onAllow: _allow, onManual: _manual, busy: _busy);
}

/// "Location is off": open settings, or type an address instead.
class LocationOffRoute extends ConsumerStatefulWidget {
  const LocationOffRoute({super.key});

  @override
  ConsumerState<LocationOffRoute> createState() => _LocationOffState();
}

class _LocationOffState extends ConsumerState<LocationOffRoute> {
  final _query = TextEditingController();
  bool _busy = false;
  String? _problem;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final q = _query.text.trim();
    if (q.length < 3) {
      setState(() => _problem = 'Type your street or area in Kigali.');
      return;
    }
    setState(() {
      _busy = true;
      _problem = null;
    });
    final found = await ref.read(addressGeocoderProvider)(q);
    if (!mounted) return;
    if (found == null) {
      setState(() {
        _busy = false;
        _problem = "We couldn't find that address in Rwanda. Try a nearby street or area.";
      });
      return;
    }
    await saveManualLocation(found);
    ref.invalidate(manualLocationProvider);
    ref.invalidate(currentPositionProvider);
    ref.invalidate(listingsProvider);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('Showing deals near ${found.label}'),
      behavior: SnackBarBehavior.floating,
    ));
    context.canPop() ? context.pop() : context.go('/home');
  }

  Future<void> _settings() async {
    final access = await ref.read(locationAccessReaderProvider)();
    await ref.read(settingsOpenerProvider)(locationServices: access == LocationAccess.servicesOff);
  }

  @override
  Widget build(BuildContext context) => LocationOffScreen(
        controller: _query,
        onSearch: _search,
        onSettings: _settings,
        onBack: () => context.canPop() ? context.pop() : context.go('/home'),
        busy: _busy,
        problem: _problem,
      );
}

/// Shows the first-run location question once, when location has not been
/// asked for yet. Call from the first screen that wants a position.
///
/// Completes when that screen is closed, so a second question can wait for it.
Future<void> maybeShowLocationPrimer(BuildContext context, WidgetRef ref) async {
  if (await locationPrimerSeen()) return;
  final access = await ref.read(locationAccessReaderProvider)();
  if (access != LocationAccess.notAsked) return;
  if (!context.mounted) return;
  await context.push<void>('/location/allow');
}

// ── Notifications ─────────────────────────────────────────────────────────────

/// Where notification permission stands. Replaceable in tests.
typedef NotificationStatusReader = Future<AuthorizationStatus> Function();

final notificationStatusProvider = Provider<NotificationStatusReader>((ref) {
  return () => NotificationService.instance.permissionStatus();
});

/// Asks the phone for notification permission (its own prompt). Replaceable in tests.
typedef NotificationAsker = Future<bool> Function();

final notificationAskerProvider = Provider<NotificationAsker>((ref) {
  return () => NotificationService.instance.askPermission();
});

const _notifSeenKey = 'notification_primer_seen';

Future<bool> notificationPrimerSeen() async {
  try {
    return (await SharedPreferences.getInstance()).getBool(_notifSeenKey) ?? false;
  } catch (_) {
    return true;
  }
}

Future<void> markNotificationPrimerSeen() async {
  try {
    await (await SharedPreferences.getInstance()).setBool(_notifSeenKey, true);
  } catch (_) {}
}

/// Shows "Stay in the loop" once to a signed-in person whose phone has not been
/// asked about notifications.
Future<void> maybeShowNotificationPrimer(BuildContext context, WidgetRef ref) async {
  if (ref.read(authProvider) is! AuthAuthenticated) return;
  if (await notificationPrimerSeen()) return;
  try {
    // Android never says "not asked yet": until the person answers, the push
    // library reports "denied". So ask anyone who is not already allowed; the
    // "seen" flag above keeps this to once.
    final status = await ref.read(notificationStatusProvider)();
    if (status == AuthorizationStatus.authorized || status == AuthorizationStatus.provisional) return;
  } catch (_) {
    return;
  }
  if (!context.mounted) return;
  await context.push<void>('/notifications/allow');
}

class NotificationPrimerRoute extends ConsumerStatefulWidget {
  const NotificationPrimerRoute({super.key});

  @override
  ConsumerState<NotificationPrimerRoute> createState() => _NotificationPrimerState();
}

class _NotificationPrimerState extends ConsumerState<NotificationPrimerRoute> {
  bool _busy = false;

  Future<void> _turnOn() async {
    setState(() => _busy = true);
    try {
      await ref.read(notificationAskerProvider)();
    } catch (_) {}
    await markNotificationPrimerSeen();
    if (mounted) context.canPop() ? context.pop() : context.go('/home');
  }

  Future<void> _notNow() async {
    await markNotificationPrimerSeen();
    if (mounted) context.canPop() ? context.pop() : context.go('/home');
  }

  @override
  Widget build(BuildContext context) => NotificationPrimerScreen(onTurnOn: _turnOn, onNotNow: _notNow, busy: _busy);
}

/// What replaces a widget that failed to build in a release build: a plain,
/// kind message instead of the grey box.
Widget friendlyErrorWidget(FlutterErrorDetails details) {
  if (kDebugMode) return ErrorWidget(details.exception);
  return const SomethingWentWrongNotice();
}

class SomethingWentWrongNotice extends StatelessWidget {
  const SomethingWentWrongNotice({super.key});

  @override
  Widget build(BuildContext context) => const ColoredBox(
        color: Color(0xFFFFF9ED),
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Something went wrong on our side.\nPlease go back and try again.',
              textAlign: TextAlign.center,
              textDirection: TextDirection.ltr,
              style: TextStyle(fontSize: 16, color: Color(0xFF123F30), decoration: TextDecoration.none),
            ),
          ),
        ),
      );
}
