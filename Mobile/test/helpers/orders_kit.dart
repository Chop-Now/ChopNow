import 'package:chopnow/core/models/order_model.dart';

import 'discovery_kit.dart';

/// An order exactly as the server sends it to a customer.
///
/// [now] is [kNow] (2026-11-22 14:00 local) unless given, so "today" and
/// "closes in" are exact in tests.
Map<String, dynamic> orderJson({
  String id = 'o1',
  String number = 'ORD-20261122-AB12CD34',
  String status = 'ready_for_pickup',
  String fulfillment = 'pickup',
  String method = 'mobile_money',
  String paymentStatus = 'completed',
  num refundedAmount = 0,
  String shop = 'Brioche Bakery Kigali',
  String shopId = 'b1',
  String shopType = 'bakery',
  String street = 'KG 9 Ave, Nyarutarama',
  List<Map<String, dynamic>>? items,
  double subtotal = 4000,
  double deliveryFee = 0,
  double tax = 0,
  String? code = 'KGL482',
  DateTime? createdAt,
  Map<String, dynamic>? impact,
  Map<String, dynamic>? courier,
  Map<String, dynamic>? delivery,
  Map<String, dynamic>? deliveryDetails,
  List<double>? shopPoint,
  String? checkoutGroup,
  Map<String, dynamic>? timestamps,
  Map<String, dynamic>? pickedUp,
}) {
  final lines = items ??
      [
        orderItem('l1', 'Artisanal Sourdough Loaf', 1800, 1, original: 4500),
        orderItem('l2', 'Butter Croissants Box', 2200, 1, original: 5000),
      ];
  return {
    '_id': id,
    'orderNumber': number,
    'status': status,
    'fulfillmentType': fulfillment,
    'createdAt': (createdAt ?? kNow.subtract(const Duration(minutes: 25)))
        .toUtc()
        .toIso8601String(),
    'pricing': {
      'subtotal': subtotal,
      'deliveryFee': deliveryFee,
      'tax': tax,
      'total': subtotal + deliveryFee + tax,
    },
    'payment': {
      'paymentMethod': method,
      'paymentStatus': paymentStatus,
      if (refundedAmount > 0) 'refundedAmount': refundedAmount,
    },
    if (code != null) 'pickupDetails': {'pickupCode': code, ...?pickedUp},
    if (code == null && pickedUp != null) 'pickupDetails': pickedUp,
    'business': {
      '_id': shopId,
      'name': shop,
      'type': shopType,
      'address': {'street': street, 'city': 'Kigali'},
      if (shopPoint != null) 'location': {'type': 'Point', 'coordinates': shopPoint},
    },
    'items': lines,
    if (impact != null) 'impact': impact,
    if (courier != null) 'courier': courier,
    if (delivery != null) 'delivery': delivery,
    if (deliveryDetails != null) 'deliveryDetails': deliveryDetails,
    if (checkoutGroup != null) 'checkoutGroup': checkoutGroup,
    if (timestamps != null) 'statusTimestamps': timestamps,
  };
}

Map<String, dynamic> orderItem(
  String listingId,
  String title,
  double unitPrice,
  int quantity, {
  double? original,
}) =>
    {
      '_id': 'i-$listingId',
      'quantity': quantity,
      'unitPrice': unitPrice,
      'subtotal': unitPrice * quantity,
      'listing': {
        '_id': listingId,
        'title': title,
        'photos': const <String>[],
        'pricing': {'price': unitPrice, if (original != null) 'originalPrice': original},
      },
    };

Order order([Map<String, dynamic>? json]) => Order.fromJson(json ?? orderJson());

/// A delivery order with an address, as the server sends it.
Map<String, dynamic> deliveryOrderJson({
  String status = 'out_for_delivery',
  String id = 'o2',
  String number = 'ORD-20261122-EF56AB78',
  Map<String, dynamic>? courier,
  Map<String, dynamic>? delivery,
  DateTime? eta,
  String? note = 'Ring gate bell, 2nd compound on the left',
  String shop = 'Meze Fresh Kigali',
}) =>
    orderJson(
      id: id,
      number: number,
      status: status,
      fulfillment: 'delivery',
      shop: shop,
      shopType: 'restaurant',
      street: 'KG 7 Ave, Kimihurura',
      code: null,
      subtotal: 4030,
      deliveryFee: 1370,
      items: [
        orderItem('l3', 'Fresh Salad Bowl', 2500, 1),
        orderItem('l4', 'Chicken Burrito Rescue', 1530, 1),
      ],
      courier: courier,
      delivery: delivery,
      deliveryDetails: {
        'address': {'street': 'KG 11 Ave, House 24, Kimironko', 'city': 'Kigali'},
        'recipientPhone': '+250788450120',
        if (note != null) 'instructions': note,
        if (eta != null) 'estimatedDeliveryTime': eta.toUtc().toIso8601String(),
      },
    );
