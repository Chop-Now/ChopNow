import 'dart:async';

import 'package:chopnow/core/api/api_endpoints.dart';
import 'package:chopnow/core/providers/auth_provider.dart';
import 'package:chopnow/core/utils/vendor_analytics.dart';
import 'package:chopnow/features/business/analytics/vendor_analytics_screen.dart';
import 'package:chopnow/features/business/more/shop_profile_screen.dart';
import 'package:chopnow/features/business/more/vendor_more_screen.dart';
import 'package:chopnow/features/business/reviews/vendor_reviews_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/discovery_kit.dart';
import '../helpers/fake_dio_adapter.dart';
import '../helpers/fake_secure_storage.dart';
import '../helpers/load_fonts.dart';
import '../helpers/orders_host.dart';

late Map<String, dynamic> _shop;
late List<Map<String, dynamic>> _reviews;
FutureOr<FakeResponse?> Function(RequestOptions)? _override;
late List<RequestOptions> _calls;
late Nav _nav;
String? _logoUrl;

Map<String, dynamic> shopJson({String? logo, Map<String, dynamic>? payoutInfo, double rating = 4.8, int reviews = 86, List<Map<String, dynamic>>? hours}) => {
      '_id': 'b1',
      'name': 'Brioche Artisan Bakery',
      'type': 'bakery',
      'status': 'active',
      'phone': '+250788345678',
      'description': 'Fresh sourdough every morning.',
      'address': {'street': 'KG 9 Ave, Nyarutarama'},
      'verification': {'status': 'approved'},
      'rating': {'average': rating, 'count': reviews},
      if (logo != null) 'media': {'logo': logo},
      if (payoutInfo != null) 'payoutInfo': payoutInfo,
      if (hours != null) 'businessHours': hours,
    };

Map<String, dynamic> review(String id, int rating, {String comment = '', String name = 'Aline', Duration ago = const Duration(hours: 1), Object? reply, Object? order}) => {
      '_id': id,
      'rating': rating,
      'comment': comment,
      'customer': {'firstName': name, 'lastName': 'X'},
      'createdAt': kNow.subtract(ago).toUtc().toIso8601String(),
      if (reply != null) 'businessResponse': {'comment': reply},
      if (order != null) 'order': order,
    };

Iterable<RequestOptions> _sent(String method, String path) => _calls.where((c) => c.method == method && c.path == path);

DateTime clock() => kNow;

const _marks = [
  '/notifications',
  '/business/more',
  '/business/shop',
  '/business/payouts',
  '/business/analytics',
  '/business/reviews',
  '/profile/settings',
  '/help',
  '/contact',
  '/legal/terms',
  '/legal/privacy',
  '/home',
  '/auth/login',
];

