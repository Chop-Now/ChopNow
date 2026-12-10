@Tags(['golden'])
library;

import 'package:chopnow/core/api/api_endpoints.dart';
import 'package:chopnow/core/models/listing_model.dart';
import 'package:chopnow/core/models/user_model.dart';
import 'package:chopnow/core/providers/auth_provider.dart';
import 'package:chopnow/core/providers/cart_provider.dart';
import 'package:chopnow/core/providers/fulfillment_provider.dart';
import 'package:chopnow/core/services/socket_service.dart';
import 'package:chopnow/features/cart/checkout_screen.dart';
import 'package:chopnow/features/orders/order_confirmation_screen.dart';
import 'package:chopnow/features/payment/mobile_money_screens.dart';
import 'package:chopnow/features/payment/payment_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/discovery_kit.dart';
import '../helpers/fake_dio_adapter.dart';
import '../helpers/fake_secure_storage.dart';
import '../helpers/load_fonts.dart';
import '../helpers/screen_harness.dart';

/// The payment flow at every supported phone size and at 130% text, in the
/// states most likely to overflow.
Future<void> _settle(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
  await t.pump(const Duration(milliseconds: 50));
}

const _longAddress = UserAddress(
  id: 'a1',
  label: 'Home',
  street: 'KG 674 Street, House Number 24, Kimironko Sector, Gasabo District',
  city: 'Kigali City, Rwanda',
  isDefault: true,
  coordinates: [30.126, -1.95],
);

Map<String, dynamic> _quote({bool two = false, bool courier = false, double tax = 0}) {
  final fee = courier ? 1370.0 : 0.0;
  Map<String, dynamic> vendor(String name, String item, double sub) => {
        'business': {'name': name},
        'pricing': {'deliveryFee': fee},
        if (courier) 'courier': {'distanceKm': 4.2, 'estMinutes': 18},
        'items': [
          {'title': item, 'quantity': 1, 'subtotal': sub},
        ],
      };
  final sub = two ? 9500.0 : 5000.0;
  return {
    'totals': {'subtotal': sub, 'deliveryFee': fee * (two ? 2 : 1), 'tax': tax, 'total': sub + fee * (two ? 2 : 1) + tax},
    'vendors': [
      vendor('The Very Long Named Brioche Bakery & Patisserie Cafe Kigali Heights', 'Artisanal Sourdough Loaf with a very long name', 5000),
      if (two) vendor('Kimironko Farmers Market', 'Hass Avocados', 4500),
    ],
    'options': {
      'cashPaymentsEnabled': true,
      'taxPercent': tax > 0 ? 18 : 0,
      'taxLabel': 'VAT',
      'courierDelivery': courier,
      'deliveryNeedsLocation': false,
    },
  };
}

Map<String, dynamic> _order(String method, String fulfillment) => {
      '_id': 'o1',
      'orderNumber': 'CN-8492',
      'status': 'paid',
      'fulfillmentType': fulfillment,
      'pricing': {'total': 4200},
      'payment': {'paymentMethod': method},
      'pickupDetails': {'pickupCode': 'KGL482'},
      'business': {
        'name': 'The Very Long Named Brioche Bakery & Patisserie Cafe Kigali Heights',
        'address': {'street': 'Nyarutarama Extension Sector, KG 9 Ave Plot 1234', 'city': 'Kigali'},
      },
      'items': [
        {
          'listing': {
            'timeWindow': {
              'availableFrom': DateTime(2026, 11, 22, 17).toUtc().toIso8601String(),
              'availableUntil': DateTime(2026, 11, 22, 19).toUtc().toIso8601String(),
            },
          },
        },
      ],
      'deliveryDetails': {
        'address': {'street': 'KG 674 Street, House Number 24, Kimironko Sector, Gasabo District', 'city': 'Kigali City, Rwanda'},
        'recipientPhone': '+250788450120',
        'estimatedDeliveryTime': DateTime(2026, 11, 22, 18, 30).toUtc().toIso8601String(),
      },
    };

late Map<String, dynamic> _quoteJson;
late Map<String, dynamic> _orderJson;

