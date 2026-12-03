/// A person's rescue impact as the server reports it
/// (`GET /analytics/impact/my`). Every figure is an estimate the server works
/// out when an order completes; refunded shares are already taken off.
class Impact {
  const Impact({
    this.meals = 0,
    this.kg = 0,
    this.co2 = 0,
    this.water = 0,
    this.orders = 0,
    this.moneySaved = 0,
    this.months = const [],
  });

  final int meals;

  /// Kilograms of food kept from waste.
  final double kg;

  /// Estimated kilograms of CO2e avoided.
  final double co2;

  /// Estimated litres of water saved.
  final int water;

  /// Completed orders that counted.
  final int orders;

  /// Money saved against the shops' own original prices, in RWF.
  final int moneySaved;

  /// The last 12 months, oldest first, the last being this month.
  final List<ImpactMonth> months;

  bool get isEmpty => orders == 0 && meals == 0;

  factory Impact.fromJson(Map<String, dynamic> json) {
    num n(dynamic v) => v is num ? v : (num.tryParse('$v') ?? 0);
    final raw = json['monthlyData'];
    return Impact(
      meals: n(json['mealsRescued']).round(),
      kg: n(json['foodWasteSaved']).toDouble(),
      co2: n(json['co2Saved']).toDouble(),
      water: n(json['waterSaved']).round(),
      orders: n(json['ordersCount']).round(),
      moneySaved: n(json['moneySaved']).round(),
      months: raw is List
          ? [
              for (final m in raw)
                if (m is Map) ImpactMonth.fromJson(Map<String, dynamic>.from(m)),
            ]
          : const [],
    );
  }
}

class ImpactMonth {
  const ImpactMonth({
    required this.month,
    required this.year,
    this.meals = 0,
    this.kg = 0,
    this.co2 = 0,
    this.water = 0,
    this.orders = 0,
  });

  /// "Jan", "Feb"...
  final String month;
  final int year;
  final int meals;
  final double kg;
  final double co2;
  final int water;
  final int orders;

  factory ImpactMonth.fromJson(Map<String, dynamic> json) {
    num n(dynamic v) => v is num ? v : (num.tryParse('$v') ?? 0);
    return ImpactMonth(
      month: '${json['month'] ?? ''}',
      year: n(json['year']).round(),
      meals: n(json['meals']).round(),
      kg: n(json['kg']).toDouble(),
      co2: n(json['co2']).toDouble(),
      water: n(json['water']).round(),
      orders: n(json['orders']).round(),
    );
  }
}

/// How the server estimates impact (`GET /analytics/impact/methodology`).
class ImpactMethod {
  const ImpactMethod({
    this.version = '',
    this.categories = const [],
    this.sources = const [],
  });

  final String version;
  final List<ImpactCategory> categories;
  final List<ImpactSource> sources;

  factory ImpactMethod.fromJson(Map<String, dynamic> json) {
    final cats = json['categories'];
    final srcs = json['sources'];
    return ImpactMethod(
      version: '${json['version'] ?? ''}',
      categories: cats is List
          ? [
              for (final c in cats)
                if (c is Map) ImpactCategory.fromJson(Map<String, dynamic>.from(c)),
            ]
          : const [],
      sources: srcs is List
          ? [
              for (final s in srcs)
                if (s is Map)
                  ImpactSource('${s['name'] ?? ''}', '${s['use'] ?? ''}'),
            ]
          : const [],
    );
  }
}

class ImpactCategory {
  const ImpactCategory({
    required this.key,
    required this.label,
    required this.published,
    required this.weightKg,
    required this.co2ePerKg,
    required this.waterPerKg,
  });

  final String key;
  final String label;

  /// The factors come from published data (false = our own estimate).
  final bool published;
  final double weightKg;
  final double co2ePerKg;
  final double waterPerKg;

  factory ImpactCategory.fromJson(Map<String, dynamic> json) {
    double d(dynamic v) => v is num ? v.toDouble() : (double.tryParse('$v') ?? 0);
    return ImpactCategory(
      key: '${json['key'] ?? ''}',
      label: '${json['label'] ?? json['key'] ?? ''}',
      published: json['basis'] == 'published',
      weightKg: d(json['defaultWeightKg']),
      co2ePerKg: d(json['co2ePerKg']),
      waterPerKg: d(json['waterPerKg']),
    );
  }
}

class ImpactSource {
  const ImpactSource(this.name, this.use);

  final String name;
  final String use;
}
