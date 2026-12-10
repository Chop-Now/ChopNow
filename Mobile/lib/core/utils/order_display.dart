import 'package:intl/intl.dart';

import '../models/order_model.dart';
import 'address_text.dart';
import 'order_helpers.dart';

/// What the order screens print about an order, kept out of the widgets so the
/// rules (what the stepper shows, how a time reads, what an order's status is
/// called) are tested on their own.
///
/// Nothing here invents data. If the server did not send a value the getter
/// returns null and the screen leaves that line out.

/// "4,200 RWF" - the price format the order screens use.
String rwf(num amount) =>
    '${NumberFormat.decimalPattern('en').format(amount.round())} RWF';

/// "5:35 pm" in the phone's local time.
String clockLabel(DateTime when) {
  final d = when.toLocal();
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final m = d.minute.toString().padLeft(2, '0');
  return '$h:$m ${d.hour < 12 ? 'am' : 'pm'}';
}

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// "12 Oct" (and the year when it is not this year).
String dayLabel(DateTime when, DateTime now) {
  final d = when.toLocal();
  final base = '${d.day} ${_months[d.month - 1]}';
  return d.year == now.toLocal().year ? base : '$base ${d.year}';
}

/// "Thu" for the last six days, otherwise "12 Oct".
String shortDayLabel(DateTime when, DateTime now) {
  final d = when.toLocal();
  final n = now.toLocal();
  final gap = DateTime(n.year, n.month, n.day)
      .difference(DateTime(d.year, d.month, d.day))
      .inDays;
  if (gap >= 0 && gap < 7) {
    return const [
      'Mon',
      'Tue',
      'Wed',
      'Thu',
      'Fri',
      'Sat',
      'Sun'
    ][d.weekday - 1];
  }
  return dayLabel(d, n);
}

/// "Today, 5:35 pm" / "Yesterday, 6:45 pm" / "12 Oct, 5:15 pm".
String whenLabel(DateTime when, DateTime now) {
  final d = when.toLocal();
  final n = now.toLocal();
  final today = DateTime(n.year, n.month, n.day);
  final that = DateTime(d.year, d.month, d.day);
  final gap = today.difference(that).inDays;
  final day = gap == 0
      ? 'Today'
      : gap == 1
          ? 'Yesterday'
          : dayLabel(d, n);
  return '$day, ${clockLabel(d)}';
}

/// The time a shop lets people collect an order.
typedef PickupWindow = ({DateTime? from, DateTime? until});

/// "6:30 pm – 7:30 pm", or "until 7:30 pm" when only the end is known.
String? windowLabel(PickupWindow? w) {
  final until = w?.until;
  if (until == null) return null;
  final from = w!.from;
  if (from == null) return 'until ${clockLabel(until)}';
  final a = from.toLocal();
  final b = until.toLocal();
  // A window that runs past midnight needs its days, or "3:06 pm – 4:06 pm"
  // would read as one afternoon.
  if (a.year != b.year || a.month != b.month || a.day != b.day) {
    return '${a.day} ${_months[a.month - 1]}, ${clockLabel(a)} – '
        '${b.day} ${_months[b.month - 1]}, ${clockLabel(b)}';
  }
  return '${clockLabel(from)} – ${clockLabel(until)}';
}

/// "Closes in 1h 25m" / "Closes in 45m"; null once it has closed or is unknown.
String? closesInLabel(PickupWindow? w, DateTime now) {
  final until = w?.until;
  if (until == null) return null;
  final left = until.difference(now);
  if (left.isNegative || left == Duration.zero) return null;
  if (left.inDays >= 1) return 'Closes in ${left.inDays}d';
  final hours = left.inHours;
  final minutes = left.inMinutes % 60;
  if (hours >= 1) {
    return minutes == 0
        ? 'Closes in ${hours}h'
        : 'Closes in ${hours}h ${minutes}m';
  }
  return 'Closes in ${left.inMinutes.clamp(1, 59)}m';
}

/// The slot all of an order's items can be collected in: the latest start and
/// the earliest end of their listings' windows.
PickupWindow? overlapOf(Iterable<PickupWindow> windows) {
  DateTime? from;
  DateTime? until;
  var any = false;
  for (final w in windows) {
    if (w.from == null && w.until == null) continue;
    any = true;
    if (w.from != null && (from == null || w.from!.isAfter(from))) {
      from = w.from;
    }
    if (w.until != null && (until == null || w.until!.isBefore(until))) {
      until = w.until;
    }
  }
  return any ? (from: from, until: until) : null;
}

/// The stepper on an order: step names, where the order is now, and whether
/// the whole journey is finished.
class OrderSteps {
  const OrderSteps(this.labels, this.current, {required this.finished});

  final List<String> labels;

  /// The step the order has reached (-1 before the first one).
  final int current;

  /// Every step is done (the order is completed).
  final bool finished;

  /// How far along the line to fill, 0..1.
  double get progress {
    if (finished) return 1;
    if (current < 0 || labels.length < 2) return 0;
    return (current / (labels.length - 1)).clamp(0.0, 1.0);
  }

