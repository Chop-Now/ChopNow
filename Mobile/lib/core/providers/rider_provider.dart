import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../api/api_client.dart';
import '../api/api_endpoints.dart';
import '../api/api_exception.dart';
import '../utils/order_helpers.dart' show Json;
import '../utils/rider_delivery.dart';
import '../../features/home/discovery_providers.dart' show currentPositionProvider;

List<Json> _list(dynamic data, String key) {
  final l = data is Map ? data[key] : data;
  return l is List ? [for (final e in l) if (e is Map) Map<String, dynamic>.from(e)] : <Json>[];
}

/// Whether the rider is taking requests.
class RiderOnlineNotifier extends StateNotifier<AsyncValue<bool>> {
  RiderOnlineNotifier() : super(const AsyncValue.loading()) {
    load();
  }

  Future<void> load() async {
    try {
      final res = await ApiClient.instance.get(AppEndpoints.riderAvailability);
      state = AsyncValue.data(res.data is Map && (res.data as Map)['isOnline'] == true);
    } catch (e, s) {
      state = AsyncValue.error(e, s);
    }
  }

  /// Goes online or offline. Throws the server's own message on failure.
  Future<void> set(bool online) async {
    try {
      final res = await ApiClient.instance.put(AppEndpoints.riderAvailability, data: {'isOnline': online});
      state = AsyncValue.data(res.data is Map ? (res.data as Map)['isOnline'] == true : online);
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }
}

final riderOnlineProvider = StateNotifierProvider<RiderOnlineNotifier, AsyncValue<bool>>((ref) => RiderOnlineNotifier());

/// Every delivery this rider has been given, newest first.
final riderDeliveriesProvider = FutureProvider<List<Json>>((ref) async {
  final res = await ApiClient.instance.get(AppEndpoints.myDeliveries, queryParameters: {'limit': 100});
  return _list(res.data, 'deliveries');
});

/// Requests nobody has taken yet, nearest first when the rider's position is known.
final availableDeliveriesProvider = FutureProvider.autoDispose<List<Json>>((ref) async {
  final pos = await ref.watch(currentPositionProvider.future);
  final res = await ApiClient.instance.get(AppEndpoints.availableDeliveries, queryParameters: {
    if (pos != null) ...{'lat': pos.lat, 'lng': pos.lng, 'radius': 15},
    'limit': 20,
  });
  return _list(res.data, 'deliveries');
});

/// Requests the rider turned down this session.
final declinedRequestsProvider = StateProvider<Set<String>>((ref) => <String>{});

/// Keeps the rider's lists fresh while they are online: asks again every
/// [every] seconds. Watch it on the rider home.
final riderFeedProvider = Provider.family<void, int>((ref, every) {
  final online = ref.watch(riderOnlineProvider).valueOrNull == true;
  if (!online) return;
  final t = Timer.periodic(Duration(seconds: every), (_) {
    ref.invalidate(availableDeliveriesProvider);
    ref.invalidate(riderDeliveriesProvider);
  });
  ref.onDispose(t.cancel);
});

/// Earnings figures: today, this week, the week by day, and the total.
class RiderEarnings {
  const RiderEarnings({this.total = 0, this.week = 0, this.today = 0, this.deliveries = 0, this.daily = const []});

  final num total;
  final num week;
  final num today;
  final int deliveries;
  final List<dynamic> daily;

  factory RiderEarnings.fromJson(dynamic data) {
    final j = data is Map ? data : const {};
    num n(dynamic v) => v is num ? v : 0;
    return RiderEarnings(
      total: n(j['totalEarnings']),
      week: n(j['thisWeek']),
      today: n(j['today']),
      deliveries: n(j['totalDeliveries']).toInt(),
      daily: j['weeklyData'] is List ? j['weeklyData'] as List : const [],
    );
  }
}

final riderEarningsProvider = FutureProvider<RiderEarnings>((ref) async {
  final res = await ApiClient.instance.get(AppEndpoints.riderEarnings);
  return RiderEarnings.fromJson(res.data);
});

/// What a rider does to a delivery. The server enforces the rules and its own
/// words are passed on.
class RiderDeliveryService {
  const RiderDeliveryService();

  Future<Json?> assign(String id) => _call(() => ApiClient.instance.patch(AppEndpoints.assignDelivery(id), data: const {}));

  Future<Json?> setStatus(String id, String status) =>
      _call(() => ApiClient.instance.patch(AppEndpoints.deliveryStatus(id), data: {'status': status}));

  Future<void> postLocation(String id, double lat, double lng) async {
    try {
      await ApiClient.instance.patch(AppEndpoints.deliveryLocation(id), data: {'lat': lat, 'lng': lng});
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  /// One order with its items, customer and payment filled in.
  Future<Json?> order(String id) async {
    try {
      final res = await ApiClient.instance.get(AppEndpoints.orderById(id));
      final d = res.data;
      final m = d is Map ? (d['order'] ?? d['data'] ?? d) : null;
      return m is Map ? Map<String, dynamic>.from(m) : null;
    } catch (_) {
      return null;
    }
  }

  Future<Json?> _call(Future<Response<dynamic>> Function() f) async {
    try {
      final res = await f();
      final d = res.data;
      final m = d is Map ? (d['delivery'] ?? d['data'] ?? d) : null;
      return m is Map ? Map<String, dynamic>.from(m) : null;
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }
}

final riderDeliveryServiceProvider = Provider<RiderDeliveryService>((ref) => const RiderDeliveryService());

/// The rider's position as it changes. Replaceable in tests.
typedef RiderPositionStream = Stream<({double lat, double lng})> Function();

final riderPositionStreamProvider = Provider<RiderPositionStream>((ref) {
  return () => Geolocator.getPositionStream(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: 25),
      ).map((p) => (lat: p.latitude, lng: p.longitude));
});

/// A delivery's items and customer, by order id.
final riderOrderProvider = FutureProvider.family<Json?, String>((ref, orderId) async {
  if (orderId.isEmpty) return null;
  return ref.read(riderDeliveryServiceProvider).order(orderId);
});

/// The delivery with this id, from the rider's list (or null).
final riderDeliveryProvider = FutureProvider.family<Json?, String>((ref, id) async {
  final all = await ref.watch(riderDeliveriesProvider.future);
  for (final d in all) {
    if (idOf(d) == id) return d;
  }
  return null;
});
