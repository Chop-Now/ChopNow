/// A `GET /analytics/impact/my` answer for a consumer: twelve months ending in
/// [endMonth] (1-12) of [endYear], with [perMonth] meals in each listed month.
Map<String, dynamic> impactJson({
  int meals = 24,
  double kg = 18.4,
  double co2 = 46.0,
  int water = 1840,
  int orders = 9,
  int moneySaved = 12500,
  List<int>? perMonth,
  int endMonth = 11,
  int endYear = 2026,
}) {
  const names = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final counts = perMonth ?? const [0, 1, 1, 2, 1, 2, 3, 3, 3, 6, 2, 0];
  final months = <Map<String, dynamic>>[];
  for (var i = 0; i < 12; i++) {
    final index = (endMonth - 1 - (11 - i)) % 12;
    final year = endYear - (endMonth - 1 - (11 - i) < 0 ? 1 : 0);
    final m = counts[i];
    months.add({
      'month': names[index],
      'year': year,
      'meals': m,
      'co2': m * 1.9,
      'water': m * 80,
      'kg': m * 0.8,
      'orders': m,
    });
  }
  return {
    'mealsRescued': meals,
    'co2Saved': co2,
    'waterSaved': water,
    'foodWasteSaved': kg,
    'ordersCount': orders,
    'estimated': true,
    'factorsVersion': '2026-10',
    'moneySaved': moneySaved,
    'monthlyData': months,
  };
}

/// A `GET /analytics/impact/methodology` answer.
Map<String, dynamic> methodologyJson() => {
      'version': '2026-10',
      'categories': [
        {'key': 'fruit-veg', 'label': 'Fruits & Veg', 'basis': 'published', 'defaultWeightKg': 0.8, 'co2ePerKg': 0.6, 'waterPerKg': 500},
        {'key': 'dairy', 'label': 'Dairy & Eggs', 'basis': 'published', 'defaultWeightKg': 0.4, 'co2ePerKg': 4, 'waterPerKg': 1200},
        {'key': 'baked-goods', 'label': 'Baked Goods', 'basis': 'estimate', 'defaultWeightKg': 0.3, 'co2ePerKg': 1.4, 'waterPerKg': 1500},
        {'key': 'meals', 'label': 'Prepared Meals', 'basis': 'estimate', 'defaultWeightKg': 0.45, 'co2ePerKg': 3, 'waterPerKg': 1500},
      ],
      'sources': [
        {'name': 'Poore & Nemecek (2018), Science 360', 'use': 'greenhouse gas emissions per kg of food'},
        {'name': 'Mekonnen & Hoekstra (2011, 2012)', 'use': 'litres of water per kg of food'},
      ],
    };
