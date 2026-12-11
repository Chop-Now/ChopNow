import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../api/api_client.dart';
import '../api/api_endpoints.dart';
import '../models/order_model.dart';
import '../utils/listing_display.dart';
import '../utils/order_display.dart';
import 'listings_provider.dart';

// ── Orders list provider ──────────────────────────────────────────────────────
final ordersProvider = FutureProvider<List<Order>>((ref) async {
  // The server pages 10 at a time by default; a person's history is shown whole.
  final response = await ApiClient.instance.get(
    AppEndpoints.orders,
    queryParameters: {'role': 'consumer', 'limit': 100},
  );
  final data = response.data;
  final List items;
  if (data is List) {
    items = data;
  } else if (data is Map && data['orders'] != null) {
    items = data['orders'] as List;
  } else if (data is Map && data['data'] != null) {
    items = data['data'] as List;
  } else {
    items = [];
  }
  return items.map((e) => Order.fromJson(e as Map<String, dynamic>)).toList();
});

// ── The person's own reviews, as the server sent them ───────────────────────
final myReviewListProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final response = await ApiClient.instance.get(AppEndpoints.myReviews);
  final data = response.data;
  final list = data is List
      ? data
      : data is Map
          ? (data['reviews'] ?? data['data'] ?? const []) as List
          : const [];
  return [
    for (final r in list)
      if (r is Map) Map<String, dynamic>.from(r),
  ];
});

String? _orderIdOf(Map<String, dynamic> r) {
  final order = r['order'];
  final id = order is Map ? (order['_id'] ?? order['id']) : order;
  return id == null ? null : '$id';
}

// ── Orders the person has already reviewed (order id -> stars) ───────────────
final myReviewsProvider = FutureProvider.autoDispose<Map<String, int>>((ref) async {
  final list = await ref.watch(myReviewListProvider.future);
  final out = <String, int>{};
  for (final r in list) {
    final id = _orderIdOf(r);
    final rating = r['rating'];
    if (id != null && rating is num) out[id] = rating.toInt();
  }
  return out;
});

// ── What the shop answered to those reviews (order id -> reply) ──────────────
final myReviewRepliesProvider =
    FutureProvider.autoDispose<Map<String, String>>((ref) async {
  final list = await ref.watch(myReviewListProvider.future);
  final out = <String, String>{};
  for (final r in list) {
    final id = _orderIdOf(r);
    final reply = r['businessResponse'] is Map
        ? '${(r['businessResponse'] as Map)['comment'] ?? ''}'.trim()
        : '';
    if (id != null && reply.isNotEmpty) out[id] = reply;
  }
  return out;
});

// ── When an order can be collected ───────────────────────────────────────────
// The server does not send a listing's pickup window with an order, so it is
// read from the listings themselves. [listingIdsKey] is `Order.listingIdsKey`.
final orderPickupWindowProvider =
    FutureProvider.autoDispose.family<PickupWindow?, String>((ref, listingIdsKey) async {
  if (listingIdsKey.isEmpty) return null;
  final windows = <PickupWindow>[];
  for (final id in listingIdsKey.split(',')) {
    try {
      final l = await ref.watch(listingDetailProvider(id).future);
      windows.add((from: l.availableFrom, until: l.endsAt));
    } catch (_) {
      // A listing that can no longer be read just has no window to show.
    }
  }
  return overlapOf(windows);
});

// ── Single order detail ───────────────────────────────────────────────────────
// autoDispose: the shop moves an order on (confirmed, ready, completed) while
// the person is elsewhere, so an order is read again each time it is opened
// rather than kept for the whole session.
final orderDetailProvider =
    FutureProvider.autoDispose.family<Order, String>((ref, id) async {
  final response = await ApiClient.instance.get(AppEndpoints.orderById(id));
  final data = response.data;
  final json = data is Map<String, dynamic>
      ? (data['order'] ?? data['data'] ?? data) as Map<String, dynamic>
      : data as Map<String, dynamic>;
  return Order.fromJson(json);
});

// ── Place order ───────────────────────────────────────────────────────────────
// Returns the new Order on success
Future<Order> placeOrder({
  required String listingId,
  required List<Map<String, dynamic>> items,
  required String fulfillmentType,
  Map<String, dynamic>? deliveryDetails,
  Map<String, dynamic>? pickupDetails,
  required Map<String, dynamic> payment,
}) async {
  final response = await ApiClient.instance.post(
    AppEndpoints.orders,
    data: {
      'listing': listingId,
      'items': items,
      'fulfillmentType': fulfillmentType,
      if (deliveryDetails != null) 'deliveryDetails': deliveryDetails,
      if (pickupDetails != null) 'pickupDetails': pickupDetails,
      'payment': payment,
    },
  );
  final data = response.data;
  final json = data is Map<String, dynamic>
      ? (data['order'] ?? data['data'] ?? data) as Map<String, dynamic>
      : data as Map<String, dynamic>;
  return Order.fromJson(json);
}
