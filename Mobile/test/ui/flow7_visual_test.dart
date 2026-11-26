@Tags(['golden'])
library;

import 'package:chopnow/core/api/api_endpoints.dart';
import 'package:chopnow/features/impact/badges_screen.dart';
import 'package:chopnow/features/impact/impact_method_screen.dart';
import 'package:chopnow/features/impact/impact_over_time_screen.dart';
import 'package:chopnow/features/impact/impact_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/discovery_kit.dart';
import '../helpers/fake_dio_adapter.dart';
import '../helpers/fake_secure_storage.dart';
import '../helpers/impact_kit.dart';
import '../helpers/load_fonts.dart';
import '../helpers/orders_host.dart';
import '../helpers/orders_kit.dart';

/// Pictures of the Impact screens, to put next to the Stitch designs.
///
///   flutter test --run-skipped --tags golden --update-goldens test/ui/flow7_visual_test.dart

late Map<String, dynamic> _impact;
late List<Map<String, dynamic>> _orders;

String _iso(DateTime d) => d.toUtc().toIso8601String();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBrandFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    _impact = impactJson();
    _orders = [];
    installFakeApi(extra: (o) {
      if (o.method == 'GET' && o.path == AppEndpoints.userImpact) return FakeResponse(200, _impact);
      if (o.method == 'GET' && o.path == AppEndpoints.impactMethodology) {
        return FakeResponse(200, methodologyJson());
      }
      if (o.method == 'GET' && o.path == AppEndpoints.orders) {
        return FakeResponse(200, {'orders': _orders});
      }
      return null;
    });
  });
  tearDown(FakeSecureStorage.uninstall);

  void snap(String name, Size size, Future<void> Function(WidgetTester t, Size size) build) {
    testWidgets(name, (tester) async {
      await build(tester, size);
      await settle(tester);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/flow7_$name.png'));
      await closeOrderSocket(tester);
    });
  }

  void rescues() {
    void add(String id, String shop, String area, DateTime when, String items, Map<String, dynamic> impact) {
      _orders.add(orderJson(
        id: id,
        status: 'completed',
        shop: shop,
        street: area,
        timestamps: {'completedAt': _iso(when)},
        impact: impact,
        items: [orderItem('l-$id', items, 1800, 2)],
      ));
    }

    add('a', 'Brioche Bakery Kigali', 'Kiyovu', DateTime(2026, 11, 21, 17, 35),
        'Artisanal Sourdough Loaves', {'meals': 2, 'kg': 1.2, 'co2e': 1.8});
    add('b', 'Meze Fresh Kigali', 'Kacyiru', DateTime(2026, 11, 12, 18, 38),
        'Fresh Salad Bowl', {'meals': 2, 'kg': 1.5, 'co2e': 2.4});
    add('c', 'Inzora Rooftop Cafe', 'Kacyiru', DateTime(2026, 10, 8, 16, 20),
        'Garlic Focaccia', {'meals': 1, 'kg': 0.8, 'co2e': 1.1});
  }

  snap('01_my_impact', const Size(390, 1700), (t, size) async {
    await pumpOrderScreen(t, const ImpactScreen(), Nav(), size: size);
  });

  snap('02_my_impact_empty', const Size(390, 1500), (t, size) async {
    _impact = impactJson(
        meals: 0, kg: 0, co2: 0, water: 0, orders: 0, moneySaved: 0, perMonth: List.filled(12, 0));
    await pumpOrderScreen(t, const ImpactScreen(), Nav(), size: size);
  });

  snap('03_over_time_month', const Size(390, 1800), (t, size) async {
    rescues();
    await pumpOrderScreen(t, ImpactOverTimeScreen(clock: () => kNow), Nav(), size: size);
  });

  snap('04_over_time_week', const Size(390, 1800), (t, size) async {
    rescues();
    _orders.add(orderJson(
      id: 'w1',
      status: 'completed',
      timestamps: {'completedAt': _iso(DateTime(2026, 11, 20, 12))},
      impact: {'meals': 3, 'kg': 1.5, 'co2e': 2.0},
    ));
    await pumpOrderScreen(t, ImpactOverTimeScreen(clock: () => kNow), Nav(), size: size);
    await settle(t);
    await t.tap(find.text('Week'));
  });

  snap('05_badges', const Size(390, 1500), (t, size) async {
    await pumpOrderScreen(t, const BadgesScreen(), Nav(), size: size);
  });

  snap('06_badge_sheet_earned', const Size(390, 900), (t, size) async {
    await pumpOrderScreen(t, const BadgesScreen(), Nav(), size: const Size(390, 2600));
    await settle(t);
    await t.tap(find.text('Food Waste Warrior'));
    await settle(t);
    t.view.physicalSize = size * 2;
  });

  snap('07_badge_sheet_progress', const Size(390, 900), (t, size) async {
    await pumpOrderScreen(t, const BadgesScreen(), Nav(), size: const Size(390, 2600));
    await settle(t);
    await t.tap(find.text('Carbon Crusader'));
    await settle(t);
    t.view.physicalSize = size * 2;
  });

  snap('08_how_we_calculate', const Size(390, 2300), (t, size) async {
    await pumpOrderScreen(t, const ImpactMethodScreen(), Nav(), size: size);
  });
}
