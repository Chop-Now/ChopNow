import 'package:chopnow/core/api/api_endpoints.dart';
import 'package:chopnow/core/utils/vendor_analytics.dart';
import 'package:chopnow/features/business/analytics/vendor_analytics_screen.dart';
import 'package:chopnow/features/business/more/shop_profile_screen.dart';
import 'package:chopnow/features/business/more/vendor_more_screen.dart';
import 'package:chopnow/features/business/reviews/vendor_reviews_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/discovery_kit.dart';
import '../helpers/fake_dio_adapter.dart';
import '../helpers/fake_secure_storage.dart';
import '../helpers/load_fonts.dart';
import '../helpers/orders_host.dart';
import '../helpers/screen_harness.dart';

/// Reviews, Analytics, Shop profile and More & Settings at every phone size and
/// 130% text, with long names, huge amounts and a long reply.

late Map<String, dynamic> _shop;
late List<Map<String, dynamic>> _reviews;
late Map<String, dynamic> _series;

const _long = 'Brioche Artisan Bakery & Patisserie Kigali Heights Extension Sector Ltd';
const _text = 'The sourdough was still warm and wonderfully crisp! Great initiative to prevent waste in Nyarutarama. The staff had it packaged and ready right at 5pm and the paper bag was a lovely touch.';

DateTime clock() => kNow;

Map<String, dynamic> shop({List<Map<String, dynamic>>? hours}) => {
      '_id': 'b1',
      'name': _long,
      'type': 'bakery',
      'status': 'active',
      'phone': '+250788345678',
      'description': _text,
      'address': {'street': 'KG 9 Ave, Nyarutarama Extension Sector, Kigali, Rwanda'},
      'verification': {'status': 'approved'},
      'rating': {'average': 4.8, 'count': 12345},
      'payoutInfo': {'preferredMethod': 'mobile', 'mobileProvider': 'Airtel', 'mobilePhone': '+250722345678', 'mobileAccountName': _long},
      if (hours != null) 'businessHours': hours,
    };

Map<String, dynamic> review(String id, int rating, {String comment = '', Object? reply}) => {
      '_id': id,
      'rating': rating,
      'comment': comment,
      'customer': {'firstName': 'Maximilienne-Uwimanimpaye', 'lastName': 'X'},
      'createdAt': kNow.subtract(const Duration(hours: 1)).toUtc().toIso8601String(),
      'order': {'orderNumber': 'CN-8501-20261122-AB12CD34'},
      if (reply != null) 'businessResponse': {'comment': reply},
    };

class _Case {
  const _Case(this.name, this.run);

  final String name;
  final Future<void> Function(WidgetTester t, double scale, Size size) run;
}

Future<void> _show(WidgetTester t, Widget screen, double scale, Size size) async {
  await pumpOrderScreen(t, screen, Nav(), size: size, scale: scale, extraMarks: const ['/notifications', '/business/more', '/contact', '/help', '/legal/terms', '/legal/privacy', '/profile/settings', '/business/payouts', '/business/shop', '/business/analytics', '/business/reviews', '/home'], overrides: []);
  await settle(t);
  await t.pump(const Duration(milliseconds: 900));
}

final _cases = <_Case>[
  _Case('reviews', (t, s, z) async {
    _reviews = [
      review('a', 5, comment: _text, reply: _text),
      review('b', 4),
      review('c', 1, comment: 'Wait.'),
    ];
    await _show(t, const VendorReviewsScreen(clock: clock), s, z);
  }),
  _Case('reviews reply box', (t, s, z) async {
    _reviews = [review('a', 2, comment: _text)];
    await _show(t, const VendorReviewsScreen(clock: clock), s, z);
    await t.tap(find.text('Reply'));
    await settle(t);
    await t.tap(find.text('Send Reply'));
    await settle(t);
  }),
  _Case('reviews empty', (t, s, z) async {
    _reviews = [];
    await _show(t, const VendorReviewsScreen(clock: clock), s, z);
  }),
  _Case('analytics month', (t, s, z) async {
    _series = {
      'totalSales': 98765432100,
      'completedOrders': 123456,
      'mealsRescued': 7654321,
      'buckets': [for (final w in ['W1', 'W2', 'W3', 'W4']) {'label': w, 'sales': 91000000, 'orders': 24}],
    };
    await _show(t, const VendorAnalyticsScreen(), s, z);
  }),
  _Case('analytics year (12 bars)', (t, s, z) async {
    _series = {
      'totalSales': 2400000,
      'completedOrders': 900,
      'mealsRescued': 1500,
      'buckets': [for (final m in ['Dec', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov']) {'label': m, 'sales': 1234567, 'orders': 75}],
    };
    await _show(t, const VendorAnalyticsScreen(initial: SalesRangeLayout.year), s, z);
  }),
  _Case('analytics empty', (t, s, z) async {
    _series = {'totalSales': 0, 'completedOrders': 0, 'mealsRescued': 0, 'buckets': [for (final w in ['W1', 'W2', 'W3', 'W4']) {'label': w, 'sales': 0, 'orders': 0}]};
    await _show(t, const VendorAnalyticsScreen(), s, z);
  }),
  _Case('shop profile', (t, s, z) async {
    await _show(t, const ShopProfileScreen(clock: clock), s, z);
  }),
  _Case('shop profile with errors', (t, s, z) async {
    await _show(t, const ShopProfileScreen(clock: clock), s, z);
    await t.enterText(find.byType(TextField).at(0), '');
    await t.enterText(find.byType(TextField).at(1), '1');
    await settle(t);
    await t.tap(find.text('Save changes'));
    await settle(t);
  }),
  _Case('more', (t, s, z) async {
    await _show(t, const VendorMoreScreen(clock: clock), s, z);
  }),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBrandFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    _shop = shop();
    _reviews = [];
    _series = {};
    installFakeApi(extra: (o) {
      if (o.method == 'GET' && o.path == AppEndpoints.myBusinesses) return FakeResponse(200, {'businesses': [_shop]});
      if (o.method == 'GET' && o.path == '/reviews/business/b1') return FakeResponse(200, {'reviews': _reviews, 'total': 12345});
      if (o.method == 'GET' && o.path == AppEndpoints.businessSalesSeries) return FakeResponse(200, _series);
      if (o.method == 'GET' && o.path == '${AppEndpoints.settings}/public') {
        return const FakeResponse(200, {'supportPhone': '+250 788 000 000 ext 12'});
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
          final ex = tester.takeException();
          if (ex != null) fail(ex is FlutterError ? ex.toStringDeep() : '$ex');
          // SNAP=true: one picture per screen at 390 wide, for comparing with the designs.
          if (const bool.fromEnvironment('SNAP') && size.key == 'stitch_390x844' && scale == 1.0) {
            await expectLater(find.byType(MaterialApp),
                matchesGoldenFile('goldens/snap/flow9c_more_${c.name.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')}.png'));
          }
          await closeOrderSocket(tester);
        });
      }
    }
  }
}

/// Short name for the layout cases.
class SalesRangeLayout {
  static const year = SalesRange.year;
}
