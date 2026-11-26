import 'package:chopnow/core/models/impact_model.dart';
import 'package:chopnow/core/utils/impact_badges.dart';
import 'package:chopnow/core/utils/impact_series.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/discovery_kit.dart';
import 'helpers/impact_kit.dart';
import 'helpers/orders_kit.dart';

Impact _impact({int meals = 24, double co2 = 46}) =>
    Impact.fromJson(impactJson(meals: meals, co2: co2));

String _iso(DateTime d) => d.toUtc().toIso8601String();

void main() {
  group('Impact.fromJson', () {
    test('reads the server fields', () {
      final i = _impact();
      expect(i.meals, 24);
      expect(i.kg, 18.4);
      expect(i.co2, 46.0);
      expect(i.water, 1840);
      expect(i.orders, 9);
      expect(i.moneySaved, 12500);
      expect(i.months, hasLength(12));
      expect(i.months.last.month, 'Nov');
      expect(i.months.first.month, 'Dec');
      expect(i.isEmpty, isFalse);
    });

    test('an empty or odd answer is zeros, not a crash', () {
      expect(Impact.fromJson(const {}).isEmpty, isTrue);
      final odd = Impact.fromJson({'mealsRescued': '7', 'foodWasteSaved': null, 'monthlyData': 'x'});
      expect(odd.meals, 7);
      expect(odd.kg, 0);
      expect(odd.months, isEmpty);
    });

    test('the methodology reads the server table and marks estimates', () {
      final m = ImpactMethod.fromJson(methodologyJson());
      expect(m.version, '2026-10');
      expect(m.categories, hasLength(4));
      expect(m.categories.first.published, isTrue);
      expect(m.categories[2].published, isFalse);
      expect(m.categories[1].co2ePerKg, 4);
      expect(m.sources.first.use, contains('greenhouse'));
    });
  });

  group('badges', () {
    BadgeProgress find(List<BadgeProgress> l, String id) =>
        l.firstWhere((b) => b.badge.id == id);

    test('are earned exactly when a total reaches the target', () {
      final all = badgeProgress(_impact(meals: 24, co2: 46));
      expect(find(all, 'first_rescue').earned, isTrue);
      expect(find(all, 'food_waste_warrior').earned, isTrue);
      expect(find(all, 'carbon_crusader').earned, isFalse);
      expect(find(all, 'kigali_legend').earned, isFalse);
      expect(badgeProgress(_impact(meals: 20, co2: 50)).where((b) => b.earned).length, 3);
      expect(badgeProgress(_impact(meals: 19, co2: 49.9)).where((b) => b.earned).length, 1);
      expect(badgeProgress(_impact(meals: 0, co2: 0)).where((b) => b.earned), isEmpty);
    });

    test('progress text matches the design wording', () {
      final all = badgeProgress(_impact());
      final carbon = find(all, 'carbon_crusader');
      expect(carbon.progressText, '46 / 50 kg CO2e');
      expect(carbon.leftText, '4 kg to unlock!');
      expect(carbon.percent, 92);
      final warrior = find(all, 'food_waste_warrior');
      expect(warrior.progressText, '24 / 20');
      expect(warrior.percent, 100);
      final legend = find(all, 'kigali_legend');
      expect(legend.leftText, '76 meals to unlock!');
    });

    test('percent never says 100 before it is earned', () {
      final p = find(badgeProgress(_impact(meals: 99)), 'kigali_legend');
      expect(p.earned, isFalse);
      expect(p.percent, 99);
      expect(find(badgeProgress(_impact(meals: 99)), 'kigali_legend').leftText, '1 meal to unlock!');
    });

    test('a half kilogram is shown with its decimal', () {
      final p = find(badgeProgress(_impact(co2: 45.5)), 'carbon_crusader');
      expect(p.progressText, '45.5 / 50 kg CO2e');
      expect(p.leftText, '4.5 kg to unlock!');
    });

    test('the two featured are the hardest earned and the nearest to go', () {
      final f = featuredBadges(badgeProgress(_impact(meals: 24, co2: 46)));
      expect(f.map((b) => b.badge.id), ['food_waste_warrior', 'carbon_crusader']);
    });

    test('with nothing earned, the first two to go for are shown', () {
      final f = featuredBadges(badgeProgress(_impact(meals: 0, co2: 0)));
      expect(f, hasLength(2));
      expect(f.every((b) => !b.earned), isTrue);
    });

    test('with everything earned, two earned ones are shown', () {
      final f = featuredBadges(badgeProgress(_impact(meals: 500, co2: 500)));
      expect(f, hasLength(2));
      expect(f.every((b) => b.earned), isTrue);
    });

    test('share text uses only real totals', () {
      final t = shareText(_impact());
      expect(t, contains('24 meals rescued'));
      expect(t, contains('18.4 kg of food kept from waste'));
      expect(t, contains('about 46 kg CO2e avoided'));
      expect(t, contains('chopnow.app'));
      expect(shareText(_impact(meals: 1, co2: 0)), contains('1 meal rescued'));
      expect(shareText(const Impact(meals: 1)), isNot(contains('CO2e')));
    });
  });

  group('month series', () {
    test('has one bar per month, oldest first, with initials', () {
      final s = monthSeries(_impact());
      expect(s.bars, hasLength(12));
      expect(s.bars.first.label, 'D');
      expect(s.bars.last.label, 'N');
      expect(s.meals, 24);
      expect(s.caption, '24 meals in the last 12 months');
      expect(s.maxValue, 6);
    });

    test('cumulative CO2 never goes down and ends at the total', () {
      final s = monthSeries(_impact());
      for (var i = 1; i < s.cumulativeCo2.length; i++) {
        expect(s.cumulativeCo2[i], greaterThanOrEqualTo(s.cumulativeCo2[i - 1]));
      }
      expect(s.cumulativeCo2.last, closeTo(s.co2, 0.0001));
    });

    test('no months means no bars', () {
      final s = monthSeries(const Impact());
      expect(s.bars, isEmpty);
      expect(s.meals, 0);
      expect(s.maxValue, 0);
    });
  });

  group('week series', () {
    // 22 Nov 2026 is a Sunday: the week is Mon 16 .. Sun 22.
    final now = kNow;

    test('seven days ending today, labelled by weekday', () {
      final s = weekSeries(const [], now);
      expect(s.bars.map((b) => b.label).join(), 'MTWTFSS');
      expect(s.meals, 0);
      expect(s.caption, '0 meals in the last 7 days');
    });

    test('puts each completed order on the day it was completed', () {
      final orders = [
        order(orderJson(id: 'a', status: 'completed', timestamps: {'completedAt': _iso(DateTime(2026, 11, 22, 9))}, impact: {'meals': 3, 'kg': 1.5, 'co2e': 2.0})),
        order(orderJson(id: 'b', status: 'completed', timestamps: {'completedAt': _iso(DateTime(2026, 11, 22, 12))}, impact: {'meals': 1, 'co2e': 0.5})),
        order(orderJson(id: 'c', status: 'completed', timestamps: {'completedAt': _iso(DateTime(2026, 11, 18, 18))}, impact: {'meals': 2, 'co2e': 1.0})),
      ];
      final s = weekSeries(orders, now);
      expect(s.bars.last.value, 4);
      expect(s.bars[2].value, 2); // Wed 18
      expect(s.meals, 6);
      expect(s.co2, closeTo(3.5, 0.0001));
      expect(s.cumulativeCo2.last, closeTo(3.5, 0.0001));
      expect(s.caption, '6 meals in the last 7 days');
    });

    test('ignores orders outside the week, not completed, or with no impact', () {
      final orders = [
        order(orderJson(id: 'old', status: 'completed', timestamps: {'completedAt': _iso(DateTime(2026, 11, 10, 9))}, impact: {'meals': 9})),
        order(orderJson(id: 'open', status: 'ready_for_pickup', impact: {'meals': 9})),
        order(orderJson(id: 'none', status: 'completed', timestamps: {'completedAt': _iso(DateTime(2026, 11, 21, 9))})),
      ];
      expect(weekSeries(orders, now).meals, 0);
    });

    test('a refunded share is taken off', () {
      final o = order(orderJson(
          status: 'completed',
          timestamps: {'completedAt': _iso(DateTime(2026, 11, 21, 9))},
          impact: {'meals': 4, 'co2e': 2.0, 'reversedFraction': 0.5}));
      final s = weekSeries([o], now);
      expect(s.meals, 2);
      expect(s.co2, 1.0);
    });
  });

  group('recent rescues', () {
    test('are the latest completed orders that counted, newest first', () {
      final orders = [
        order(orderJson(id: 'a', status: 'completed', timestamps: {'completedAt': _iso(DateTime(2026, 11, 10, 9))}, impact: {'meals': 1})),
        order(orderJson(id: 'b', status: 'completed', timestamps: {'completedAt': _iso(DateTime(2026, 11, 20, 9))}, impact: {'meals': 1})),
        order(orderJson(id: 'c', status: 'cancelled', impact: {'meals': 1})),
        order(orderJson(id: 'd', status: 'completed', timestamps: {'completedAt': _iso(DateTime(2026, 11, 15, 9))})),
        order(orderJson(id: 'e', status: 'completed', timestamps: {'completedAt': _iso(DateTime(2026, 11, 18, 9))}, impact: {'kg': 0.8})),
        order(orderJson(id: 'f', status: 'completed', timestamps: {'completedAt': _iso(DateTime(2026, 11, 1, 9))}, impact: {'meals': 1})),
      ];
      expect(recentRescues(orders).map((o) => o.id), ['b', 'e', 'a']);
      expect(recentRescues(orders, count: 1).map((o) => o.id), ['b']);
    });

    test('the chip leaves out what was not counted', () {
      final both = order(orderJson(status: 'completed', impact: {'kg': 1.2, 'co2e': 1.8}));
      expect(rescueChip(both), '+1.8 kg CO2e saved • 1.2 kg food');
      final kgOnly = order(orderJson(status: 'completed', impact: {'kg': 0.8}));
      expect(rescueChip(kgOnly), '0.8 kg food');
      expect(rescueChip(order()), isNull);
    });
  });

  group('number formats', () {
    test('thousands', () {
      expect(thousands(0), '0');
      expect(thousands(999), '999');
      expect(thousands(1840), '1,840');
      expect(thousands(1234567), '1,234,567');
      expect(thousands(1839.6), '1,840');
    });

    test('oneDecimal', () {
      expect(oneDecimal(46), '46.0');
      expect(oneDecimal(18.44), '18.4');
    });
  });

  group('badges from the server', () {
    Map<String, dynamic> row(String id, {num value = 5, num target = 10, String metric = 'meals', String? earnedAt}) => {
          'id': id,
          'name': 'Badge $id',
          'goal': 'goal',
          'about': 'about',
          'metric': metric,
          'target': target,
          'value': value,
          'earnedAt': earnedAt,
        };

    test('are read, with the day earned', () {
      final b = badgesFromServer([
        row('a', value: 12, target: 10, earnedAt: '2026-03-05T10:00:00.000Z'),
        row('b', metric: 'co2', value: 4.5, target: 50),
      ])!;
      expect(b, hasLength(2));
      expect(b[0].earned, isTrue);
      expect(b[0].earnedAt, DateTime.utc(2026, 3, 5, 10));
      expect(b[0].badge.name, 'Badge a');
      expect(b[1].earned, isFalse);
      expect(b[1].earnedAt, isNull);
      expect(b[1].isMeals, isFalse);
      expect(b[1].leftText, '45.5 kg to unlock!');
    });

    test('rows it cannot read are skipped, and nothing readable is null', () {
      final b = badgesFromServer([
        row('a'),
        {'id': 'x'},
        'junk',
        {...row('c'), 'target': 'ten'},
      ])!;
      expect(b.map((e) => e.badge.id), ['a']);
      expect(badgesFromServer(null), isNull);
      expect(badgesFromServer('nope'), isNull);
      expect(badgesFromServer(const []), isNull);
      expect(badgesFromServer([{'x': 1}]), isNull);
    });
  });

  group('series from the server', () {
    test('week and month use the first letter, year the whole label', () {
      final data = {
        'buckets': [
          {'label': 'Mon', 'meals': 2, 'co2': 1.5},
          {'label': 'Tue', 'meals': 0, 'co2': 0},
          {'label': 'Wed', 'meals': 3, 'co2': 2.0},
        ],
        'totals': {'meals': 5, 'co2': 3.5},
      };
      final week = seriesFromServer(data, ImpactRange.week)!;
      expect(week.bars.map((b) => b.label).join(), 'MTW');
      expect(week.bars.map((b) => b.value), [2, 0, 3]);
      expect(week.cumulativeCo2, [1.5, 1.5, 3.5]);
      expect(week.meals, 5);
      expect(week.co2, 3.5);
      expect(week.title, 'Meals Rescued per Day');
      expect(week.caption, '5 meals in the last 7 days');

      final year = seriesFromServer({
        'buckets': [
          {'label': '2025', 'meals': 1, 'co2': 1},
        ],
      }, ImpactRange.year)!;
      expect(year.bars.single.label, '2025');
      expect(year.meals, 1); // from the buckets when no totals are sent
      expect(year.caption, '1 meal in all');
      expect(year.title, 'Meals Rescued per Year');
    });

    test('an answer it cannot read is null, and an empty chart has nothing to draw', () {
      expect(seriesFromServer(null, ImpactRange.week), isNull);
      expect(seriesFromServer({'buckets': 'x'}, ImpactRange.week), isNull);
      expect(seriesFromServer(const <String, dynamic>{}, ImpactRange.month), isNull);
      final e = emptySeries(ImpactRange.year, caption: 'Loading...');
      expect(e.bars, isEmpty);
      expect(e.maxValue, 0);
      expect(e.caption, 'Loading...');
      expect(emptySeries(ImpactRange.week).caption, 'Nothing to show yet');
    });
  });
}
