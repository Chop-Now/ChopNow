import '../models/business_model.dart';
import 'order_helpers.dart';

/// Kigali is UTC+2 all year. "Today" on the dashboard means Kigali's day, not
/// whatever the phone's clock is set to.
DateTime kigaliTime(DateTime t) => t.toUtc().add(const Duration(hours: 2));

bool _sameKigaliDay(DateTime a, DateTime b) {
  final x = kigaliTime(a), y = kigaliTime(b);
  return x.year == y.year && x.month == y.month && x.day == y.day;
}

String _status(Json o) => '${o['status']}';

DateTime? _date(dynamic v) => v == null ? null : DateTime.tryParse('$v');

Json _map(dynamic v) =>
    v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

/// What the shop earns on an order (never the delivery fee): `vendorAmount`,
/// else the items subtotal.
num orderEarnings(Json o) {
  final p = _map(o['pricing']);
  final v = p['vendorAmount'] ?? p['subtotal'];
  return v is num ? v : 0;
}

/// One bar in the sales chart.
class SalesBar {
  const SalesBar(this.label, this.amount);
  final String label;
  final num amount;
}

class DashboardNumbers {
  const DashboardNumbers({
    this.salesToday = 0,
    this.bars = const [],
    this.toPrepare = 0,
    this.completedToday = 0,
    this.surplusLeft = 0,
    this.activeOrders = 0,
    this.pendingOrders = 0,
    this.mealsMonth = 0,
    this.kgMonth = 0,
    this.co2eMonth = 0,
  });

  final num salesToday;
  final List<SalesBar> bars;

  /// New orders waiting for the shop plus orders being prepared.
  final int toPrepare;
  final int completedToday;

  /// Items still on offer across the shop's live deals.
  final int surplusLeft;

  /// Orders the shop still has to deal with (new + in progress).
  final int activeOrders;

  /// Orders that have not been accepted yet.
  final int pendingOrders;
  final num mealsMonth;
  final num kgMonth;
  final num co2eMonth;
}

/// The dashboard's figures from the shop's orders and listings.
DashboardNumbers dashboardNumbers({
  required List<Json> orders,
  required List<Json> listings,
  required DateTime now,
}) {
  num sales = 0;
  var toPrepare = 0, completed = 0, active = 0, pending = 0;
  final byHour = <int, num>{};
  num meals = 0, kg = 0, co2 = 0;
  final k = kigaliTime(now);

  for (final o in orders) {
    final status = _status(o);
    final created = _date(o['createdAt']);
    final tab = vendorTabFor(o);
    if (tab == 'new') {
      pending++;
      toPrepare++;
      active++;
    } else if (tab == 'active') {
      active++;
      if (status == 'confirmed' || status == 'preparing') toPrepare++;
    }

    if (created != null &&
        _sameKigaliDay(created, now) &&
        tab != 'hidden' &&
        status != 'cancelled') {
      final amount = orderEarnings(o);
      sales += amount;
      final h = kigaliTime(created).hour;
      byHour[h] = (byHour[h] ?? 0) + amount;
    }
    if (status == 'completed') {
      final stamps = _map(o['statusTimestamps']);
      final done = _date(stamps['completedAt']) ?? created;
      if (done != null && _sameKigaliDay(done, now)) completed++;
      if (done != null) {
        final d = kigaliTime(done);
        if (d.year == k.year && d.month == k.month) {
          final imp = _map(o['impact']);
          meals += (imp['meals'] as num?) ?? 0;
          kg += (imp['kg'] as num?) ?? 0;
          co2 += (imp['co2e'] as num?) ?? 0;
        }
      }
    }
  }

  var surplus = 0;
  for (final l in listings) {
    if (_status(l) != 'active') continue;
    final inv = _map(l['inventory']);
    final q = inv['quantity'];
    surplus += q is num ? q.toInt() : 0;
  }

  return DashboardNumbers(
    salesToday: sales,
    bars: _bars(byHour),
    toPrepare: toPrepare,
    completedToday: completed,
    surplusLeft: surplus,
    activeOrders: active,
    pendingOrders: pending,
    mealsMonth: meals,
    kgMonth: kg,
    co2eMonth: co2,
  );
}

/// Sales per hour, shown as at most six bars (hours are merged into equal
/// groups), each labelled with its first hour.
List<SalesBar> _bars(Map<int, num> byHour) {
  if (byHour.isEmpty) return const [];
  final hours = byHour.keys.toList()..sort();
  final first = hours.first, last = hours.last;
  final span = last - first + 1;
  final per = (span / 6).ceil().clamp(1, 24);
  final out = <SalesBar>[];
  for (var h = first; h <= last; h += per) {
    num sum = 0;
    for (var x = h; x < h + per && x <= last; x++) {
      sum += byHour[x] ?? 0;
    }
    out.add(SalesBar('${h.toString().padLeft(2, '0')}:00', sum));
  }
  return out;
}

// ── opening hours ────────────────────────────────────────────────────────────

const _days = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday'
];

/// Whether the shop is open now, from its weekly hours, and the words for it.
class StoreState {
  const StoreState({required this.open, this.detail, this.paused = false});
  final bool open;

  /// The owner switched "pause new orders" on: the shop is not taking orders
  /// whatever its hours say.
  final bool paused;

  /// "Store Open", "Store Closed" or "Orders paused".
  String get headline =>
      paused ? 'Orders paused' : (open ? 'Store Open' : 'Store Closed');

  /// "Open now", "Closed" or "Paused".
  String get short => paused ? 'Paused' : (open ? 'Open now' : 'Closed');

  /// "Closing 20:00", "Opens 08:00", "Closed today", or null when no hours are set.
  final String? detail;
}

int _minutes(String hhmm) {
  final p = hhmm.split(':');
  if (p.length < 2) return -1;
  final h = int.tryParse(p[0]), m = int.tryParse(p[1]);
  return (h == null || m == null) ? -1 : h * 60 + m;
}

StoreState storeState(List<DayHours> hours, DateTime now,
    {bool acceptingOrders = true}) {
  if (!acceptingOrders) {
    return const StoreState(
        open: false, paused: true, detail: 'Not taking new orders');
  }
  if (hours.isEmpty) return const StoreState(open: true);
  final k = kigaliTime(now);
  final today = _days[k.weekday - 1];
  DayHours? forDay(String d) {
    for (final h in hours) {
      if (h.day == d) return h;
    }
    return null;
  }

  final t = forDay(today);
  final nowMin = k.hour * 60 + k.minute;
  if (t != null && !t.closed && t.from != null && t.to != null) {
    final from = _minutes(t.from!), to = _minutes(t.to!);
    if (from >= 0 && to >= 0) {
      if (nowMin >= from && nowMin < to) {
        return StoreState(open: true, detail: 'Closing ${t.to}');
      }
      if (nowMin < from) {
        return StoreState(open: false, detail: 'Opens ${t.from}');
      }
    }
  }
  // Closed now: find the next day it opens.
  for (var i = 1; i <= 7; i++) {
    final name = _days[(k.weekday - 1 + i) % 7];
    final h = forDay(name);
    if (h != null && !h.closed && h.from != null) {
      return StoreState(
          open: false,
          detail:
              i == 1 ? 'Opens tomorrow ${h.from}' : 'Opens $name ${h.from}');
    }
  }
  return const StoreState(open: false, detail: 'Closed');
}

/// "48,600" for a count of RWF.
String groupedNumber(num n) {
  final s = n.round().abs().toString();
  final out = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) out.write(',');
    out.write(s[i]);
  }
  return (n < 0 ? '-' : '') + out.toString();
}