  bool isDone(int i) => finished || i < current;
  bool isCurrent(int i) => !finished && i == current;
}

extension OrderDisplay on Order {
  /// The number the shop and support quote, e.g. "ORD-20261122-AB12CD34".
  String get number {
    final n = raw['orderNumber']?.toString().trim();
    if (n != null && n.isNotEmpty) return n;
    final tail = id.length > 8 ? id.substring(id.length - 8) : id;
    return tail.toUpperCase();
  }

  /// "#ORD-…", the way it is printed on cards.
  String get reference => '#$number';

  String get shopName {
    final n = business?['name']?.toString().trim();
    return n == null || n.isEmpty ? 'Your shop' : n;
  }

  /// "Bakery", from the shop's type.
  String? get shopKind {
    final t = business?['type']?.toString().trim();
    if (t == null || t.isEmpty) return null;
    final spaced = t.replaceAll('_', ' ').replaceAll('-', ' ');
    return spaced[0].toUpperCase() + spaced.substring(1);
  }

  /// The neighbourhood: "Nyarutarama".
  String? get shopArea {
    final a = business?['address'];
    if (a is Map) {
      for (final key in const [
        'neighborhood',
        'neighbourhood',
        'sector',
        'area',
        'street',
        'city'
      ]) {
        final v = realAddressPart(a[key]);
        if (v != null) return v.split(',').first.trim();
      }
    } else {
      final v = realAddressPart(a);
      if (v != null) return v.split(',').first.trim();
    }
    return null;
  }

  /// The full street address: "KG 9 Ave, Kigali".
  String? get shopAddress {
    return shopAddressText(business?['address']);
  }

  /// Where the shop is on the map, when the server sent real coordinates.
  ({double lat, double lng})? get shopPoint {
    final loc = business?['location'];
    final c = loc is Map ? loc['coordinates'] : null;
    if (c is List && c.length >= 2 && c[0] is num && c[1] is num) {
      final lng = (c[0] as num).toDouble();
      final lat = (c[1] as num).toDouble();
      if (lat == 0 && lng == 0) return null;
      return (lat: lat, lng: lng);
    }
    return null;
  }

  /// The first photo among the items, for the shop avatar.
  String? get photo {
    for (final i in items) {
      final p = i.photo;
      if (p != null && p.isNotEmpty) return p;
    }
    return null;
  }

  int get itemCount => items.fold<int>(0, (n, i) => n + i.quantity);

  /// "1x Artisanal Sourdough Loaf, 1x Butter Croissants Box".
  String get itemsSummary =>
      items.map((i) => '${i.quantity}x ${i.name}').join(', ');

  /// What a list row calls the order: "Lunch plate x2", or "Lunch plate x2 +1
  /// more" when it holds other items too.
  String get listTitle {
    if (items.isEmpty) return shopName;
    final first = items.first;
    final base = '${first.name} x${first.quantity}';
    final more = items.length - 1;
    return more > 0 ? '$base +$more more' : base;
  }

  /// The 6-character code a shop checks at the counter.
  String? get pickupCode {
    final d = raw['pickupDetails'];
    final c = d is Map ? d['pickupCode']?.toString().trim() : null;
    return c == null || c.isEmpty ? null : c;
  }

  Map<String, dynamic> get _delivery {
    final d = raw['deliveryDetails'];
    return d is Map ? Map<String, dynamic>.from(d) : const {};
  }

  DateTime? get estimatedDelivery =>
      DateTime.tryParse('${_delivery['estimatedDeliveryTime']}');

  /// The courier's quoted minutes, when no clock time was sent.
  int? get courierMinutes => courierEstimate(raw).estMinutes;

  /// The note left for the rider.
  String? get deliveryNote {
    final n = _delivery['instructions']?.toString().trim();
    return n == null || n.isEmpty ? null : n;
  }

  /// When the order was handed over (delivered or picked up), else when it
  /// was completed.
  DateTime? get handedOverAt {
    final p = raw['pickupDetails'];
    final stamps = raw['statusTimestamps'];
    final candidates = [
      _delivery['deliveredAt'],
      if (p is Map) p['pickedUpAt'],
      if (stamps is Map) stamps['completedAt'],
    ];
    for (final c in candidates) {
      final t = c == null ? null : DateTime.tryParse('$c');
      if (t != null) return t;
    }
    return null;
  }

  Map<String, dynamic> get _payment {
    final p = raw['payment'];
    return p is Map ? Map<String, dynamic>.from(p) : const {};
  }

  String? get paymentStatus => _payment['paymentStatus']?.toString();

  bool get isCash => paymentMethod == 'cash';
  bool get isMobileMoney => paymentMethod == 'mobile_money';

  /// Mobile-money has really been taken (so a cancel means a refund).
  bool get paidByMobileMoney => isMobileMoney && paymentStatus == 'completed';

