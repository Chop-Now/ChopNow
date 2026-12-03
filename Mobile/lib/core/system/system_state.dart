import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_client.dart';
import '../api/api_endpoints.dart';
import '../utils/constants.dart';

/// Whether [have] is older than [minimum], comparing "1.2.3" style versions
/// part by part. A blank or unreadable [minimum] never blocks anyone.
bool versionIsOlder(String have, String? minimum) {
  final m = _parts(minimum);
  if (m == null) return false;
  final h = _parts(have) ?? const [0, 0, 0];
  for (var i = 0; i < 3; i++) {
    if (h[i] < m[i]) return true;
    if (h[i] > m[i]) return false;
  }
  return false;
}

List<int>? _parts(String? v) {
  final s = (v ?? '').trim();
  if (s.isEmpty) return null;
  // "1.2.3+4" -> 1.2.3
  final core = s.split('+').first.split('-').first;
  final p = core.split('.');
  if (p.isEmpty || p.length > 3) return null;
  final out = <int>[];
  for (final x in p) {
    final n = int.tryParse(x);
    if (n == null || n < 0) return null;
    out.add(n);
  }
  while (out.length < 3) {
    out.add(0);
  }
  return out;
}

enum SystemKind { none, offline, maintenance, updateRequired }

class SystemState {
  const SystemState(this.kind, {this.minimumVersion});

  const SystemState.ok() : this(SystemKind.none);

  final SystemKind kind;

  /// The version the server asks for, when an update is required.
  final String? minimumVersion;

  bool get blocking => kind != SystemKind.none;
}

/// Lets the API client report what it sees without depending on Riverpod.
class SystemEvents {
  SystemEvents._();

  /// The server answered 503 with `maintenanceMode: true`.
  static void Function()? maintenance;

  /// A request failed to reach the server at all.
  static void Function()? unreachable;

  /// The refresh token no longer works: the person must log in again.
  static void Function()? sessionExpired;
}

/// Reads connectivity. Replaceable in tests.
abstract class ConnectivityProbe {
  Future<bool> online();
  Stream<bool> get changes;
}

class PluginConnectivityProbe implements ConnectivityProbe {
  const PluginConnectivityProbe();

  static bool _isOnline(List<ConnectivityResult> r) => r.any((e) => e != ConnectivityResult.none);

  @override
  Future<bool> online() async {
    try {
      return _isOnline(await Connectivity().checkConnectivity());
    } catch (_) {
      return true; // never block the app on a plugin that cannot answer
    }
  }

  @override
  Stream<bool> get changes => Connectivity().onConnectivityChanged.map(_isOnline).handleError((_) {});
}

final connectivityProbeProvider = Provider<ConnectivityProbe>((ref) => const PluginConnectivityProbe());

/// What the server says about the platform: maintenance and the oldest app
/// allowed. Replaceable in tests.
typedef PlatformProbe = Future<({bool maintenance, String? minimumVersion})?> Function();

final platformProbeProvider = Provider<PlatformProbe>((ref) {
  return () async {
    try {
      final res = await ApiClient.instance.get('${AppEndpoints.settings}/public');
      final d = res.data;
      if (d is! Map) return null;
      final min = '${d['minimumAppVersion'] ?? ''}'.trim();
      return (maintenance: d['maintenanceMode'] == true, minimumVersion: min.isEmpty ? null : min);
    } on DioException catch (e) {
      final data = e.response?.data;
      if (e.response?.statusCode == 503 && data is Map && data['maintenanceMode'] == true) {
        return (maintenance: true, minimumVersion: null);
      }
      return null;
    } catch (_) {
      return null;
    }
  };
});

/// The app's overall health: offline, down for maintenance, or too old. When
/// it is anything but fine, [SystemGate] covers the app with the matching
/// screen.
class SystemNotifier extends StateNotifier<SystemState> {
  SystemNotifier(this._ref, {this.appVersion = AppConstants.appVersion}) : super(const SystemState.ok()) {
    SystemEvents.maintenance = _maintenance;
    SystemEvents.unreachable = _unreachable;
    _sub = _ref.read(connectivityProbeProvider).changes.listen(_connectivity, onError: (_) {});
  }

  final Ref _ref;
  final String appVersion;
  StreamSubscription<bool>? _sub;
  bool _checking = false;

  void _maintenance() {
    if (state.kind != SystemKind.maintenance && state.kind != SystemKind.updateRequired) {
      state = const SystemState(SystemKind.maintenance);
    }
  }

  Future<void> _unreachable() async {
    if (state.blocking) return;
    if (!await _ref.read(connectivityProbeProvider).online()) {
      state = const SystemState(SystemKind.offline);
    }
  }

  Future<void> _connectivity(bool online) async {
    if (!online) {
      if (!state.blocking) state = const SystemState(SystemKind.offline);
    } else if (state.kind == SystemKind.offline) {
      await check();
    }
  }

  /// Asks the server how things are and updates the state. Used at start-up
  /// and by "Try again" / "Check again".
  Future<void> check() async {
    if (_checking) return;
    _checking = true;
    try {
      final online = await _ref.read(connectivityProbeProvider).online();
      if (!online) {
        state = const SystemState(SystemKind.offline);
        return;
      }
      final r = await _ref.read(platformProbeProvider)();
      if (r == null) {
        // The server did not answer. Offline only if the phone says so.
        if (state.kind == SystemKind.offline) state = const SystemState.ok();
        return;
      }
      if (versionIsOlder(appVersion, r.minimumVersion)) {
        state = SystemState(SystemKind.updateRequired, minimumVersion: r.minimumVersion);
      } else if (r.maintenance) {
        state = const SystemState(SystemKind.maintenance);
      } else {
        state = const SystemState.ok();
      }
    } finally {
      _checking = false;
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    if (SystemEvents.maintenance == _maintenance) SystemEvents.maintenance = null;
    if (SystemEvents.unreachable == _unreachable) SystemEvents.unreachable = null;
    super.dispose();
  }
}

final systemProvider = StateNotifierProvider<SystemNotifier, SystemState>((ref) => SystemNotifier(ref));
