import 'dart:async';

import 'package:chopnow/core/api/api_endpoints.dart';
import 'package:chopnow/core/models/user_model.dart';
import 'package:chopnow/core/providers/auth_provider.dart';
import 'package:chopnow/features/business/create/create_shop_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/discovery_kit.dart';
import '../helpers/fake_dio_adapter.dart';
import '../helpers/fake_secure_storage.dart';
import '../helpers/load_fonts.dart';
import '../helpers/orders_host.dart';
import '../helpers/screen_harness.dart';

FutureOr<FakeResponse?> Function(RequestOptions)? _override;
late List<RequestOptions> _calls;
late Nav _nav;

Future<void> open(WidgetTester t, {Size size = const Size(390, 3200), double scale = 1.0}) async {
  final c = await pumpOrderScreen(t, const CreateShopScreen(), _nav, size: size, scale: scale, extraMarks: const ['/business/verify', '/profile']);
  // The app's own start-up check finishes a moment after the test signs in and
  // would sign the test user out again, so sign in once more.
  await t.pump(const Duration(milliseconds: 50));
  // ignore: invalid_use_of_protected_member
  c.read(authProvider.notifier).state = const AuthAuthenticated(
    token: 't',
    user: AppUser(
      id: 'u1',
      firstName: 'Ama',
      lastName: 'K',
      email: 'a@b.rw',
      phone: '0788000000',
      roles: ['consumer', 'business_owner'],
      activeRole: 'business_owner',
      addresses: [],
    ),
  );
  await t.pump();
  await settle(t);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBrandFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    _override = null;
    _nav = Nav();
    _calls = installFakeApi(extra: (o) async {
      final custom = await _override?.call(o);
      if (custom != null) return custom;
      if (o.method == 'POST' && o.path == AppEndpoints.businesses) {
        return const FakeResponse(201, {'business': {'_id': 'b1', 'name': 'Brioche', 'status': 'inactive'}});
      }
      if (o.method == 'GET' && o.path == AppEndpoints.myBusinesses) return const FakeResponse(200, {'businesses': []});
      return null;
    });
  });
  tearDown(FakeSecureStorage.uninstall);

  testWidgets('an empty form names every missing piece and sends nothing', (t) async {
    await open(t);
    await tapIt(t, find.text('Continue to verification'));
    expect(find.text('Choose what kind of shop you run.'), findsOneWidget);
    expect(find.text('Enter your shop name.'), findsOneWidget);
    expect(find.text('Enter your shop phone number.'), findsOneWidget);
    expect(find.text('Enter your shop address.'), findsOneWidget);
    expect(_calls.where((c) => c.method == 'POST'), isEmpty);
    await closeOrderSocket(t);
  });

  testWidgets('a bad phone number is refused', (t) async {
    await open(t);
    await t.enterText(find.byType(TextField).at(1), '123');
    await settle(t);
    await tapIt(t, find.text('Continue to verification'));
    expect(find.text('Enter a Rwandan mobile number, like 788 123 456.'), findsOneWidget);
    await closeOrderSocket(t);
  });

  testWidgets('a complete form creates the shop (no invented map point) and goes to verification', (t) async {
    await open(t);
    await tapIt(t, find.text('Bakery'));
    final fields = find.byType(TextField);
    await t.enterText(fields.at(0), 'Brioche Artisan Bakery');
    await t.enterText(fields.at(1), '0788 345 678');
    await t.enterText(fields.at(2), 'KG 9 Ave, Nyarutarama');
    await settle(t);
    await tapIt(t, find.text('Continue to verification'));

    final body = _calls.singleWhere((c) => c.method == 'POST' && c.path == AppEndpoints.businesses).data as Map;
    expect(body['name'], 'Brioche Artisan Bakery');
    expect(body['type'], 'bakery');
    expect((body['contact'] as Map)['phone'], '+250788345678');
    expect((body['contact'] as Map)['email'], isNotEmpty);
    expect(body['address'], {'street': 'KG 9 Ave, Nyarutarama', 'city': 'Kigali'});
    expect((body['address'] as Map).containsKey('location'), isFalse, reason: 'a point is only saved when a real one is found');
    expect(_nav.last, '/business/verify');
    await closeOrderSocket(t);
  });

  testWidgets("the server's refusal is shown and nothing moves on", (t) async {
    _override = (o) async => o.method == 'POST' && o.path == AppEndpoints.businesses
        ? const FakeResponse(400, {'message': 'You already have a business'})
        : null;
    await open(t);
    await tapIt(t, find.text('Bakery'));
    final fields = find.byType(TextField);
    await t.enterText(fields.at(0), 'Brioche Artisan Bakery');
    await t.enterText(fields.at(1), '788 345 678');
    await t.enterText(fields.at(2), 'KG 9 Ave');
    await settle(t);
    await tapIt(t, find.text('Continue to verification'));
    expect(find.text('You already have a business'), findsOneWidget);
    expect(_nav.visited, isEmpty);
    await closeOrderSocket(t);
  });

  for (final size in phoneSizes.entries) {
    for (final scale in const [1.0, 1.3]) {
      testWidgets('layout @ ${size.key} text x$scale (with errors)', (t) async {
        await open(t, size: Size(size.value.width, 3200), scale: scale);
        await t.tap(find.text('Continue to verification'));
        await settle(t);
        final ex = t.takeException();
        if (ex != null) fail(ex is FlutterError ? ex.toStringDeep() : '$ex');
        // SNAP=true: one picture at 390 wide, for comparing with the designs.
        if (const bool.fromEnvironment('SNAP') && size.key == 'stitch_390x844' && scale == 1.0) {
          await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/snap/create_shop_with_errors.png'));
        }
        await closeOrderSocket(t);
      });
    }
  }
}
