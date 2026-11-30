import 'dart:async';

import 'package:chopnow/core/api/api_endpoints.dart';
import 'package:chopnow/features/impact/badges_screen.dart';
import 'package:chopnow/features/impact/impact_method_screen.dart';
import 'package:chopnow/features/impact/impact_over_time_screen.dart';
import 'package:chopnow/features/impact/impact_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/discovery_kit.dart';
import '../helpers/fake_dio_adapter.dart';
import '../helpers/fake_secure_storage.dart';
import '../helpers/impact_kit.dart';
import '../helpers/load_fonts.dart';
import '../helpers/orders_host.dart';
import '../helpers/orders_kit.dart';

late List<RequestOptions> _calls;
late Map<String, dynamic> _impact;
late Map<String, dynamic> _method;
late List<Map<String, dynamic>> _orders;
Map<String, dynamic>? _badges;
Map<String, Map<String, dynamic>> _series = {};
FutureOr<FakeResponse?> Function(RequestOptions)? _override;
late Nav _nav;
late List<String> _shared;

const _marks = ['/impact/badges', '/impact/over-time', '/impact/how-it-works'];
const _shareChannel = MethodChannel('dev.fluttercommunity.plus/share');

String _iso(DateTime d) => d.toUtc().toIso8601String();

Iterable<RequestOptions> _sent(String path) => _calls.where((c) => c.path == path);