Future<ProviderContainer> open(WidgetTester t, Widget screen, {Size size = const Size(390, 3200), bool customerToo = true}) async {
  final c = await pumpOrderScreen(
    t,
    screen,
    _nav,
    size: size,
    extraMarks: _marks,
    overrides: [
      shopLogoUploaderProvider.overrideWithValue((id) async => _logoUrl),
    ],
  );
  await settle(t);
  await t.pump(const Duration(milliseconds: 800));
  return c;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBrandFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    _shop = shopJson();
    _reviews = [];
    _override = null;
    _nav = Nav();
    _logoUrl = null;
    _calls = installFakeApi(extra: (o) async {
      final custom = await _override?.call(o);
      if (custom != null) return custom;
      if (o.method == 'GET' && o.path == AppEndpoints.myBusinesses) return FakeResponse(200, {'businesses': [_shop]});
      if (o.method == 'GET' && o.path == '/reviews/business/b1') return FakeResponse(200, {'reviews': _reviews, 'total': _reviews.length});
      if (o.method == 'POST' && o.path.endsWith('/response')) return const FakeResponse(200, {'ok': true});
      if (o.method == 'GET' && o.path == '${AppEndpoints.settings}/public') {
        return const FakeResponse(200, {'supportPhone': '+250 788 000 000', 'supportEmail': 'help@chopnow.app'});
      }
      if (o.method == 'PUT' && o.path == AppEndpoints.businessById('b1')) return const FakeResponse(200, {'ok': true});
      return null;
    });
  });
  tearDown(FakeSecureStorage.uninstall);

  // ───────────────────────── Reviews ─────────────────────────
  group('Customer reviews', () {
    testWidgets('shows the rating, the bars, the counts and each review', (t) async {
      _reviews = [
        review('r1', 5, comment: 'Warm and crisp!', name: 'Aline', ago: const Duration(hours: 1), order: {'orderNumber': 'CN-2841'}),
        review('r2', 5, comment: 'Great value.', name: 'Emmanuel', ago: const Duration(days: 1)),
        review('r3', 4, name: 'Grace', ago: const Duration(days: 2)),
        review('r4', 3, comment: 'Had to wait at the counter.', name: 'Jean', ago: const Duration(days: 3)),
      ];
      await open(t, const VendorReviewsScreen(clock: clock));
      expect(find.text('Customer Reviews'), findsOneWidget);
      expect(find.text('4.3'), findsOneWidget); // (5+5+4+3)/4 = 4.25 -> 4.3
      expect(find.text('4 verified reviews'), findsOneWidget);
      expect(find.text('50%'), findsOneWidget); // five-star share
      expect(find.text('All (4)'), findsOneWidget);
      expect(find.text('With comments (3)'), findsOneWidget);
      expect(find.text('Warm and crisp!'), findsOneWidget);
      expect(find.text('Order #CN-2841'), findsOneWidget);
      expect(find.text('Aline'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('With comments hides the star-only reviews', (t) async {
      _reviews = [review('r1', 5, comment: 'Lovely', name: 'Aline'), review('r2', 4, name: 'Grace')];
      await open(t, const VendorReviewsScreen(clock: clock));
      expect(find.text('Grace'), findsOneWidget);
      await tapIt(t, find.text('With comments (1)'));
      expect(find.text('Grace'), findsNothing);
      expect(find.text('Aline'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('Reply opens a box, Cancel closes it, Send posts the reply to that review', (t) async {
      _reviews = [review('r1', 5, comment: 'Lovely', name: 'Aline')];
      await open(t, const VendorReviewsScreen(clock: clock));
      await tapIt(t, find.text('Reply'));
      expect(find.text('Send Reply'), findsOneWidget);
      await tapIt(t, find.text('Cancel'));
      expect(find.text('Send Reply'), findsNothing);
      await tapIt(t, find.text('Reply'));
      await t.enterText(find.byType(TextField), 'Thank you Aline!');
      await settle(t);
      await tapIt(t, find.text('Send Reply'));
      final post = _sent('POST', '/reviews/r1/response').single;
      expect((post.data as Map)['comment'], 'Thank you Aline!');
      await closeOrderSocket(t);
    });

    testWidgets('an empty reply is refused before anything is sent', (t) async {
      _reviews = [review('r1', 5, comment: 'Lovely')];
      await open(t, const VendorReviewsScreen(clock: clock));
      await tapIt(t, find.text('Reply'));
      await tapIt(t, find.text('Send Reply'));
      expect(find.text('Write a reply first.'), findsOneWidget);
      expect(_calls.where((c) => c.method == 'POST'), isEmpty);
      await closeOrderSocket(t);
    });

    testWidgets("the server's refusal is shown and the box stays open", (t) async {
      _reviews = [review('r1', 5, comment: 'Lovely')];
      _override = (o) async => o.method == 'POST' && o.path.endsWith('/response')
          ? const FakeResponse(403, {'message': 'Not authorized to respond to this review'})
          : null;
      await open(t, const VendorReviewsScreen(clock: clock));
      await tapIt(t, find.text('Reply'));
      await t.enterText(find.byType(TextField), 'Thanks');
      await settle(t);
      await tapIt(t, find.text('Send Reply'));
      expect(find.text('Not authorized to respond to this review'), findsOneWidget);
      expect(find.text('Send Reply'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('an existing reply is shown and can be edited', (t) async {
      _reviews = [review('r1', 5, comment: 'Lovely', reply: 'Thank you so much!')];
      await open(t, const VendorReviewsScreen(clock: clock));
      expect(find.text('Your reply'), findsOneWidget);
      expect(find.text('Thank you so much!'), findsOneWidget);
      await tapIt(t, find.text('Edit reply'));
      expect(t.widget<TextField>(find.byType(TextField)).controller!.text, 'Thank you so much!');
      await closeOrderSocket(t);
    });

    testWidgets('no reviews yet says so', (t) async {
      await open(t, const VendorReviewsScreen(clock: clock));
      expect(find.text('No reviews yet'), findsOneWidget);
      expect(find.text('All (0)'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('a failed load offers Try again', (t) async {
      var fail = true;
      _override = (o) async => (fail && o.path == '/reviews/business/b1') ? const FakeResponse(500, {'message': 'down'}) : null;
      await open(t, const VendorReviewsScreen(clock: clock));
      expect(find.text("We couldn't load your reviews"), findsOneWidget);
      fail = false;
      _reviews = [review('r1', 5, comment: 'Lovely')];
      await tapIt(t, find.text('Try again'));
      expect(find.text('Lovely'), findsOneWidget);
      await closeOrderSocket(t);
    });
  });

  // ───────────────────────── Analytics ─────────────────────────
  group('Analytics', () {
    Map<String, dynamic> series(String range) => switch (range) {
          'week' => {
              'totalSales': 90000,
              'completedOrders': 40,
              'mealsRescued': 61,
              'buckets': [for (final d in ['Fri', 'Sat', 'Sun', 'Mon', 'Tue', 'Wed', 'Thu']) {'label': d, 'sales': 12000, 'orders': 5}],
            },
          'year' => {
              'totalSales': 2400000,
              'completedOrders': 900,
              'mealsRescued': 1500,
              'buckets': [for (final m in ['Dec', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov']) {'label': m, 'sales': 200000, 'orders': 75}],
            },
          _ => {
              'totalSales': 248500,
              'completedOrders': 114,
              'mealsRescued': 162,
              'buckets': [
                {'label': 'W1', 'sales': 38000, 'orders': 20},
                {'label': 'W2', 'sales': 62000, 'orders': 30},
                {'label': 'W3', 'sales': 91000, 'orders': 40},
                {'label': 'W4', 'sales': 57500, 'orders': 24},
              ],
            },
        };

    setUp(() {
      _override = (o) async {
        if (o.method == 'GET' && o.path == AppEndpoints.businessSalesSeries) {
          return FakeResponse(200, series('${o.queryParameters['range']}'));
        }
        return null;
      };
    });

    testWidgets('Month: the totals, the bars and the best week', (t) async {
      await open(t, const VendorAnalyticsScreen());
      expect(find.text('Analytics'), findsOneWidget);
      expect(find.text('Brioche Artisan Bakery'), findsOneWidget);
      expect(find.text('Live Shop'), findsOneWidget);
      expect(find.text('248,500'), findsOneWidget);
      expect(find.text('114'), findsOneWidget);
      expect(find.text('162'), findsOneWidget);
      expect(find.text('Performance Overview'), findsOneWidget);
      for (final w in ['W1', 'W2', 'W3', 'W4']) {
        expect(find.text(w), findsOneWidget);
      }
      expect(find.text('91k'), findsOneWidget);
      expect(find.textContaining('Your best week was W3, with 91,000 RWF.'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('switching range asks the server for that range', (t) async {
      await open(t, const VendorAnalyticsScreen());
      await tapIt(t, find.text('Week'));
      await t.pump(const Duration(milliseconds: 900));
      expect(_calls.where((c) => c.path == AppEndpoints.businessSalesSeries).map((c) => c.queryParameters['range']), containsAll(['month', 'week']));
      expect(find.text('Thu'), findsOneWidget);
      expect(find.text('90,000'), findsOneWidget);
      await tapIt(t, find.text('Year'));
      await t.pump(const Duration(milliseconds: 900));
      expect(find.text('2,400,000'), findsOneWidget);
      expect(find.text('Nov'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('tapping a bar reads its exact amount', (t) async {
      await open(t, const VendorAnalyticsScreen());
      expect(find.text('Tap a bar for the details'), findsOneWidget);
      await tapIt(t, find.text('W2'));
      expect(find.text('W2: 62,000 RWF · 30 orders'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('a quiet period says so', (t) async {
      _override = (o) async => o.path == AppEndpoints.businessSalesSeries
          ? const FakeResponse(200, {
              'totalSales': 0,
              'completedOrders': 0,
              'mealsRescued': 0,
              'buckets': [
                {'label': 'W1', 'sales': 0, 'orders': 0},
                {'label': 'W2', 'sales': 0, 'orders': 0},
              ],
            })
          : null;
      await open(t, const VendorAnalyticsScreen());
      expect(find.textContaining('No completed orders in this month yet'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('a failed load offers Try again', (t) async {
      var fail = true;
      final inner = _override;
      _override = (o) async => (fail && o.path == AppEndpoints.businessSalesSeries) ? const FakeResponse(500, {'message': 'down'}) : inner?.call(o);
      await open(t, const VendorAnalyticsScreen());
      expect(find.text("We couldn't load your analytics"), findsOneWidget);
      fail = false;
      await tapIt(t, find.text('Try again'));
      await t.pump(const Duration(milliseconds: 900));
      expect(find.text('248,500'), findsOneWidget);
      await closeOrderSocket(t);
    });
  });

  // ───────────────────────── Shop profile ─────────────────────────
  group('Shop profile', () {
    testWidgets('starts with what is on file', (t) async {
      await open(t, const ShopProfileScreen(clock: clock));
      expect(find.text('Shop profile'), findsOneWidget);
      final fields = t.widgetList<TextField>(find.byType(TextField)).toList();
      expect(fields[0].controller!.text, 'Brioche Artisan Bakery');
      expect(fields[1].controller!.text, '788 345 678');
      expect(fields[2].controller!.text, 'Fresh sourdough every morning.');
      expect(find.text('KG 9 Ave, Nyarutarama'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('saving sends the name, description and the phone in +250 form', (t) async {
      await open(t, const ShopProfileScreen(clock: clock));
      final fields = find.byType(TextField);
      await t.enterText(fields.at(0), 'Brioche Patisserie');
      await t.enterText(fields.at(1), '0722 111 222');
      await t.enterText(fields.at(2), 'Bread, pastries and more.');
      await settle(t);
      await tapIt(t, find.text('Save changes'));
      final body = _sent('PUT', AppEndpoints.businessById('b1')).single.data as Map;
      expect(body['name'], 'Brioche Patisserie');
      expect(body['phone'], '+250722111222');
      expect(body['description'], 'Bread, pastries and more.');
      await closeOrderSocket(t);
    });

    testWidgets('a missing name or a bad phone stops it before anything is sent', (t) async {
      await open(t, const ShopProfileScreen(clock: clock));
      final fields = find.byType(TextField);
      await t.enterText(fields.at(0), '');
      await t.enterText(fields.at(1), '123');
      await settle(t);
      await tapIt(t, find.text('Save changes'));
      expect(find.text('Enter your shop name.'), findsOneWidget);
      expect(find.text('Enter a Rwandan mobile number, like 788 123 456.'), findsOneWidget);
      expect(_sent('PUT', AppEndpoints.businessById('b1')), isEmpty);
      await closeOrderSocket(t);
    });

    testWidgets("the server's refusal is shown", (t) async {
      _override = (o) async => o.method == 'PUT' ? const FakeResponse(400, {'message': 'Please enter a valid phone number'}) : null;
      await open(t, const ShopProfileScreen(clock: clock));
      await tapIt(t, find.text('Save changes'));
      expect(find.text('Please enter a valid phone number'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('Opening hours opens the hours sheet', (t) async {
      await open(t, const ShopProfileScreen(clock: clock));
      await tapIt(t, find.text('Opening hours'));
      expect(find.text('Store Controls'), findsOneWidget);
      expect(find.text('Save hours'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('an address cannot be edited here and points to support', (t) async {
      await open(t, const ShopProfileScreen(clock: clock));
      expect(find.textContaining('changed through support'), findsOneWidget);
      await tapIt(t, find.text('Contact support'));
      expect(_nav.last, '/contact');
      await closeOrderSocket(t);
    });

    testWidgets('changing the picture uploads it', (t) async {
      _logoUrl = 'https://img.example/logo.jpg';
      await open(t, const ShopProfileScreen(clock: clock));
      await tapIt(t, find.bySemanticsLabel('Change shop picture'));
      expect(_sent('GET', AppEndpoints.myBusinesses).length, greaterThan(1), reason: 'the shop is re-read after the upload');
      await closeOrderSocket(t);
    });
  });

  // ───────────────────────── More & Settings ─────────────────────────
  group('More & Settings', () {
    testWidgets('shows the shop, its rating and whether it takes orders', (t) async {
      _shop = shopJson(hours: [
        for (final d in ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday']) {'day': d, 'from': '00:00', 'to': '23:59', 'closed': false},
      ]);
      await open(t, const VendorMoreScreen(clock: clock));
      expect(find.text('More & Settings'), findsOneWidget);
      expect(find.text('Brioche Artisan Bakery'), findsOneWidget);
      expect(find.text('Verified'), findsOneWidget);
      expect(find.text('Bakery • KG 9 Ave, Kigali'), findsOneWidget);
      expect(find.text('4.8 (86 reviews)'), findsOneWidget);
      expect(find.text('Accepting Orders'), findsOneWidget);
      expect(find.text('ChopNow Vendor Hub v1.0.0'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('each row goes where it says', (t) async {
      final targets = <String, String>{
        'Shop profile': '/business/shop',
        'Payout method': '/business/payouts',
        'Analytics': '/business/analytics',
        'Customer reviews': '/business/reviews',
        'Notifications': '/profile/settings',
        'Help and FAQ': '/help',
        'Contact us': '/contact',
        'Terms of Service': '/legal/terms',
        'Privacy Policy': '/legal/privacy',
      };
      for (final e in targets.entries) {
        _nav = Nav();
        await open(t, const VendorMoreScreen(clock: clock));
        await tapIt(t, find.text(e.key));
        expect(_nav.last, e.value, reason: e.key);
        await closeOrderSocket(t);
      }
    });

    testWidgets('payout and support lines carry what is saved', (t) async {
      _shop = shopJson(payoutInfo: {'preferredMethod': 'mobile', 'mobileProvider': 'MTN', 'mobilePhone': '+250788345678'});
      await open(t, const VendorMoreScreen(clock: clock));
      expect(find.text('Mobile Money (MTN MoMo)'), findsOneWidget);
      expect(find.text('Kigali Vendor Desk: +250 788 000 000'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('no payout method yet says so', (t) async {
      await open(t, const VendorMoreScreen(clock: clock));
      expect(find.text('Not set up yet'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('Log out asks first, and only a yes signs out', (t) async {
      final c = await open(t, const VendorMoreScreen(clock: clock));
      await tapIt(t, find.text('Log out'));
      expect(find.text('Log out?'), findsOneWidget);
      await tapIt(t, find.text('Stay signed in'));
      expect(c.read(authProvider), isA<AuthAuthenticated>());
      await tapIt(t, find.text('Log out'));
      await tapIt(t, find.text('Log out').last);
      expect(c.read(authProvider), isNot(isA<AuthAuthenticated>()));
      await closeOrderSocket(t);
    });

    testWidgets('a vendor who is also a customer can switch to the customer view', (t) async {
      final c = await open(t, const VendorMoreScreen(clock: clock));
      // The test user is a customer; give them the vendor role too, as a vendor sign-up does.
      expect((c.read(authProvider) as AuthAuthenticated).user.roles, contains('consumer'));
      await tapIt(t, find.text('Switch to customer view'));
      expect(_sent('POST', AppEndpoints.switchRole).single.data, {'role': 'consumer'});
      expect(_nav.last, '/home');
      await closeOrderSocket(t);
    });
  });
}
