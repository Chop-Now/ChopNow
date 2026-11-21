/// Reading and deciding things about an order, in one testable place.
///
/// The order screens work on the raw JSON the server sends. The server decides
/// what each person may do (Backend/controllers/orderController.js); these
/// helpers only decide which buttons to *show*, so people are not offered an
/// action the server will refuse. The server stays the real gatekeeper.
library;

/// The ChopNow/Moving Man delivery help line shown when the server does not
/// send one (settings.courierHelpPhone is the real source).
const String defaultCourierHelpPhone = '+250 781 727 394';

typedef Json = Map<String, dynamic>;

Json _map(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

String _status(Json order) => order['status']?.toString() ?? '';

/// What the order costs, wherever the server put it. A customer's order has
/// `pricing.total` (items + delivery + tax). A shop's copy has
/// `pricing.total` = the food only: the server hides delivery money from shops.
double orderTotal(Json order) {
  final top = order['total'];
  if (top is num) return top.toDouble();
  final pricing = order['pricing'];
  if (pricing is Map && pricing['total'] is num) {
    return (pricing['total'] as num).toDouble();
  }
  final legacy = order['totalAmount'];
  return legacy is num ? legacy.toDouble() : 0;
}

/// What a shop will actually receive for the order (food money minus ChopNow's fee).
double? vendorAmount(Json order) {
  final pricing = order['pricing'];
  if (pricing is Map && pricing['vendorAmount'] is num) {
    return (pricing['vendorAmount'] as num).toDouble();
  }
  return null;
}

bool isDeliveryOrder(Json order) =>
    (order['fulfillmentType'] ?? order['deliveryType'])?.toString() == 'delivery';

/// The courier's booking reference once a rider has been booked, else null.
String? courierReference(Json order) {
  final ref = _map(order['courier'])['bookingReference']?.toString();
  return (ref == null || ref.isEmpty) ? null : ref;
}

/// A rider has been booked for this order (the courier is carrying it).
bool isCourierBooked(Json order) => courierReference(order) != null;

/// How far and how long the courier quoted, when the server tells us.
({double? distanceKm, int? estMinutes}) courierEstimate(Json order) {
  final courier = _map(order['courier']);
  return (
    distanceKm: (courier['distanceKm'] as num?)?.toDouble(),
    estMinutes: (courier['estMinutes'] as num?)?.toInt(),
  );
}

/// The person receiving a delivery, for the shop and the courier to call.
({String? name, String? phone}) recipientOf(Json order) {
  final details = _map(order['deliveryDetails']);
  String? clean(dynamic v) {
    final s = v?.toString().trim();
    return (s == null || s.isEmpty) ? null : s;
  }

  return (name: clean(details['recipientName']), phone: clean(details['recipientPhone']));
}

/// "Street, City" for a delivery, whether the server sent a string or an object.
String deliveryAddressText(Json order) {
  final address = _map(order['deliveryDetails'])['address'];
  if (address is String) return address.trim();
  if (address is Map) {
    return [address['street'], address['city']]
        .where((p) => p != null && p.toString().trim().isNotEmpty)
        .join(', ');
  }
  return '';
}

/// A shop's phone from an order, wherever the server put it.
String? businessPhone(Json order) {
  final business = _map(order['business']);
  final direct = business['phone']?.toString().trim();
  if (direct != null && direct.isNotEmpty) return direct;
  final contact = _map(business['contact'])['phone']?.toString().trim();
  return (contact == null || contact.isEmpty) ? null : contact;
}

/// Can the CUSTOMER still cancel? Mirrors the server: only before the shop
/// starts preparing, and never once a courier rider is booked.
bool customerCanCancel(Json order) =>
    const ['pending_payment', 'paid', 'confirmed'].contains(_status(order)) &&
    !isCourierBooked(order);

enum VendorAction {
  accept,
  decline,
  startPreparing,
  markReady,
  verifyPickup,
  sendOut,
  markDelivered,
  cancel,
}

bool _isNew(Json order) {
  final status = _status(order);
  final method = _map(order['payment'])['paymentMethod']?.toString() ?? '';
  return status == 'pending' ||
      status == 'paid' ||
      (status == 'pending_payment' && method == 'cash');
}

/// The buttons a shop should see on an order. The server enforces the real
/// rules; this only avoids offering an action that would be refused:
///  - a pickup order is completed by checking the customer's pickup code;
///  - a delivery order is "sent out", which books the courier rider;
///  - once a courier is booked ChopNow confirms the delivery, so the shop gets
///    no "delivered" button, and the order can no longer be cancelled.
List<VendorAction> vendorActionsFor(Json order) {
  final status = _status(order);
  final delivery = isDeliveryOrder(order);

  if (_isNew(order)) return const [VendorAction.accept, VendorAction.decline];

  switch (status) {
    case 'confirmed':
      return delivery
          ? const [VendorAction.startPreparing, VendorAction.sendOut, VendorAction.cancel]
          : const [VendorAction.startPreparing, VendorAction.cancel];
    case 'preparing':
      return delivery
          ? const [VendorAction.sendOut, VendorAction.cancel]
          : const [VendorAction.markReady, VendorAction.cancel];
    case 'ready_for_pickup':
      return delivery
          ? const [VendorAction.sendOut, VendorAction.cancel]
          : const [VendorAction.verifyPickup, VendorAction.cancel];
    case 'out_for_delivery':
      // With a courier booked, ChopNow (not the shop) confirms the handover.
      return isCourierBooked(order) ? const [] : const [VendorAction.markDelivered];
    default:
      return const [];
  }
}

/// Which tab of the shop's order list an order belongs in: 'new', 'active',
/// 'done', or 'hidden' for an order the customer has not paid for yet (the
/// shop has nothing to do with it until the money arrives).
/// 'out_for_delivery' is active: the shop still needs its courier reference
/// and the help line while the rider is on the way. Any status the app does
/// not know is shown as active rather than silently dropped.
String vendorTabFor(Json order) {
  final status = _status(order);
  if (_isNew(order)) return 'new';
  if (status == 'pending_payment') return 'hidden';
  if (const ['completed', 'cancelled'].contains(status)) return 'done';
  return 'active';
}
