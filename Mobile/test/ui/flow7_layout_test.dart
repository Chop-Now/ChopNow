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
import '../helpers/screen_harness.dart';

/// The Impact screens at every supported phone width and at 130% text, with
/// big numbers and long names. The surface is tall so everything is built.

late Map<String, dynamic> _impact;
late Map<String, dynamic> _method;
late List<Map<String, dynamic>> _orders;
bool _failImpact = false;
bool _failMethod = false;

String _iso(DateTime d) => d.toUtc().toIso8601String();

class _Case {
  const _Case(this.name, this.run);

  final String name;
  final Future<void> Function(WidgetTester t, double scale, Size size) run;
}

Future<void> _show(WidgetTester t, Widget screen, double scale, Size size,
    {bool signedIn = true, Future<void> Function()? act}) async {
  await pumpOrderScreen(t, screen, Nav(), size: size, scale: scale, signedIn: signedIn);
  await settle(t);
  await act?.call();
  await settle(t);
}

void _bigNumbers() {
  _impact = impactJson(
    meals: 12345,
    kg: 9876.5,
    co2: 23456.7,
    water: 1234567,
    orders: 900,
    perMonth: const [120, 80, 0, 5, 33, 999, 12, 7, 1, 1000, 450, 2],
  );
}

void _longOrders() {
  for (var i = 0; i < 4; i++) {
    _orders.add(orderJson(
      id: 'o$i',
      status: 'completed',
      shop: 'The Very Long Named Brioche Bakery & Patisserie Cafe Kigali Heights',
      street: 'Nyarutarama Extension Sector, KG 9 Ave Plot 1234',
      timestamps: {'completedAt': _iso(DateTime(2026, 11, 21 - i, 17, 35))},
      impact: {'meals': 12, 'kg': 123.4, 'co2e': 456.7},
      items: [
        orderItem('l1', 'Artisanal Sourdough Loaf with Rosemary, Sea Salt and Olive Oil', 1800, 3),
        orderItem('l2', 'Butter Croissants Box (4 pcs) with Chocolate', 2200, 2),
      ],
    ));
  }
}

final _cases = <_Case>[
  _Case('my impact', (t, s, z) => _show(t, const ImpactScreen(), s, z)),
  _Case('my impact big numbers', (t, s, z) async {
    _bigNumbers();
    await _show(t, const ImpactScreen(), s, z);
  }),
  _Case('my impact nothing yet', (t, s, z) async {
    _impact = impactJson(
        meals: 0, kg: 0, co2: 0, water: 0, orders: 0, moneySaved: 0, perMonth: List.filled(12, 0));
    await _show(t, const ImpactScreen(), s, z);
  }),
  _Case('my impact error', (t, s, z) async {
    _failImpact = true;
    await _show(t, const ImpactScreen(), s, z);
  }),
  _Case('my impact signed out', (t, s, z) => _show(t, const ImpactScreen(), s, z, signedIn: false)),

  _Case('over time month', (t, s, z) async {
    _longOrders();
    await _show(t, ImpactOverTimeScreen(clock: () => kNow), s, z);
  }),
  _Case('over time month big numbers', (t, s, z) async {
    _bigNumbers();
    _longOrders();
    await _show(t, ImpactOverTimeScreen(clock: () => kNow), s, z);
  }),
  _Case('over time week', (t, s, z) async {
    _longOrders();
    await _show(t, ImpactOverTimeScreen(clock: () => kNow), s, z, act: () async {
      await t.tap(find.text('Week'));
    });
  }),
  _Case('over time empty', (t, s, z) => _show(t, ImpactOverTimeScreen(clock: () => kNow), s, z)),
  _Case('over time error', (t, s, z) async {
    _failImpact = true;
    await _show(t, ImpactOverTimeScreen(clock: () => kNow), s, z);
  }),

  _Case('badges', (t, s, z) => _show(t, const BadgesScreen(), s, z)),
  _Case('badges nothing yet', (t, s, z) async {
    _impact = impactJson(meals: 0, kg: 0, co2: 0, water: 0, orders: 0, perMonth: List.filled(12, 0));
    await _show(t, const BadgesScreen(), s, z);
  }),
  _Case('badges all earned', (t, s, z) async {
    _bigNumbers();
    await _show(t, const BadgesScreen(), s, z);
  }),
  _Case('badge sheet in progress', (t, s, z) => _show(t, const BadgesScreen(), s, z, act: () async {
        await t.tap(find.text('Carbon Crusader'));
      })),
  _Case('badge sheet earned', (t, s, z) => _show(t, const BadgesScreen(), s, z, act: () async {
        await t.tap(find.text('Food Waste Warrior'));
      })),
  _Case('badges error', (t, s, z) async {
    _failImpact = true;
    await _show(t, const BadgesScreen(), s, z);
  }),

  _Case('how we calculate', (t, s, z) => _show(t, const ImpactMethodScreen(), s, z)),
  _Case('how we calculate long names', (t, s, z) async {
    (_method['categories'] as List).add({
      'key': 'x',
      'label': 'Fermented Cassava Flour & Traditional Pantry Staples',
      'basis': 'estimate',
      'defaultWeightKg': 12.5,
      'co2ePerKg': 123.4,
      'waterPerKg': 1234567,
    });
    await _show(t, const ImpactMethodScreen(), s, z);
  }),
  _Case('how we calculate table error', (t, s, z) async {
    _failMethod = true;
    await _show(t, const ImpactMethodScreen(), s, z);
  }),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBrandFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    _impact = impactJson();
    _method = methodologyJson();
    _orders = [];
    _failImpact = false;
    _failMethod = false;
    installFakeApi(extra: (o) {
      if (o.method == 'GET' && o.path == AppEndpoints.userImpact) {
        return _failImpact
            ? const FakeResponse(500, {'message': 'Something went wrong on our side. Please try again in a moment.'})
            : FakeResponse(200, _impact);
      }
      if (o.method == 'GET' && o.path == AppEndpoints.impactMethodology) {
        return _failMethod ? const FakeResponse(500, {'message': 'nope'}) : FakeResponse(200, _method);
      }
      if (o.method == 'GET' && o.path == AppEndpoints.orders) {
        return FakeResponse(200, {'orders': _orders});
      }
      return null;
    });
  });
  tearDown(FakeSecureStorage.uninstall);

  for (final c in _cases) {
    for (final size in phoneSizes.entries) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets('${c.name} @ ${size.key} text x$scale', (tester) async {
          await c.run(tester, scale, Size(size.value.width, 3200));
          expect(tester.takeException(), isNull);
          // SNAP=true: one picture per screen at 390 wide, for comparing with the designs.
          if (const bool.fromEnvironment('SNAP') && size.key == 'stitch_390x844' && scale == 1.0) {
            await expectLater(find.byType(MaterialApp),
                matchesGoldenFile('goldens/snap/flow7_${c.name.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')}.png'));
          }
          await closeOrderSocket(tester);
        });
      }
    }
  }
}