Future<void> _pumpCheckout(
  WidgetTester t,
  double scale,
  Size size, {
  bool delivery = false,
  List<UserAddress> addresses = const [_longAddress],
  Future<void> Function()? act,
}) async {
  useSurface(t, size);
  await t.pumpWidget(hostScreen(
    initial: '/checkout',
    screens: {'/checkout': const CheckoutScreen()},
    marks: const ['/orders', '/payment/waiting'],
    textScale: scale,
    overrides: [
      if (delivery) fulfillmentProvider.overrideWith((ref) => 'delivery'),
    ],
  ));
  await t.pump();
  final c = ProviderScope.containerOf(t.element(find.byType(CheckoutScreen)));
  // ignore: invalid_use_of_protected_member
  c.read(authProvider.notifier).state = AuthAuthenticated(
    token: 't',
    user: AppUser(
      id: 'u1',
      firstName: 'Ama',
      lastName: 'K',
      email: 'a@b.rw',
      phone: '0788000000',
      roles: const ['consumer'],
      activeRole: 'consumer',
      addresses: addresses,
    ),
  );
  c.read(cartProvider.notifier).addItem(Listing.fromJson(listingJson('a', 'Artisanal Sourdough', fulfillment: 'delivery')));
  await _settle(t);
  await act?.call();
  await _settle(t);
}

Future<PaymentSession> _startedSession(WidgetTester t, {String phone = '0788123456'}) async {
  final s = PaymentSession(total: 5200, provider: MomoProvider.mtn, checkoutId: 'c1', orderIds: const ['o1']);
  var done = false;
  s.start(phone: phone, provider: MomoProvider.mtn).then((_) => done = true);
  for (var i = 0; i < 40 && !done; i++) {
    await t.pump(const Duration(milliseconds: 50));
  }
  return s;
}

/// Snapshots of flow 5 at the Stitch width (390). Run with:
///   flutter test --run-skipped --tags golden --update-goldens test/ui/flow5_visual_test.dart
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBrandFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    _quoteJson = _quote();
    _orderJson = _order('mobile_money', 'pickup');
    installFakeApi(extra: (o) {
      if (o.path == AppEndpoints.ordersQuote) return FakeResponse(200, _quoteJson);
      if (o.path == AppEndpoints.paymentDeposit) {
        return const FakeResponse(200, {'success': true, 'orders': ['o1']});
      }
      if (o.path == AppEndpoints.paymentStatus('o1')) return const FakeResponse(200, {'status': 'pending'});
      if (o.path == AppEndpoints.orderById('o1')) return FakeResponse(200, {'order': _orderJson});
      return null;
    });
  });
  tearDown(FakeSecureStorage.uninstall);

  void snap(String name, Future<void> Function(WidgetTester t) run, {double height = 844}) {
    testWidgets(name, (tester) async {
      await run(tester);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/flow5_$name.png'));
      SocketService().disconnect();
      await tester.pump(const Duration(minutes: 3));
      await tester.pump(const Duration(seconds: 5));
    });
  }

  const size = Size(390, 1300);
  snap('01_payment_pickup', (t) => _pumpCheckout(t, 1, size, addresses: const []));
  snap('02_payment_delivery', (t) async {
    _quoteJson = _quote(courier: true);
    await _pumpCheckout(t, 1, const Size(390, 1500), delivery: true);
  });
  snap('03_number_sheet', (t) => _pumpCheckout(t, 1, const Size(390, 844), addresses: const [], act: () async {
        await t.tap(find.textContaining('Pay RWF'));
      }));
  snap('04_waiting', (t) async {
    final s = await _startedSession(t);
    useSurface(t, const Size(390, 844));
    await t.pumpWidget(hostScreen(initial: '/w', screens: {'/w': PaymentWaitingScreen(session: s)}));
    await _settle(t);
  });
  snap('05_failure', (t) async {
    final s = await _startedSession(t);
    useSurface(t, const Size(390, 844));
    await t.pumpWidget(hostScreen(initial: '/w', screens: {'/w': PaymentWaitingScreen(session: s)}));
    await _settle(t);
    s.cancel();
    await _settle(t);
  });
  for (final (n, method, f) in const [
    ('06_confirm_pickup', 'mobile_money', 'pickup'),
    ('07_confirm_delivery', 'mobile_money', 'delivery'),
    ('08_confirm_cash', 'cash', 'pickup'),
  ]) {
    snap(n, (t) async {
      _orderJson = _order(method, f);
      useSurface(t, const Size(390, 844));
      await t.pumpWidget(hostScreen(initial: '/d', screens: {'/d': const OrderConfirmationScreen(orderId: 'o1')}));
      await _settle(t);
    });
  }
}
