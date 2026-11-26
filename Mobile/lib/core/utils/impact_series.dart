import '../models/impact_model.dart';
import '../models/order_model.dart';
import 'order_display.dart';

/// The numbers behind the "Impact over time" chart, worked out from real
/// data: the server's 12 months, or the person's own orders for the last week.

enum ImpactRange { week, month, year }

class ImpactBar {
  const ImpactBar(this.label, this.value);

  /// One letter under the bar: "M", "J"...
  final String label;
  final double value;
}

class ImpactSeries {
  const ImpactSeries({
    required this.bars,
    required this.cumulativeCo2,
    required this.meals,
    required this.co2,
    required this.title,
    required this.caption,
  });

  /// Meals rescued per day (week) or per month (month); the last bar is today
  /// or this month.
  final List<ImpactBar> bars;

  /// Running total of CO2e avoided after each bar.
  final List<double> cumulativeCo2;
  final int meals;
  final double co2;
  final String title;
  final String caption;

  double get maxValue => bars.fold<double>(0, (m, b) => b.value > m ? b.value : m);
}

List<double> _running(List<double> values) {
  var sum = 0.0;
  return [for (final v in values) sum += v];
}

/// The server's last 12 months.
ImpactSeries monthSeries(Impact impact) {
  final months = impact.months;
  final meals = months.fold<int>(0, (s, m) => s + m.meals);
  final co2 = months.fold<double>(0, (s, m) => s + m.co2);
  return ImpactSeries(
    bars: [
      for (final m in months)
        ImpactBar(m.month.isEmpty ? '' : m.month[0], m.meals.toDouble()),
    ],
    cumulativeCo2: _running([for (final m in months) m.co2]),
    meals: meals,
    co2: co2,
    title: 'Meals Rescued per Month',
    caption: '$meals ${meals == 1 ? 'meal' : 'meals'} in the last 12 months',
  );
}

const _weekdays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

/// A range as the server sends it (`GET /analytics/impact/series`): buckets of
/// meals and CO2e, oldest first. Null if the answer cannot be read.
ImpactSeries? seriesFromServer(dynamic data, ImpactRange range) {
  if (data is! Map || data['buckets'] is! List) return null;
  final buckets = [
    for (final b in data['buckets'] as List)
      if (b is Map) b,
  ];
  num n(dynamic v) => v is num ? v : (num.tryParse('$v') ?? 0);
  final totals = data['totals'] is Map ? data['totals'] as Map : const {};
  final meals = totals['meals'] != null
      ? n(totals['meals']).round()
      : buckets.fold<int>(0, (s, b) => s + n(b['meals']).round());
  final co2 = totals['co2'] != null
      ? n(totals['co2']).toDouble()
      : buckets.fold<double>(0, (s, b) => s + n(b['co2']).toDouble());
  final unit = meals == 1 ? 'meal' : 'meals';
  return ImpactSeries(
    bars: [
      for (final b in buckets)
        ImpactBar(
          () {
            final label = '${b['label'] ?? ''}';
            if (range == ImpactRange.year) return label;
            return label.isEmpty ? '' : label[0];
          }(),
          n(b['meals']).toDouble(),
        ),
    ],
    cumulativeCo2: _running([for (final b in buckets) n(b['co2']).toDouble()]),
    meals: meals,
    co2: co2,
    title: switch (range) {
      ImpactRange.week => 'Meals Rescued per Day',
      ImpactRange.month => 'Meals Rescued per Month',
      ImpactRange.year => 'Meals Rescued per Year',
    },
    caption: switch (range) {
      ImpactRange.week => '$meals $unit in the last 7 days',
      ImpactRange.month => '$meals $unit in the last 12 months',
      ImpactRange.year => '$meals $unit in all',
    },
  );
}

/// A chart with nothing to draw yet (while a range loads or when the server
/// cannot give it).
ImpactSeries emptySeries(ImpactRange range, {String? caption}) => ImpactSeries(
      bars: const [],
      cumulativeCo2: const [],
      meals: 0,
      co2: 0,
      title: switch (range) {
        ImpactRange.week => 'Meals Rescued per Day',
        ImpactRange.month => 'Meals Rescued per Month',
        ImpactRange.year => 'Meals Rescued per Year',
      },
      caption: caption ?? 'Nothing to show yet',
    );

/// The last 7 days (today last), from the person's own completed orders.
/// What a refund took back is already taken off each order's figures.
ImpactSeries weekSeries(List<Order> orders, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final days = [for (var i = 6; i >= 0; i--) today.subtract(Duration(days: i))];
  final meals = List<double>.filled(7, 0);
  final co2 = List<double>.filled(7, 0);
  for (final o in orders) {
    if (!o.isCompleted) continue;
    final at = (o.handedOverAt ?? o.createdAt)?.toLocal();
    if (at == null) continue;
    final i = days.indexWhere((d) => d == DateTime(at.year, at.month, at.day));
    if (i < 0) continue;
    meals[i] += o.rescuedMeals ?? 0;
    co2[i] += o.co2eKg ?? 0;
  }
  final total = meals.fold<double>(0, (s, v) => s + v).round();
  return ImpactSeries(
    bars: [
      for (var i = 0; i < 7; i++)
        ImpactBar(_weekdays[days[i].weekday - 1], meals[i].roundToDouble()),
    ],
    cumulativeCo2: _running(co2),
    meals: total,
    co2: co2.fold<double>(0, (s, v) => s + v),
    title: 'Meals Rescued per Day',
    caption: '$total ${total == 1 ? 'meal' : 'meals'} in the last 7 days',
  );
}

/// The latest completed orders that counted towards impact, newest first.
List<Order> recentRescues(List<Order> orders, {int count = 3}) {
  final counted = orders
      .where((o) =>
          o.isCompleted &&
          (o.rescuedMeals != null || o.co2eKg != null || o.rescuedKg != null))
      .toList()
    ..sort((a, b) {
      final ta = a.handedOverAt ?? a.createdAt;
      final tb = b.handedOverAt ?? b.createdAt;
      if (ta == null && tb == null) return 0;
      if (ta == null) return 1;
      if (tb == null) return -1;
      return tb.compareTo(ta);
    });
  return counted.take(count).toList();
}

/// "+1.8 kg CO2e saved • 1.2 kg food", leaving out what the server did not count.
String? rescueChip(Order o) {
  final co2 = o.co2eKg;
  final kg = o.rescuedKg;
  final parts = [
    if (co2 != null) '+${kgLabel(co2)} CO2e saved',
    if (kg != null) '${kgLabel(kg)} food',
  ];
  return parts.isEmpty ? null : parts.join(' • ');
}

/// A number with thousands separators: 1840 -> "1,840".
String thousands(num n) {
  final s = n.round().abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return (n.round() < 0 ? '-' : '') + b.toString();
}

/// One decimal: 46 -> "46.0".
String oneDecimal(double v) => v.toStringAsFixed(1);
