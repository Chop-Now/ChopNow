import 'order_helpers.dart';
import 'vendor_dashboard.dart' show kigaliTime;

/// How a shop's order is written on its cards (Stitch flow 9): "#CN-8501",
/// "Customer: Eric N. • 3 mins ago", "2x Artisanal Sourdough (800g)".

Map<String, dynamic> _m(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

/// The number a shop reads out: the server's order number, else the last 5
/// characters of the id.
String orderNumberOf(Json o) {
  final n = o['orderNumber']?.toString().trim();
  if (n != null && n.isNotEmpty) return n.startsWith('#') ? n : '#$n';
  final id = '${o['_id'] ?? o['id'] ?? ''}';
  return '#${id.length > 5 ? id.substring(id.length - 5).toUpperCase() : id.toUpperCase()}';
}

/// "Eric N." (first name and the initial of the last), or "Customer".
String customerLabel(Json o) {
  final c = _m(o['customer']);
  final first = '${c['firstName'] ?? ''}'.trim();
  final last = '${c['lastName'] ?? ''}'.trim();
  if (first.isEmpty && last.isEmpty) return 'Customer';
  return last.isEmpty ? first : '$first ${last[0].toUpperCase()}.';
}

/// "1x Artisanal Sourdough (800g), 2x Butter Croissants Box".
String itemsSummary(Json o) {
  final items = o['items'];
  if (items is! List) return '';
  return [
    for (final i in items)
      if (i is Map)
        '${i['quantity'] ?? 1}x ${_m(i['listing'])['title'] ?? i['title'] ?? i['name'] ?? 'Item'}',
  ].join(', ');
}

/// "just now", "3 mins ago", "2 hrs ago", "yesterday", "24 Nov".
String agoLabel(DateTime? when, DateTime now) {
  if (when == null) return '';
  final d = now.difference(when);
  if (d.isNegative || d.inMinutes < 1) return 'just now';
  if (d.inMinutes < 60) return '${d.inMinutes} ${d.inMinutes == 1 ? 'min' : 'mins'} ago';
  if (d.inHours < 24) return '${d.inHours} ${d.inHours == 1 ? 'hr' : 'hrs'} ago';
  if (d.inDays == 1) return 'yesterday';
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final k = kigaliTime(when);
  return '${k.day} ${months[k.month - 1]}';
}

/// The status as the shop reads it.
String vendorStatusWord(Json o) {
  final status = '${o['status']}';
  if (vendorTabFor(o) == 'new') return 'Pending';
  return switch (status) {
    'confirmed' => 'Accepted',
    'preparing' => 'Preparing',
    'ready_for_pickup' => 'Ready for pickup',
    'out_for_delivery' => 'Out for delivery',
    'completed' => 'Completed',
    'cancelled' => 'Cancelled',
    _ => 'Order',
  };
}

/// "MoMo Paid", "Cash on pickup", "Cash on delivery", "Awaiting payment".
String vendorPaymentWord(Json o) {
  final p = _m(o['payment']);
  final method = '${p['paymentMethod']}';
  final delivery = isDeliveryOrder(o);
  if (method == 'cash') return delivery ? 'Cash on delivery' : 'Cash on pickup';
  final status = '${p['paymentStatus']}';
  // A refunded order was still paid first: never call it "Awaiting payment".
  if (status == 'refunded') return 'MoMo Refunded';
  final paid = status == 'completed' || status == 'refund_pending';
  return paid ? 'MoMo Paid' : 'Awaiting payment';
}

/// The button text for an action on a card.
String vendorActionLabel(VendorAction a) => switch (a) {
      VendorAction.accept => 'Accept order',
      VendorAction.decline => 'Decline',
      VendorAction.startPreparing => 'Start preparing',
      VendorAction.markReady => 'Mark Ready for Pickup',
      VendorAction.verifyPickup => 'Verify pickup',
      VendorAction.sendOut => 'Send out for delivery',
      VendorAction.markDelivered => 'Mark delivered',
      VendorAction.cancel => 'Cancel order',
    };
