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

class _Case {
  const _Case(this.name, this.run);

  final String name;
  final Future<void> Function(WidgetTester t, double scale, Size size) run;
}

late Map<String, dynamic> _quoteJson;
late Map<String, dynamic> _orderJson;
bool _quoteFails = false;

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

final _cases = <_Case>[
  _Case('payment pickup', (t, scale, size) => _pumpCheckout(t, scale, size)),
  _Case('payment pickup with long names two vendors tax', (t, scale, size) async {
    _quoteJson = _quote(two: true, tax: 1710);
    await _pumpCheckout(t, scale, size);
  }),
  _Case('payment delivery long address', (t, scale, size) async {
    _quoteJson = _quote(courier: true);
    await _pumpCheckout(t, scale, size, delivery: true);
  }),
  _Case('payment delivery no address', (t, scale, size) async {
    _quoteJson = _quote(courier: true);
    await _pumpCheckout(t, scale, size, delivery: true, addresses: const []);
  }),
  _Case('payment quote error', (t, scale, size) async {
    _quoteFails = true;
    await _pumpCheckout(t, scale, size);
  }),
  _Case('number sheet', (t, scale, size) => _pumpCheckout(t, scale, size, act: () async {
        await t.tap(find.textContaining('Pay RWF'));
      })),
  _Case('number sheet with error', (t, scale, size) => _pumpCheckout(t, scale, size, act: () async {
        await t.tap(find.textContaining('Pay RWF'));
        await _settle(t);
        await t.enterText(find.byType(TextField).last, '123');
        await t.tap(find.textContaining('Pay RWF').last);
      })),
  _Case('waiting', (t, scale, size) async {
    final s = await _startedSession(t);
    useSurface(t, size);
    await t.pumpWidget(hostScreen(
      initial: '/w',
      screens: {'/w': PaymentWaitingScreen(session: s)},
      textScale: scale,
    ));
    await _settle(t);
    await t.pump(const Duration(minutes: 3));
  }),
  _Case('failure cancelled', (t, scale, size) async {
    final s = await _startedSession(t);
    useSurface(t, size);
    await t.pumpWidget(hostScreen(
      initial: '/w',
      screens: {'/w': PaymentWaitingScreen(session: s)},
      textScale: scale,
    ));
    await _settle(t);
    s.cancel();
    await _settle(t);
  }),
  _Case('failure timed out', (t, scale, size) async {
    final s = await _startedSession(t);
    useSurface(t, size);
    await t.pumpWidget(hostScreen(
      initial: '/w',
      screens: {'/w': PaymentWaitingScreen(session: s)},
      textScale: scale,
    ));
    await _settle(t);
    await t.pump(const Duration(minutes: 2, seconds: 5));
    await _settle(t);
  }),
  for (final (name, method, fulfillment) in const [
    ('confirmation pickup paid', 'mobile_money', 'pickup'),
    ('confirmation delivery paid', 'mobile_money', 'delivery'),
    ('confirmation cash', 'cash', 'pickup'),
  ])
    _Case(name, (t, scale, size) async {
      _orderJson = _order(method, fulfillment);
      useSurface(t, size);
      await t.pumpWidget(hostScreen(
        initial: '/done',
        screens: {'/done': const OrderConfirmationScreen(orderId: 'o1')},
        textScale: scale,
      ));
      await _settle(t);
    }),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBrandFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    _quoteJson = _quote();
    _orderJson = _order('mobile_money', 'pickup');
    _quoteFails = false;
    installFakeApi(extra: (o) {
      if (o.path == AppEndpoints.ordersQuote) {
        return _quoteFails
            ? const FakeResponse(500, {'message': 'Pricing is unavailable right now. Please try again in a moment.'})
            : FakeResponse(200, _quoteJson);
      }
      if (o.path == AppEndpoints.paymentDeposit) {
        return const FakeResponse(200, {'success': true, 'orders': ['o1']});
      }
      if (o.path == AppEndpoints.paymentStatus('o1')) return const FakeResponse(200, {'status': 'pending'});
      if (o.path == AppEndpoints.orderById('o1')) return FakeResponse(200, {'order': _orderJson});
      return null;
    });
  });
  tearDown(FakeSecureStorage.uninstall);

  for (final c in _cases) {
    for (final size in phoneSizes.entries) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets('${c.name} @ ${size.key} text x$scale', (tester) async {
          await c.run(tester, scale, size.value);
          expect(tester.takeException(), isNull);
          // SNAP=true: one picture per screen at 390 wide, for comparing with the designs.
          if (const bool.fromEnvironment('SNAP') && size.key == 'stitch_390x844' && scale == 1.0) {
            await expectLater(find.byType(MaterialApp),
                matchesGoldenFile('goldens/snap/flow5_${c.name.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')}.png'));
          }
          SocketService().disconnect();
          // Let any countdown that is still running finish.
          await tester.pump(const Duration(minutes: 3));
          await tester.pump(const Duration(seconds: 5));
        });
      }
    }
  }
}