  /// What the server has actually paid back so far (0 when nothing). A
  /// part-refunded order stays 'completed' and carries this amount.
  num get refundedAmount {
    final v = _payment['refundedAmount'];
    return v is num && v > 0 ? v : 0;
  }

  /// Some of the money went back, but not all of it.
  bool get isPartlyRefunded =>
      paymentStatus == 'completed' && refundedAmount > 0 && refundedAmount < total;

  /// "Mobile Money" / "Cash on pickup" / "Cash on delivery".
  String get paymentLabel {
    if (isCash) return isDelivery ? 'Cash on delivery' : 'Cash on pickup';
    if (isMobileMoney) return 'Mobile Money';
    return 'Payment';
  }

  /// "Total Paid" once money has moved, else "Total".
  String get totalLabel => paidByMobileMoney ||
          paymentStatus == 'refunded' ||
          paymentStatus == 'refund_pending'
      ? 'Total Paid'
      : 'Total';

  /// The order's refund state for a cancelled order, or null.
  String? get refundLabel => switch (paymentStatus) {
        'refunded' => 'Refunded ${rwf(total)} to Mobile Money',
        'refund_pending' => 'Refund on its way',
        _ => null,
      };

  /// What this order is called on a pill.
  String get statusLabel => switch (status) {
        'pending_payment' ||
        'pending' =>
          isCash ? 'Waiting for shop' : 'Awaiting payment',
        'paid' => 'Paid',
        'confirmed' => 'Confirmed',
        'preparing' => 'Preparing',
        'ready_for_pickup' => 'Ready for pickup',
        'out_for_delivery' => 'On the way',
        'completed' => 'Completed',
        'cancelled' => 'Cancelled',
        _ => status.replaceAll('_', ' '),
      };

  /// One honest sentence about where the order is.
  String get statusMessage => switch (status) {
        'pending_payment' || 'pending' => isCash
            ? 'Waiting for the shop to accept your order.'
            : 'Waiting for your payment.',
        'paid' => 'Paid. Waiting for the shop to confirm.',
        'confirmed' => 'The shop has confirmed your order.',
        'preparing' => 'The shop is getting your order ready.',
        'ready_for_pickup' => isDelivery
            ? 'Your order is ready to go out.'
            : 'Your order is bagged and waiting!',
        'out_for_delivery' => 'Your order is on its way.',
        'completed' => isDelivery ? 'Delivered. Enjoy!' : 'Picked up. Enjoy!',
        'cancelled' => 'This order was cancelled.',
        _ => '',
      };

  /// The full stepper (detail screen): pickup Paid/Confirmed/Prep/Ready/Picked
  /// up, delivery Paid/Confirmed/Prep/On the way/Delivered.
  OrderSteps get steps {
    final labels = [
      isCash ? 'Placed' : 'Paid',
      'Confirmed',
      'Prep',
      isDelivery ? 'On the way' : 'Ready',
      isDelivery ? 'Delivered' : 'Picked up',
    ];
    final current = switch (status) {
      'pending_payment' || 'pending' => isCash ? 0 : -1,
      'paid' => 0,
      'confirmed' => 1,
      'preparing' => 2,
      'ready_for_pickup' || 'out_for_delivery' => 3,
      'completed' => 4,
      _ => -1,
    };
    return OrderSteps(labels, current, finished: status == 'completed');
  }

  /// The short stepper on the tracking screen (delivery only).
  OrderSteps get trackingSteps {
    const labels = ['Confirmed', 'Preparing', 'On The Way', 'Delivered'];
    final current = switch (status) {
      'confirmed' => 0,
      'preparing' => 1,
      'ready_for_pickup' || 'out_for_delivery' => 2,
      'completed' => 3,
      _ => -1,
    };
    return OrderSteps(labels, current, finished: status == 'completed');
  }

  Map<String, dynamic> get _impact {
    final i = raw['impact'];
    return i is Map ? Map<String, dynamic>.from(i) : const {};
  }

  double? _netImpact(String key) {
    final v = _impact[key];
    if (v is! num || v <= 0) return null;
    final reversed = _impact['reversedFraction'];
    final keep =
        reversed is num ? (1 - reversed.toDouble()).clamp(0.0, 1.0) : 1.0;
    final net = v.toDouble() * keep;
    return net > 0 ? net : null;
  }

  /// Kilograms of food kept from waste (set by the server at completion).
  double? get rescuedKg => _netImpact('kg');

  /// Estimated kilograms of CO2 avoided (set by the server at completion).
  double? get co2eKg => _netImpact('co2e');

  /// Meals rescued (set by the server at completion).
  double? get rescuedMeals => _netImpact('meals');

  /// The ids of the listings in this order, for finding its pickup window.
  String get listingIdsKey => items
      .map((i) => i.listingId)
      .where((id) => id.isNotEmpty)
      .toSet()
      .join(',');
}

/// "1.8 kg" / "0.4 kg" - one decimal, never "0.0".
String kgLabel(double kg) {
  final v = kg < 0.1 ? 0.1 : kg;
  return '${v.toStringAsFixed(1)} kg';
}
