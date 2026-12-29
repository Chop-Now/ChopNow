import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../api/api_client.dart';
import '../api/api_endpoints.dart';
import '../api/api_exception.dart';
import '../utils/constants.dart';
import '../utils/order_helpers.dart' show Json, VendorAction;
import '../utils/vendor_payouts.dart';

export '../utils/order_helpers.dart' show Json;
import '../services/socket_service.dart';
import 'auth_provider.dart' show activeRoleProvider;
import 'business_provider.dart';

List<Json> _items(dynamic data, List<String> keys) {
  dynamic list = data;
  if (data is Map) {
    for (final k in keys) {
      if (data[k] is List) {
        list = data[k];
        break;
      }
    }
  }
  return list is List
      ? [for (final e in list) if (e is Map) Map<String, dynamic>.from(e)]
      : <Json>[];
}

/// The signed-in shop's orders (newest first, up to 100): the dashboard, the
/// order list and the payout screens all read this one list.
final vendorOrdersProvider = FutureProvider<List<Json>>((ref) async {
  ref.watch(activeRoleProvider); // see myBusinessesProvider
  final res = await ApiClient.instance.get(AppEndpoints.orders, queryParameters: {'limit': 100});
  return _items(res.data, const ['orders', 'data']);
});

/// Keeps the shop's orders live: joins the shop's socket room and refreshes the
/// order list when a new order arrives or an order changes. Watch it on a vendor
/// screen. Polling backs it up for a socket that has dropped.
final vendorOrderFeedProvider = Provider<void>((ref) {
  final socket = SocketService();
  ref.watch(myBusinessesProvider).whenData((shops) {
    if (shops.isNotEmpty) socket.joinBusinessRoom(shops.first.id);
  });
  // An order changes the shop's stock too (a new order reserves it, a
  // cancellation puts it back), so the listings are re-read with the orders.
  void reload() {
    ref.invalidate(vendorOrdersProvider);
    ref.invalidate(vendorListingsProvider);
  }

  void refresh(Map<String, dynamic> _) => reload();
  final a = socket.newOrderStream.listen(refresh);
  final b = socket.orderStatusStream.listen(refresh);
  final timer = Timer.periodic(const Duration(seconds: 45), (_) {
    reload();
    // The shop's own record too: an admin can rescind or reject it while the app is open.
    ref.invalidate(myBusinessesProvider);
  });
  ref.onDispose(() {
    a.cancel();
    b.cancel();
    timer.cancel();
  });
});

/// Every listing of the signed-in shop (all statuses).
final vendorListingsProvider = FutureProvider<List<Json>>((ref) async {
  final shops = await ref.watch(myBusinessesProvider.future);
  if (shops.isEmpty) return <Json>[];
  final res = await ApiClient.instance
      .get(AppEndpoints.listingsByBusiness(shops.first.id), queryParameters: {'limit': 500});
  return _items(res.data, const ['listings', 'data']);
});

/// What a shop does to an order. All of these go through the server, which
/// enforces the real rules; failures carry the server's own words.
class VendorOrderService {
  const VendorOrderService();

  static String statusFor(VendorAction a) => switch (a) {
        VendorAction.accept => 'confirmed',
        VendorAction.startPreparing => 'preparing',
        VendorAction.markReady => 'ready_for_pickup',
        VendorAction.sendOut => 'out_for_delivery',
        VendorAction.markDelivered => 'completed',
        _ => throw ArgumentError('$a is not a status change'),
      };

  Future<void> setStatus(String orderId, String status) =>
      _run(() => ApiClient.instance.put(
            AppEndpoints.orderStatus(orderId),
            data: {'status': status},
            // Sending an order out books the courier, which can take two minutes.
            options: status == 'out_for_delivery'
                ? Options(receiveTimeout: AppConstants.courierTimeout)
                : null,
          ));

  Future<void> cancel(String orderId, {String? reason}) => _run(() => ApiClient.instance
      .put(AppEndpoints.cancelOrder(orderId), data: {if (reason != null && reason.isNotEmpty) 'reason': reason}));

  /// Completes a pickup order with the customer's code. Returns the order the
  /// server sends back (not always fully filled in), or null.
  Future<Json?> verifyPickup(String orderId, String code) =>
      _order(() => ApiClient.instance.post(AppEndpoints.verifyPickup(orderId), data: {'code': code}));

  /// Verifies a customer's code without knowing which order it is for.
  Future<Json?> verifyPickupCode(String code) =>
      _order(() => ApiClient.instance.post(AppEndpoints.verifyPickupDirect, data: {'code': code}));

  /// One order by id, with the customer and items filled in.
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

  Future<Json?> _order(Future<Response<dynamic>> Function() call) async {
    try {
      final res = await call();
      final d = res.data;
      final o = d is Map ? d['order'] : null;
      return o is Map ? Map<String, dynamic>.from(o) : null;
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<void> _run(Future<Response<dynamic>> Function() call) async {
    try {
      await call();
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }
}

final vendorOrderServiceProvider = Provider<VendorOrderService>((ref) => const VendorOrderService());

/// The shop's balance, what is held, what is pending, and its payout requests.
final vendorPayoutsProvider = FutureProvider<PayoutSummary>((ref) async {
  final res = await ApiClient.instance.get(AppEndpoints.payoutsMe, queryParameters: {'limit': 50});
  return PayoutSummary.fromJson(res.data);
});

/// The shop's balance history (for the statement).
Future<List<Json>> fetchLedger() async {
  final res = await ApiClient.instance.get(AppEndpoints.payoutsLedger, queryParameters: {'limit': 200});
  return _items(res.data, const ['entries', 'data']);
}

/// Opens the phone's share sheet with the statement. Replaceable in tests.
typedef StatementSharer = Future<void> Function(String csv, String subject);

final statementSharerProvider = Provider<StatementSharer>((ref) => (csv, subject) async {
      await Share.share(csv, subject: subject);
    });
