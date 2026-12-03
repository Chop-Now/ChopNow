import '../models/impact_model.dart';

/// Milestone badges. The server works them out (and the day each was earned)
/// from the person's counted orders (`GET /analytics/impact/badges`). If it
/// cannot answer (an older server), they are worked out here from the totals,
/// without an earned-on date. Nothing is invented either way.
enum BadgeMetric { meals, co2 }

class ImpactBadge {
  const ImpactBadge({
    required this.id,
    required this.name,
    required this.goal,
    required this.about,
    required this.metric,
    required this.target,
  });

  final String id;
  final String name;

  /// Short goal: "20+ meals rescued".
  final String goal;

  /// One sentence for the detail sheet.
  final String about;
  final BadgeMetric metric;
  final double target;
}

const List<ImpactBadge> kImpactBadges = [
  ImpactBadge(
    id: 'first_rescue',
    name: 'First Rescue',
    goal: 'Rescue your first meal',
    about: 'Your first meal kept good food out of the bin. Every rescue starts here.',
    metric: BadgeMetric.meals,
    target: 1,
  ),
  ImpactBadge(
    id: 'food_waste_warrior',
    name: 'Food Waste Warrior',
    goal: '20+ meals rescued',
    about:
        'You have actively prevented good food from being discarded in Kigali by rescuing 20 or more meals.',
    metric: BadgeMetric.meals,
    target: 20,
  ),
  ImpactBadge(
    id: 'carbon_crusader',
    name: 'Carbon Crusader',
    goal: 'Avoid 50 kg CO2e',
    about: 'Avoid 50 kg of greenhouse gas emissions through the meals you rescue.',
    metric: BadgeMetric.co2,
    target: 50,
  ),
  ImpactBadge(
    id: 'kigali_legend',
    name: 'Kigali Legend',
    goal: '100+ meals rescued',
    about:
        'A hundred meals rescued. You are one of the people keeping good food out of the bin in Kigali.',
    metric: BadgeMetric.meals,
    target: 100,
  ),
];

String _num(double v) =>
    v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);

/// Where a person stands on one badge.
class BadgeProgress {
  const BadgeProgress(this.badge, this.value, {this.earnedAt});

  final ImpactBadge badge;

  /// The day the badge was earned, when the server says (null if not earned,
  /// or not known).
  final DateTime? earnedAt;

  /// Their total for the badge's measure.
  final double value;

  bool get earned => value >= badge.target;

  /// 0..1, how far towards the target.
  double get fraction =>
      badge.target <= 0 ? 1 : (value / badge.target).clamp(0.0, 1.0);

  /// Whole percent, never 100 until the badge is actually earned.
  int get percent => earned ? 100 : (fraction * 100).floor().clamp(0, 99);

  double get left => earned ? 0 : badge.target - value;

  bool get isMeals => badge.metric == BadgeMetric.meals;

  /// "24 / 20" or "46 / 50 kg CO2e".
  String get progressText {
    final shown = isMeals ? value.floorToDouble() : double.parse(value.toStringAsFixed(1));
    return '${_num(shown)} / ${_num(badge.target)}${isMeals ? '' : ' kg CO2e'}';
  }

  /// "4 kg to unlock!" / "6 meals to unlock!".
  String get leftText {
    if (isMeals) {
      final l = left.ceil();
      return '$l ${l == 1 ? 'meal' : 'meals'} to unlock!';
    }
    final l = (left * 10).ceil() / 10;
    return '${_num(l)} kg to unlock!';
  }
}

/// Badges as the server sends them (`{badges: [...]}` rows), in its order.
/// Rows it cannot read are skipped; null if none could be read.
List<BadgeProgress>? badgesFromServer(dynamic rows) {
  if (rows is! List) return null;
  final out = <BadgeProgress>[];
  for (final r in rows) {
    if (r is! Map) continue;
    final target = r['target'];
    final value = r['value'];
    final id = r['id']?.toString();
    final name = r['name']?.toString();
    if (id == null || name == null || target is! num || value is! num) continue;
    out.add(BadgeProgress(
      ImpactBadge(
        id: id,
        name: name,
        goal: r['goal']?.toString() ?? '',
        about: r['about']?.toString() ?? '',
        metric: r['metric'] == 'co2' ? BadgeMetric.co2 : BadgeMetric.meals,
        target: target.toDouble(),
      ),
      value.toDouble(),
      earnedAt: DateTime.tryParse('${r['earnedAt']}'),
    ));
  }
  return out.isEmpty ? null : out;
}

/// Every badge with the person's progress, in display order.
List<BadgeProgress> badgeProgress(Impact impact) => [
      for (final b in kImpactBadges)
        BadgeProgress(
          b,
          b.metric == BadgeMetric.meals ? impact.meals.toDouble() : impact.co2,
        ),
    ];

/// The two shown on My Impact: the hardest badge earned so far and the nearest
/// one still to earn. With nothing earned yet, the first two to go for.
List<BadgeProgress> featuredBadges(List<BadgeProgress> all) {
  final earned = all.where((b) => b.earned).toList();
  final todo = all.where((b) => !b.earned).toList()
    ..sort((a, b) => b.fraction.compareTo(a.fraction));
  final out = <BadgeProgress>[];
  if (earned.isNotEmpty) out.add(earned.last);
  for (final t in todo) {
    if (out.length >= 2) break;
    out.add(t);
  }
  if (out.length < 2) {
    for (final e in earned.reversed.skip(1)) {
      if (out.length >= 2) break;
      out.add(e);
    }
  }
  return out;
}

/// The text people share: only real totals.
String shareText(Impact i) {
  final kg = double.parse(i.kg.toStringAsFixed(1));
  final co2 = double.parse(i.co2.toStringAsFixed(1));
  final parts = <String>[
    '${i.meals} ${i.meals == 1 ? 'meal' : 'meals'} rescued',
    if (i.kg > 0) '${_num(kg)} kg of food kept from waste',
    if (i.co2 > 0) 'about ${_num(co2)} kg CO2e avoided',
  ];
  return 'I have rescued ${parts.join(', ')} with ChopNow. Good Food, Not Waste. https://www.chopnow.app';
}
