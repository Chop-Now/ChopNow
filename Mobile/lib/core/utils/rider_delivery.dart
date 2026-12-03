import 'dart:math' as math;

import 'order_helpers.dart' show Json;
import 'vendor_dashboard.dart' show kigaliTime;

// What the rider screens say about a delivery (Stitch flow 10B), from the JSON
// the server sends (GET /deliveries/available and /deliveries/my).

Json _m(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

num _n(dynamic v) => v is num ? v : (num.tryParse('$v') ?? 0);

DateTime? _d(dynamic v) => v == null ? null : DateTime.tryParse('$v');

String idOf(Json d) => '${d['_id'] ?? d['id']}';

String statusOfDelivery(Json d) => '${d['status']}';

/// The fee the rider earns.
num feeOf(Json d) => _n(d['deliveryFee']);

String orderIdOf(Json d) {
  final o = d['order'];
  return o is Map ? '${o['_id'] ?? o['id'] ?? ''}' : '${o ?? ''}';
}

String orderNumberOfDelivery(Json d) {
  final n = '${_m(d['order'])['orderNumber'] ?? ''}'.trim();
  return n.isEmpty ? '' : (n.startsWith('#') ? n : '#$n');
}

String vendorName(Json d) => '${_m(d['pickupLocation'])['businessName'] ?? 'the shop'}';

String pickupAddress(Json d) => '${_m(d['pickupLocation'])['address'] ?? ''}'.trim();

String dropoffAddress(Json d) => '${_m(d['dropoffLocation'])['address'] ?? ''}'.trim();

String recipientName(Json d) => '${_m(d['dropoffLocation'])['recipientName'] ?? 'the customer'}'.trim();

String? recipientPhone(Json d) {
  final p = '${_m(d['dropoffLocation'])['recipientPhone'] ?? ''}'.trim();
  return p.isEmpty ? null : p;
}

String? vendorPhone(Json d) {
  final p = '${_m(d['pickupLocation'])['contactPhone'] ?? ''}'.trim();
  return p.isEmpty ? null : p;
}

String? dropoffNote(Json d) {
  final p = '${_m(d['dropoffLocation'])['instructions'] ?? ''}'.trim();
  return p.isEmpty ? null : p;
}

/// "Kacyiru, Kigali" from a full address: the part after the street, else the whole.
String areaOf(String address) {
  final parts = [for (final p in address.split(',')) if (p.trim().isNotEmpty) p.trim()];
  if (parts.isEmpty) return 'Kigali';
  if (parts.length == 1) return parts.first;
  final area = parts.length > 1 ? parts[1] : parts.first;
  return area.toLowerCase() == 'kigali' ? 'Kigali' : '$area, Kigali';
}

/// [longitude, latitude] as the server stores a point, or null.
List<double>? pointOf(dynamic location) {
  final c = _m(location)['coordinates'];
  if (c is List && c.length >= 2 && c[0] is num && c[1] is num) {
    return [(c[0] as num).toDouble(), (c[1] as num).toDouble()];
  }
  return null;
}

List<double>? pickupPoint(Json d) => pointOf(_m(d['pickupLocation'])['location']);

List<double>? dropoffPoint(Json d) => pointOf(_m(d['dropoffLocation'])['location']);

/// "3.6 km", "850 m".
String distanceLabel(num? km) {
  if (km == null || km <= 0) return '';
  if (km < 1) return '${(km * 1000).round()} m';
  return '${km.toStringAsFixed(1)} km';
}

/// "4 mins", "1h 5m".
String minutesLabel(num? minutes) {
  if (minutes == null || minutes <= 0) return '';
  final m = minutes.round();
  if (m < 60) return '$m ${m == 1 ? 'min' : 'mins'}';
  return m % 60 == 0 ? '${m ~/ 60}h' : '${m ~/ 60}h ${m % 60}m';
}

/// Straight-line distance between two [lng, lat] points, in km.
double haversineKm(List<double> a, List<double> b) {
  const r = 6371.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(b[1] - a[1]), dLng = rad(b[0] - a[0]);
  final h = math.pow(math.sin(dLat / 2), 2) + math.cos(rad(a[1])) * math.cos(rad(b[1])) * math.pow(math.sin(dLng / 2), 2);
  return 2 * r * math.asin(math.min(1, math.sqrt(h)));
}

/// Walking-pace-free estimate: a rider in town averages about 20 km/h.
int estimateMinutes(double km) => math.max(1, (km / 20 * 60).round());

/// A link that opens the phone's map app with directions to [point].
Uri directionsUri(List<double> point) =>
    Uri.parse('https://www.google.com/maps/dir/?api=1&destination=${point[1]},${point[0]}&travelmode=driving');

/// Where a delivery is in the rider's day.
enum RiderStage { toPickup, atPickup, toCustomer, atCustomer, done, closed }

/// The delivery the rider is working on now: assigned, picked up or on the way.
Json? activeDelivery(List<Json> mine) {
  for (final d in mine) {
    if (const ['assigned', 'picked_up', 'in_transit'].contains(statusOfDelivery(d))) return d;
  }
  return null;
}

/// The stage from the server's status plus what the rider has tapped since
/// ("Arrived at pickup", "Arrived at customer").
RiderStage stageOfDelivery(Json d, {bool arrivedAtPickup = false, bool arrivedAtCustomer = false}) {
  switch (statusOfDelivery(d)) {
    case 'assigned':
      return arrivedAtPickup ? RiderStage.atPickup : RiderStage.toPickup;
    case 'picked_up':
    case 'in_transit':
      return arrivedAtCustomer ? RiderStage.atCustomer : RiderStage.toCustomer;
    case 'delivered':
      return RiderStage.done;
    default:
      return RiderStage.closed;
  }
}

DateTime? deliveredAt(Json d) => _d(_m(d['statusTimestamps'])['deliveredAt']);

/// What the rider earned and how many deliveries were completed on Kigali's
/// current day.
({int count, num earned}) todayOf(List<Json> mine, DateTime now) {
  final k = kigaliTime(now);
  var count = 0;
  num earned = 0;
  for (final d in mine) {
    if (statusOfDelivery(d) != 'delivered') continue;
    final t = deliveredAt(d);
    if (t == null) continue;
    final x = kigaliTime(t);
    if (x.year == k.year && x.month == k.month && x.day == k.day) {
      count++;
      earned += feeOf(d);
    }
  }
  return (count: count, earned: earned);
}

/// "6.8k", "11.5k", "950", "0".
String compactMoney(num n) {
  if (n >= 1000) {
    final k = n / 1000;
    final s = k >= 10 ? k.round().toString() : k.toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '');
    return '${s}k';
  }
  return '${n.round()}';
}

/// One bar of the week: Monday first, as `GET /rider/earnings` sends it.
class DayBar {
  const DayBar(this.letter, this.amount, this.today);
  final String letter;
  final num amount;
  final bool today;
}

List<DayBar> weekBars(List<dynamic>? weekly, DateTime now) {
  const letters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
  // The server groups by weekday in the server's own time, Monday = 0.
  final todayIndex = (kigaliTime(now).weekday + 6) % 7;
  return [
    for (var i = 0; i < 7; i++)
      DayBar(letters[i], (weekly != null && i < weekly.length) ? _n(weekly[i]) : 0, i == todayIndex),
  ];
}

/// "14 Oct – 20 Oct": the seven days up to today.
String weekRangeLabel(DateTime now) {
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final end = kigaliTime(now);
  final start = end.subtract(const Duration(days: 6));
  return '${start.day} ${m[start.month - 1]} – ${end.day} ${m[end.month - 1]}';
}

/// How long the rider has to answer a request before it is let go.
const int kRequestSeconds = 45;

/// "Brioche Artisan Bakery → Kacyiru".
String routeLabel(Json d) => '${vendorName(d)} → ${areaOf(dropoffAddress(d)).split(',').first}';