Future<void> _pump(WidgetTester t, Widget screen, {bool signedIn = true, Size? size}) async {
  t.binding.defaultBinaryMessenger.setMockMethodCallHandler(_shareChannel, (call) async {
    _shared.add('${call.method}:${(call.arguments as Map)['text']}');
    return call.method == 'shareWithResult' ? 'dev.fluttercommunity.plus/share/unavailable' : null;
  });
  addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(_shareChannel, null));
  await pumpOrderScreen(t, screen, _nav,
      signedIn: signedIn, extraMarks: _marks, size: size ?? const Size(390, 2600));
  await settle(t);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBrandFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    _impact = impactJson();
    _method = methodologyJson();
    _orders = [];
    _badges = null;
    _series = {};
    _override = null;
    _nav = Nav();
    _shared = [];
    _calls = installFakeApi(extra: (o) async {
      final custom = await _override?.call(o);
      if (custom != null) return custom;
      if (o.method == 'GET' && o.path == AppEndpoints.userImpact) return FakeResponse(200, _impact);
      if (o.method == 'GET' && o.path == AppEndpoints.impactBadges) {
        return _badges == null ? const FakeResponse(404, {'message': 'nope'}) : FakeResponse(200, _badges);
      }
      if (o.method == 'GET' && o.path == AppEndpoints.impactSeries) {
        final range = o.queryParameters['range'];
        return _series[range] == null ? const FakeResponse(404, {'message': 'nope'}) : FakeResponse(200, _series[range]);
      }
      if (o.method == 'GET' && o.path == AppEndpoints.impactMethodology) return FakeResponse(200, _method);
      if (o.method == 'GET' && o.path == AppEndpoints.orders) return FakeResponse(200, {'orders': _orders});
      return null;
    });
  });
  tearDown(FakeSecureStorage.uninstall);

  // ───────────────────────── My Impact ─────────────────────────
  group('My Impact', () {
    testWidgets('shows the totals, milestones and the year of meals', (t) async {
      await _pump(t, const ImpactScreen());

      expect(find.text('Your Impact Summary'), findsOneWidget);
      expect(find.text('YOUR IMPACT'), findsOneWidget);
      expect(find.text('Meals Rescued'), findsOneWidget);
      expect(find.text('Food Saved'), findsOneWidget);
      expect(find.text('CO2e Avoided'), findsOneWidget);
      expect(find.text('Water Saved'), findsOneWidget);
      expect(find.textContaining('24'), findsWidgets);
      expect(find.textContaining('18.4 kg'), findsOneWidget);
      expect(find.textContaining('46.0 kg'), findsOneWidget);
      expect(find.textContaining('1,840 L'), findsOneWidget);
      expect(find.text('Estimates, worked out when each order is collected.'), findsOneWidget);

      expect(find.text('Milestones'), findsOneWidget);
      expect(find.text('All Badges'), findsOneWidget);
      expect(find.text('Food Waste Warrior'), findsOneWidget);
      expect(find.text('Earned'), findsOneWidget);
      expect(find.text('Carbon Crusader'), findsOneWidget);
      expect(find.text('46 / 50 kg CO2e'), findsOneWidget);

      expect(find.text('Meals Rescued Over Time'), findsOneWidget);
      expect(find.text('Last 12 months'), findsOneWidget);
      expect(find.text('24 Total'), findsOneWidget);
      expect(find.text('How we calculate impact'), findsOneWidget);
      expect(find.text('Good Food, Not Waste'), findsOneWidget);
      // Something was rescued, so no first-rescue prompt.
      expect(find.text('Your impact starts with your first rescue'), findsNothing);
      await closeOrderSocket(t);
    });

    testWidgets('every link goes where it says', (t) async {
      await _pump(t, const ImpactScreen());
      await tapIt(t, find.text('All Badges'));
      expect(_nav.last, '/impact/badges');
      await closeOrderSocket(t);
    });

    testWidgets('a milestone opens the badges', (t) async {
      await _pump(t, const ImpactScreen());
      await tapIt(t, find.text('Carbon Crusader'));
      expect(_nav.last, '/impact/badges');
      await closeOrderSocket(t);
    });

    testWidgets('the chart opens Impact over time', (t) async {
      await _pump(t, const ImpactScreen());
      await tapIt(t, find.text('Meals Rescued Over Time'));
      expect(_nav.last, '/impact/over-time');
      await closeOrderSocket(t);
    });

    testWidgets('the method link opens How we calculate impact', (t) async {
      await _pump(t, const ImpactScreen());
      await tapIt(t, find.text('How we calculate impact'));
      expect(_nav.last, '/impact/how-it-works');
      await closeOrderSocket(t);
    });

    testWidgets('nothing rescued yet: invites the first rescue, badges all to go', (t) async {
      _impact = impactJson(
          meals: 0, kg: 0, co2: 0, water: 0, orders: 0, moneySaved: 0,
          perMonth: List.filled(12, 0));
      await _pump(t, const ImpactScreen());
      expect(find.text('Your impact starts with your first rescue'), findsOneWidget);
      expect(find.text('0 Total'), findsOneWidget);
      expect(find.text('Earned'), findsNothing);
      expect(find.text('First Rescue'), findsOneWidget);
      await tapIt(t, find.text('Find a deal'));
      expect(_nav.last, '/home');
      await closeOrderSocket(t);
    });

    testWidgets('a failed load can be retried', (t) async {
      var failing = true;
      _override = (o) => failing && o.path == AppEndpoints.userImpact
          ? const FakeResponse(500, {'message': 'Pricing hiccup'})
          : null;
      await _pump(t, const ImpactScreen());
      expect(find.text('We could not load your impact'), findsOneWidget);
      failing = false;
      await tapIt(t, find.text('Try again'));
      expect(find.text('Your Impact Summary'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('signed out: asks to log in and asks the server nothing', (t) async {
      await _pump(t, const ImpactScreen(), signedIn: false);
      expect(find.text('Log in to see your impact'), findsOneWidget);
      expect(_sent(AppEndpoints.userImpact), isEmpty);
      await tapIt(t, find.text('Log in'));
      expect(_nav.last, '/auth/login');
      await closeOrderSocket(t);
    });
  });

  // ───────────────────────── Impact over time ─────────────────────────
  group('Impact over time', () {
    void completed(String id, String shop, DateTime when, Map<String, dynamic> impact,
        {String items = 'Artisanal Sourdough Loaf'}) {
      _orders.add(orderJson(
        id: id,
        status: 'completed',
        shop: shop,
        street: 'Kiyovu',
        timestamps: {'completedAt': _iso(when)},
        impact: impact,
        items: [orderItem('l-$id', items, 1800, 2)],
      ));
    }

    testWidgets('month view: bars, totals and the CO2e so far', (t) async {
      await _pump(t, ImpactOverTimeScreen(clock: () => kNow));
      expect(find.text('IMPACT OVER TIME'), findsOneWidget);
      expect(find.text('Your impact over time'), findsOneWidget);
      expect(find.text('Week'), findsOneWidget);
      expect(find.text('Month'), findsOneWidget);
      expect(find.text('Year'), findsOneWidget);
      expect(find.text('Meals Rescued per Month'), findsOneWidget);
      expect(find.text('24 meals in the last 12 months'), findsOneWidget);
      expect(find.text('CO2e Emissions Avoided'), findsOneWidget);
      expect(find.text('Cumulative reduction'), findsOneWidget);
      expect(find.text('45.6 kg'), findsOneWidget);
      // The peak month is labelled with its value.
      expect(find.text('6'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('the latest three counted rescues, with what they saved', (t) async {
      completed('a', 'Brioche Bakery Kigali', DateTime(2026, 11, 21, 17, 35),
          {'meals': 2, 'kg': 1.2, 'co2e': 1.8});
      completed('b', 'Meze Fresh Kigali', DateTime(2026, 11, 12, 18, 38),
          {'meals': 2, 'kg': 1.5, 'co2e': 2.4}, items: 'Fresh Salad Bowl');
      completed('c', 'Inzora Rooftop Cafe', DateTime(2026, 10, 8, 16, 20),
          {'meals': 1, 'kg': 0.8, 'co2e': 1.1});
      completed('d', 'Old Shop', DateTime(2026, 9, 1, 10), {'meals': 1, 'kg': 0.8, 'co2e': 1.1});
      await _pump(t, ImpactOverTimeScreen(clock: () => kNow));

      expect(find.text('Recent orders'), findsOneWidget);
      expect(find.text('Latest 3'), findsOneWidget);
      expect(find.text('Brioche Bakery Kigali'), findsOneWidget);
      expect(find.text('Yesterday, 5:35 pm'), findsOneWidget);
      expect(find.text('+1.8 kg CO2e saved • 1.2 kg food'), findsOneWidget);
      expect(find.text('12 Nov, 6:38 pm'), findsOneWidget);
      expect(find.text('+2.4 kg CO2e saved • 1.5 kg food'), findsOneWidget);
      expect(find.text('Inzora Rooftop Cafe'), findsOneWidget);
      expect(find.text('Old Shop'), findsNothing);
      await tapIt(t, find.text('Meze Fresh Kigali'));
      expect(_nav.last, '/orders/b');
      await closeOrderSocket(t);
    });

    testWidgets('no rescues yet: says when they will appear', (t) async {
      await _pump(t, ImpactOverTimeScreen(clock: () => kNow));
      expect(find.text('Your rescues will show up here after your first completed order.'),
          findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('Week switches to the last seven days from the orders', (t) async {
      completed('a', 'Brioche Bakery Kigali', DateTime(2026, 11, 22, 9), {'meals': 3, 'co2e': 2.0});
      completed('b', 'Meze Fresh Kigali', DateTime(2026, 11, 18, 9), {'meals': 2, 'co2e': 1.0});
      await _pump(t, ImpactOverTimeScreen(clock: () => kNow));
      await tapIt(t, find.text('Week'));
      expect(find.text('Meals Rescued per Day'), findsOneWidget);
      expect(find.text('5 meals in the last 7 days'), findsOneWidget);
      expect(find.text('3.0 kg'), findsOneWidget);
      await tapIt(t, find.text('Month'));
      expect(find.text('Meals Rescued per Month'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('Year says it is not available when the server cannot give it', (t) async {
      await _pump(t, ImpactOverTimeScreen(clock: () => kNow));
      await tapIt(t, find.text('Year'));
      expect(find.text('Meals Rescued per Year'), findsOneWidget);
      expect(find.text('Not available yet'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets("Year shows the server's years", (t) async {
      _series['year'] = {
        'range': 'year',
        'buckets': [
          {'label': '2025', 'meals': 2, 'co2': 3.0},
          {'label': '2026', 'meals': 6, 'co2': 9.5},
        ],
        'totals': {'meals': 8, 'co2': 12.5},
      };
      await _pump(t, ImpactOverTimeScreen(clock: () => kNow));
      await tapIt(t, find.text('Year'));
      expect(find.text('Meals Rescued per Year'), findsOneWidget);
      expect(find.text('8 meals in all'), findsOneWidget);
      expect(find.text('2025'), findsOneWidget);
      expect(find.text('2026'), findsOneWidget);
      expect(find.text('12.5 kg'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets("Week prefers the server's days (Kigali time) over the phone's own orders", (t) async {
      completed('a', 'Brioche Bakery Kigali', DateTime(2026, 11, 22, 9), {'meals': 3, 'co2e': 2.0});
      _series['week'] = {
        'range': 'week',
        'buckets': [
          for (final d in ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'])
            {'label': d, 'meals': d == 'Fri' ? 7 : 0, 'co2': d == 'Fri' ? 4.0 : 0},
        ],
        'totals': {'meals': 7, 'co2': 4.0},
      };
      await _pump(t, ImpactOverTimeScreen(clock: () => kNow));
      await tapIt(t, find.text('Week'));
      expect(find.text('7 meals in the last 7 days'), findsOneWidget);
      expect(find.text('4.0 kg'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('the method link opens How we calculate impact', (t) async {
      await _pump(t, ImpactOverTimeScreen(clock: () => kNow));
      await tapIt(t, find.text('How we calculate these numbers'));
      expect(_nav.last, '/impact/how-it-works');
      await closeOrderSocket(t);
    });

    testWidgets('a failed load can be retried', (t) async {
      var failing = true;
      _override = (o) => failing && o.path == AppEndpoints.userImpact
          ? const FakeResponse(500, {'message': 'Pricing hiccup'})
          : null;
      await _pump(t, ImpactOverTimeScreen(clock: () => kNow));
      expect(find.text('We could not load your impact'), findsOneWidget);
      failing = false;
      await tapIt(t, find.text('Try again'));
      expect(find.text('Meals Rescued per Month'), findsOneWidget);
      await closeOrderSocket(t);
    });
  });

  // ───────────────────────── Badges ─────────────────────────
  group('Badges', () {
    testWidgets('every badge with its progress, earned first', (t) async {
      await _pump(t, const BadgesScreen());
      expect(find.text('Your Badges'), findsOneWidget);
      expect(find.text('MILESTONES & IMPACT'), findsOneWidget);
      expect(find.text('Featured Milestones'), findsOneWidget);

      final names = ['First Rescue', 'Food Waste Warrior', 'Carbon Crusader', 'Kigali Legend'];
      final tops = [for (final n in names) t.getTopLeft(find.text(n)).dy];
      expect(tops, orderedEquals([...tops]..sort()));

      expect(find.text('Earned'), findsNWidgets(2));
      expect(find.text('24 / 20 Completed'), findsOneWidget);
      expect(find.text('92%'), findsOneWidget);
      expect(find.text('46 / 50 kg CO2e'), findsOneWidget);
      expect(find.text('4 kg to unlock!'), findsOneWidget);
      expect(find.text('24%'), findsOneWidget);
      expect(find.text('76 meals to unlock!'), findsOneWidget);
      expect(find.text('Automatic Tracking'), findsOneWidget);
      // No earned-on dates: the server does not record them.
      expect(find.textContaining('Earned 12'), findsNothing);
      await closeOrderSocket(t);
    });

    testWidgets("shows the server's badges, with the day each was earned", (t) async {
      final year = DateTime.now().year;
      _badges = {
        'badges': [
          {
            'id': 'first_rescue',
            'name': 'First Rescue',
            'goal': 'Rescue your first meal',
            'about': 'Your first meal kept good food out of the bin.',
            'metric': 'meals',
            'target': 1,
            'value': 24,
            'earned': true,
            'earnedAt': DateTime(year, 3, 5, 12).toUtc().toIso8601String(),
            'percent': 100,
          },
          {
            'id': 'food_waste_warrior',
            'name': 'Food Waste Warrior',
            'goal': '20+ meals rescued',
            'about': 'Rescue 20 or more meals.',
            'metric': 'meals',
            'target': 20,
            'value': 24,
            'earned': true,
            'earnedAt': DateTime(year, 5, 28, 12).toUtc().toIso8601String(),
            'percent': 100,
          },
          {
            'id': 'weekend_hero',
            'name': 'Weekend Hero',
            'goal': 'A new badge the app has never heard of',
            'about': 'Added on the server later.',
            'metric': 'co2',
            'target': 10,
            'value': 5,
            'earned': false,
            'earnedAt': null,
            'percent': 50,
          },
        ],
      };
      await _pump(t, const BadgesScreen());
      expect(find.text('Earned 5 Mar'), findsOneWidget);
      expect(find.text('Earned 28 May'), findsOneWidget);
      // A badge only the server knows about still shows, with its progress.
      expect(find.text('Weekend Hero'), findsOneWidget);
      expect(find.text('5 / 10 kg CO2e'), findsOneWidget);
      // The built-in list is not used when the server answers.
      expect(find.text('Kigali Legend'), findsNothing);

      await tapIt(t, find.text('Food Waste Warrior'));
      expect(find.text('Milestone Achieved • Earned'), findsOneWidget);
      expect(find.text('28 May'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets("My Impact's milestones come from the server's badges too", (t) async {
      _badges = {
        'badges': [
          {
            'id': 'first_rescue',
            'name': 'First Rescue',
            'goal': 'Rescue your first meal',
            'about': 'x',
            'metric': 'meals',
            'target': 1,
            'value': 24,
            'earned': true,
            'earnedAt': DateTime.now().toUtc().toIso8601String(),
            'percent': 100,
          },
          {
            'id': 'weekend_hero',
            'name': 'Weekend Hero',
            'goal': 'Ten kilograms',
            'about': 'y',
            'metric': 'co2',
            'target': 10,
            'value': 5,
            'earned': false,
            'earnedAt': null,
            'percent': 50,
          },
        ],
      };
      await _pump(t, const ImpactScreen());
      expect(find.text('First Rescue'), findsOneWidget);
      expect(find.text('Weekend Hero'), findsOneWidget);
      expect(find.text('Food Waste Warrior'), findsNothing);
      await closeOrderSocket(t);
    });

    testWidgets('without the server badges, falls back to the totals (no dates)', (t) async {
      await _pump(t, const BadgesScreen());
      expect(find.text('Earned'), findsNWidgets(2));
      expect(find.textContaining('Earned 5'), findsNothing);
      await closeOrderSocket(t);
    });

    testWidgets('a badge in progress opens its sheet and can be closed', (t) async {
      await _pump(t, const BadgesScreen());
      await tapIt(t, find.text('Carbon Crusader'));
      expect(find.text('In progress • 92% there'), findsOneWidget);
      expect(find.text('PROGRESS'), findsOneWidget);
      expect(find.text('46.0 kg CO2e'), findsOneWidget);
      expect(find.text('Target: 50 kg'), findsOneWidget);
      expect(find.text('STATUS'), findsOneWidget);
      expect(find.text('To go'), findsOneWidget);
      expect(find.text('Milestone Goal (50 kg CO2e)'), findsOneWidget);
      expect(find.text('92% Complete'), findsOneWidget);
      expect(find.byIcon(Symbols.lock), findsWidgets);

      await tapIt(t, find.byIcon(Symbols.close));
      expect(find.text('PROGRESS'), findsNothing);
      await closeOrderSocket(t);
    });

    testWidgets('an earned badge says so', (t) async {
      await _pump(t, const BadgesScreen());
      await tapIt(t, find.text('Food Waste Warrior'));
      expect(find.text('Milestone Achieved • Earned'), findsOneWidget);
      expect(find.text('24 Meals'), findsOneWidget);
      expect(find.text('Target: 20'), findsOneWidget);
      expect(find.text('Goal reached'), findsOneWidget);
      expect(find.text('100% Complete'), findsOneWidget);
      expect(
        find.textContaining('rescuing 20 or more meals'),
        findsWidgets,
      );
      await closeOrderSocket(t);
    });

    testWidgets('Share my impact shares the real totals', (t) async {
      await _pump(t, const BadgesScreen());
      await tapIt(t, find.text('Food Waste Warrior'));
      await tapIt(t, find.text('Share my impact'));
      expect(_shared, hasLength(1));
      expect(_shared.single, contains('24 meals rescued'));
      expect(_shared.single, contains('18.4 kg of food kept from waste'));
      await closeOrderSocket(t);
    });

    testWidgets('Keep exploring badges closes the sheet', (t) async {
      await _pump(t, const BadgesScreen());
      await tapIt(t, find.text('Kigali Legend'));
      expect(find.text('Keep exploring badges'), findsOneWidget);
      await tapIt(t, find.text('Keep exploring badges'));
      expect(find.text('Keep exploring badges'), findsNothing);
      await closeOrderSocket(t);
    });

    testWidgets('the method link opens How we calculate impact', (t) async {
      await _pump(t, const BadgesScreen());
      await tapIt(t, find.text('How we calculate impact'));
      expect(_nav.last, '/impact/how-it-works');
      await closeOrderSocket(t);
    });

    testWidgets('nothing earned yet', (t) async {
      _impact = impactJson(meals: 0, kg: 0, co2: 0, water: 0, orders: 0, perMonth: List.filled(12, 0));
      await _pump(t, const BadgesScreen());
      expect(find.text('Earned'), findsNothing);
      expect(find.text('0%'), findsNWidgets(4));
      expect(find.text('1 meal to unlock!'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('a failed load can be retried', (t) async {
      var failing = true;
      _override = (o) => failing && o.path == AppEndpoints.userImpact
          ? const FakeResponse(500, {'message': 'Pricing hiccup'})
          : null;
      await _pump(t, const BadgesScreen());
      expect(find.text('We could not load your badges'), findsOneWidget);
      failing = false;
      await tapIt(t, find.text('Try again'));
      expect(find.text('Your Badges'), findsOneWidget);
      await closeOrderSocket(t);
    });
  });

  // ───────────────────────── How we calculate impact ─────────────────────────
  group('How we calculate impact', () {
    testWidgets('explains the three steps and shows the server factor table', (t) async {
      await _pump(t, const ImpactMethodScreen());
      expect(find.text('METHODOLOGY & DATA'), findsOneWidget);
      expect(find.text('1. Meals Rescued'), findsOneWidget);
      expect(find.text('2. Food Rescued (kg)'), findsOneWidget);
      expect(find.text('3. CO2e & Water Saved'), findsOneWidget);
      // Honest about what is not counted.
      expect(find.textContaining('methane avoided from landfill is not counted'), findsOneWidget);

      expect(find.text('Factors by Category'), findsOneWidget);
      expect(find.text('4 CATEGORIES'), findsOneWidget);
      expect(find.text('Fruits & Veg'), findsOneWidget);
      expect(find.text('0.80 kg'), findsOneWidget);
      expect(find.text('0.6 kg'), findsOneWidget);
      expect(find.text('500 L'), findsOneWidget);
      expect(find.text('Dairy & Eggs'), findsOneWidget);
      expect(find.text('1,200 L'), findsOneWidget);
      // Our own estimates are marked, and the mark is explained.
      expect(find.text('Baked Goods *'), findsOneWidget);
      expect(find.text('Prepared Meals *'), findsOneWidget);
      expect(find.textContaining('* Our own estimate'), findsOneWidget);
      // Stitch's invented categories are not there.
      expect(find.text('Organic Veggies'), findsNothing);
      expect(find.text('Instant Food'), findsNothing);
      // Sources and version come from the server.
      expect(find.textContaining('Poore & Nemecek'), findsOneWidget);
      expect(find.text('Factors version 2026-10'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('no estimate mark when every factor is published', (t) async {
      for (final c in _method['categories'] as List) {
        (c as Map<String, dynamic>)['basis'] = 'published';
      }
      await _pump(t, const ImpactMethodScreen());
      expect(find.textContaining('* Our own estimate'), findsNothing);
      expect(find.text('Baked Goods'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('the explanation stays when the table cannot load, and retries', (t) async {
      var failing = true;
      _override = (o) => failing && o.path == AppEndpoints.impactMethodology
          ? const FakeResponse(500, {'message': 'nope'})
          : null;
      await _pump(t, const ImpactMethodScreen());
      expect(find.text('1. Meals Rescued'), findsOneWidget);
      expect(find.text('We could not load the factor table right now.'), findsOneWidget);
      failing = false;
      await tapIt(t, find.text('Try again'));
      expect(find.text('Fruits & Veg'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('Got it goes back to My Impact', (t) async {
      await _pump(t, const ImpactMethodScreen());
      await tapIt(t, find.text('Got it, back to My Impact'));
      expect(_nav.last, '/impact');
      await closeOrderSocket(t);
    });
  });
}
