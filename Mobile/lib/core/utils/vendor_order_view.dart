import 'order_helpers.dart';
import 'vendor_dashboard.dart' show kigaliTime, groupedNumber, orderEarnings;
import 'vendor_order_display.dart';

/// What a shop's order screens say about an order (Stitch flow 9C): which tab
/// it is under, its pickup window, who to call, what to pack.

enum OrdersTab { pending, preparing, ready, history }

extension OrdersTabLabel on OrdersTab {
  String get label => switch (this) {
        OrdersTab.pending => 'Pending',
        OrdersTab.preparing => 'Preparing',
        OrdersTab.ready => 'Ready',
        OrdersTab.history => 'History',
      };
}

Json _m(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

DateTime? _d(dynamic v) => v == null ? null : DateTime.tryParse('$v');

/// The tab an order is under; null for one the shop should not see yet (the
/// customer has not paid).
OrdersTab? ordersTabOf(Json o) {
  switch (vendorTabFor(o)) {
    case 'hidden':
      return null;
    case 'new':
      return OrdersTab.pending;
    case 'done':
      return OrdersTab.history;
    default:
      final s = '${o['status']}';
      if (s == 'ready_for_pickup' || s == 'out_for_delivery') return OrdersTab.ready;
      return OrdersTab.preparing;
  }
}

Map<OrdersTab, int> ordersTabCounts(List<Json> orders) {
  final out = {for (final t in OrdersTab.values) t: 0};
  for (final o in orders) {
    final t = ordersTabOf(o);
    if (t != null) out[t] = out[t]! + 1;
  }
  return out;
}

/// The orders in a tab that match the search words (order number or customer
/// name), oldest first for work still to do and newest first for history.
List<Json> visibleOrders(List<Json> orders, OrdersTab tab, String query) {
  final q = query.trim().toLowerCase();
  final out = <Json>[];
  for (final o in orders) {
    if (ordersTabOf(o) != tab) continue;
    if (q.isNotEmpty) {
      final hay = '${orderNumberOf(o)} ${customerFullName(o)}'.toLowerCase();
      if (!q.split(RegExp(r'\s+')).every(hay.contains)) continue;
    }
    out.add(o);
  }
  out.sort((a, b) {
    final x = _d(a['createdAt']), y = _d(b['createdAt']);
    if (x == null || y == null) return 0;
    return tab == OrdersTab.history ? y.compareTo(x) : x.compareTo(y);
  });
  return out;
}

/// "Eric Niyonzima", or "Customer".
String customerFullName(Json o) {
  final c = _m(o['customer']);
  final n = '${c['firstName'] ?? ''} ${c['lastName'] ?? ''}'.trim();
  if (n.isNotEmpty) return n;
  final r = '${_m(o['deliveryDetails'])['recipientName'] ?? ''}'.trim();
  return r.isEmpty ? 'Customer' : r;
}

/// "EN" for Eric Niyonzima.
String customerInitials(Json o) {
  final c = _m(o['customer']);
  final f = '${c['firstName'] ?? ''}'.trim(), l = '${c['lastName'] ?? ''}'.trim();
  final s = '${f.isEmpty ? '' : f[0]}${l.isEmpty ? '' : l[0]}'.toUpperCase();
  if (s.isNotEmpty) return s;
  final n = customerFullName(o);
  return n.isEmpty ? '?' : n[0].toUpperCase();
}

/// A number the shop can call: the customer's phone, else the delivery
/// recipient's.
String? customerPhone(Json o) {
  final p = '${_m(o['customer'])['phone'] ?? ''}'.trim();
  if (p.isNotEmpty) return p;
  final r = '${_m(o['deliveryDetails'])['recipientPhone'] ?? ''}'.trim();
  return r.isEmpty ? null : r;
}

/// What the customer asked for: a note on the order, else delivery instructions.
String? customerNote(Json o) {
  final n = '${_m(o['notes'])['customerNotes'] ?? ''}'.trim();
  if (n.isNotEmpty) return n;
  final i = '${_m(o['deliveryDetails'])['instructions'] ?? ''}'.trim();
  return i.isEmpty ? null : i;
}

String? pickupCodeOf(Json o) {
  final c = '${_m(o['pickupDetails'])['pickupCode'] ?? ''}'.trim();
  return c.isEmpty ? null : c;
}

/// The pickup window an order's customer was promised: the time all its items
/// share. Null when the server did not send the listings' windows.
({DateTime from, DateTime until})? orderWindow(Json o) {
  final windows = <({DateTime from, DateTime until})>[];
  void add(dynamic listing) {
    final w = _m(_m(listing)['timeWindow']);
    final f = _d(w['availableFrom']), u = _d(w['availableUntil']);
    if (f != null && u != null) windows.add((from: f, until: u));
  }

  final items = o['items'];
  if (items is List) {
    for (final i in items) {
      if (i is Map) add(i['listing']);
    }
  }
  if (windows.isEmpty) add(o['listing']);
  if (windows.isEmpty) return null;
  var from = windows.first.from, until = windows.first.until;
  for (final w in windows.skip(1)) {
    if (w.from.isAfter(from)) from = w.from;
    if (w.until.isBefore(until)) until = w.until;
  }
  // Items with no shared time: show the whole span rather than nothing.
  if (!until.isAfter(from)) {
    from = windows.map((w) => w.from).reduce((a, b) => a.isBefore(b) ? a : b);
    until = windows.map((w) => w.until).reduce((a, b) => a.isAfter(b) ? a : b);
  }
  return (from: from, until: until);
}

String _hhmm(DateTime t) {
  final k = kigaliTime(t);
  return '${k.hour.toString().padLeft(2, '0')}:${k.minute.toString().padLeft(2, '0')}';
}

bool _sameKigaliDay(DateTime a, DateTime b) {
  final x = kigaliTime(a), y = kigaliTime(b);
  return x.year == y.year && x.month == y.month && x.day == y.day;
}

String _dayWord(DateTime t, DateTime now) {
  final a = kigaliTime(t), b = kigaliTime(now);
  if (a.year == b.year && a.month == b.month && a.day == b.day) return 'Today';
  final n = kigaliTime(now.add(const Duration(days: 1)));
  if (a.year == n.year && a.month == n.month && a.day == n.day) return 'Tomorrow';
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${a.day} ${m[a.month - 1]}';
}

/// The delivery address in full: "KG 11 Ave, Kigali". Older orders stored it as
/// plain text, newer ones as street and city.
String? deliveryAddress(Json o) {
  final a = _m(o['deliveryDetails'])['address'];
  if (a is String) return a.trim().isEmpty ? null : a.trim();
  final m = _m(a);
  final parts = [
    for (final k in ['street', 'city'])
      if ('${m[k] ?? ''}'.trim().isNotEmpty) '${m[k]}'.trim(),
  ];
  return parts.isEmpty ? null : parts.join(', ');
}

/// Who receives a delivery, when the customer named someone.
String? recipientName(Json o) {
  final n = '${_m(o['deliveryDetails'])['recipientName'] ?? ''}'.trim();
  return n.isEmpty ? null : n;
}

String? recipientPhone(Json o) {
  final n = '${_m(o['deliveryDetails'])['recipientPhone'] ?? ''}'.trim();
  return n.isEmpty ? null : n;
}

/// "Pickup Today 17:00 – 19:30" or "Deliver to Kacyiru".
String fulfillmentLine(Json o, DateTime now) {
  if (isDeliveryOrder(o)) {
    final a = _m(o['deliveryDetails'])['address'];
    // The street line is what a shop needs; the city is always Kigali.
    final where = a is String ? a.trim() : '${_m(a)['street'] ?? ''}'.trim();
    return where.isEmpty ? 'Delivery' : 'Deliver to $where';
  }
  final w = orderWindow(o);
  if (w == null) return 'Pickup';
  if (!_sameKigaliDay(w.from, w.until)) {
    // A window that runs for days: name both ends so it is not read as one day.
    return 'Pickup ${_dayWord(w.from, now)} ${_hhmm(w.from)} – ${_dayWord(w.until, now)} ${_hhmm(w.until)}';
  }
  return 'Pickup ${_dayWord(w.from, now)} ${_hhmm(w.from)} – ${_hhmm(w.until)}';
}

/// "Today, 5:00 PM – 7:30 PM".
String windowSentence(({DateTime from, DateTime until}) w, DateTime now) {
  String t(DateTime x) {
    final k = kigaliTime(x);
    final h = k.hour % 12 == 0 ? 12 : k.hour % 12;
    return '$h:${k.minute.toString().padLeft(2, '0')} ${k.hour < 12 ? 'AM' : 'PM'}';
  }

  if (!_sameKigaliDay(w.from, w.until)) {
    return '${_dayWord(w.from, now)}, ${t(w.from)} – ${_dayWord(w.until, now)}, ${t(w.until)}';
  }
  return '${_dayWord(w.from, now)}, ${t(w.from)} – ${t(w.until)}';
}

/// "Pickup closes in 2h 15m", or null when the window is over or unknown.
String? closesInLabel(({DateTime from, DateTime until})? w, DateTime now) {
  if (w == null || !w.until.isAfter(now)) return null;
  final d = w.until.difference(now);
  final m = d.inMinutes;
  if (m >= 24 * 60) return 'Pickup closes in ${d.inDays} days';
  final h = m ~/ 60, r = m % 60;
  final s = h == 0 ? '${r}m' : (r == 0 ? '${h}h' : '${h}h ${r}m');
  return 'Pickup closes in $s';
}

/// One line to pack.
class PackLine {
  const PackLine({required this.title, required this.quantity, this.category});
  final String title;
  final int quantity;
  final String? category;
}

List<PackLine> packLines(Json o) {
  final items = o['items'];
  if (items is! List) return const [];
  return [
    for (final i in items)
      if (i is Map)
        PackLine(
          title: '${_m(i['listing'])['title'] ?? i['title'] ?? 'Item'}',
          quantity: (i['quantity'] as num?)?.toInt() ?? 1,
          category: _m(i['listing'])['category'] == null ? null : '${_m(i['listing'])['category']}',
        ),
  ];
}

int unitsOf(Json o) => packLines(o).fold(0, (a, l) => a + l.quantity);

/// "Mobile Money", "Pay in person".
String paymentMethodWord(Json o) {
  final method = '${_m(o['payment'])['paymentMethod']}';
  return method == 'cash' ? 'Pay in person' : 'Mobile Money';
}

/// "14,200 RWF".
String rwf(num n) => '${groupedNumber(n)} RWF';

/// The food money the shop sees on an order.
String earningsWord(Json o) => rwf(orderEarnings(o));

/// A pickup code as people type it: letters and digits only, upper case, at
/// most 6 characters.
String cleanPickupCode(String raw) {
  final s = raw.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
  return s.length > 6 ? s.substring(0, 6) : s;
}

bool isCompletePickupCode(String code) => RegExp(r'^[A-Z0-9]{6}$').hasMatch(code);

/// The code in a scanned QR: exactly 6 letters or digits once separators are
/// dropped. Anything longer (a web address, say) is not a pickup code, and is
/// never cut down to look like one.
String? pickupCodeFromScan(String raw) {
  final s = raw.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
  return isCompletePickupCode(s) ? s : null;
}
