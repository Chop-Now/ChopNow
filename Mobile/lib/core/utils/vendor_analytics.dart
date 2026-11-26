import 'vendor_dashboard.dart' show groupedNumber;

/// The shop's sales over time, as GET /analytics/business/series sends it
/// (Stitch flow 9C, Analytics).

enum SalesRange { week, month, year }

extension SalesRangeWords on SalesRange {
  String get label => switch (this) {
        SalesRange.week => 'Week',
        SalesRange.month => 'Month',
        SalesRange.year => 'Year',
      };

  /// The query value the server expects.
  String get key => name;

  /// "this week", for the sentence under the chart.
  String get phrase => switch (this) {
        SalesRange.week => 'the last 7 days',
        SalesRange.month => 'this month',
        SalesRange.year => 'the last 12 months',
      };

  /// What one bar stands for.
  String get unit => switch (this) {
        SalesRange.week => 'day',
        SalesRange.month => 'week',
        SalesRange.year => 'month',
      };
}

num _n(dynamic v) => v is num ? v : (num.tryParse('$v') ?? 0);

class SalesBucket {
  const SalesBucket({required this.label, required this.sales, required this.orders, this.start});

  final String label;
  final num sales;
  final int orders;
  final DateTime? start;
}

class SalesSeries {
  const SalesSeries({
    this.totalSales = 0,
    this.completedOrders = 0,
    this.mealsRescued = 0,
    this.buckets = const [],
    this.shopName,
  });

  final num totalSales;
  final int completedOrders;
  final num mealsRescued;
  final List<SalesBucket> buckets;
  final String? shopName;

  factory SalesSeries.fromJson(dynamic data) {
    final j = data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
    return SalesSeries(
      totalSales: _n(j['totalSales']),
      completedOrders: _n(j['completedOrders']).toInt(),
      mealsRescued: _n(j['mealsRescued']),
      shopName: j['shopName']?.toString(),
      buckets: [
        if (j['buckets'] is List)
          for (final b in j['buckets'] as List)
            if (b is Map)
              SalesBucket(
                label: '${b['label'] ?? ''}',
                sales: _n(b['sales']),
                orders: _n(b['orders']).toInt(),
                start: DateTime.tryParse('${b['start']}'),
              ),
      ],
    );
  }

  /// The largest bar's amount (0 when there are no sales).
  num get peak => buckets.fold<num>(0, (a, b) => b.sales > a ? b.sales : a);

  bool get hasSales => totalSales > 0 || completedOrders > 0;

  /// The best bar, or null when nothing was sold.
  SalesBucket? get best {
    SalesBucket? top;
    for (final b in buckets) {
      if (b.sales > 0 && (top == null || b.sales > top.sales)) top = b;
    }
    return top;
  }

  /// What an order brings in on average, or null with no orders.
  num? get averageOrder => completedOrders == 0 ? null : (totalSales / completedOrders).round();
}

/// "38k", "1.2M", "950": a short amount for a chart label.
String compactRwf(num n) {
  final v = n.abs();
  final sign = n < 0 ? '-' : '';
  if (v >= 1000000) {
    final m = v / 1000000;
    return '$sign${m >= 10 ? m.round() : _trim(m.toStringAsFixed(1))}M';
  }
  if (v >= 1000) {
    final k = v / 1000;
    return '$sign${k >= 10 ? k.round() : _trim(k.toStringAsFixed(1))}k';
  }
  return '$sign${v.round()}';
}

String _trim(String s) => s.contains('.') ? s.replaceFirst(RegExp(r'\.?0+$'), '') : s;

/// "1,200 RWF · 3 orders" for a tapped bar.
String bucketSummary(SalesBucket b) =>
    '${groupedNumber(b.sales)} RWF · ${b.orders} ${b.orders == 1 ? 'order' : 'orders'}';
