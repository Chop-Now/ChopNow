import 'dart:async';

import 'package:chopnow/core/api/api_endpoints.dart';
import 'package:chopnow/features/business/orders/pickup_confirmed_screen.dart';
import 'package:chopnow/features/business/orders/pickup_scanner.dart';
import 'package:chopnow/features/business/orders/vendor_order_detail_screen.dart';
import 'package:chopnow/features/business/orders/vendor_orders_screen.dart';
import 'package:chopnow/features/business/orders/verify_pickup_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/discovery_kit.dart';
import '../helpers/fake_dio_adapter.dart';
import '../helpers/fake_secure_storage.dart';
import '../helpers/load_fonts.dart';
import '../helpers/orders_host.dart';

late List<Map<String, dynamic>> _orders;
late Map<String, dynamic> _shop;
FutureOr<FakeResponse?> Function(RequestOptions)? _override;
late List<RequestOptions> _calls;
late Nav _nav;
late _FakeScanner _scanner;
String? _galleryPick;

class _FakeScanner implements PickupScanner {
  void Function(String)? onCode;
  String? imageText;
  int torches = 0;
  bool disposed = false;

  @override
  Widget view(void Function(String code) onCode) {
    this.onCode = onCode;
    return const ColoredBox(color: Colors.black, child: SizedBox.expand());
  }

  @override
  Future<void> toggleTorch() async => torches++;

  @override
  Future<String?> fromImage(String path) async => imageText;

  @override
  void dispose() => disposed = true;
}

Map<String, dynamic> vOrder({
  String id = 'o1',
  String number = 'CN-8501',
  String status = 'confirmed',
  String type = 'pickup',
  String method = 'mobile_money',
  String payment = 'completed',
  String? courierRef,
  String? note,
  double subtotal = 3600,
  double? vendorAmount = 3240,
  String customer = 'Eric',
  Object? address,
  DateTime? created,
  List<Map<String, dynamic>>? items,
}) =>
    {
      '_id': id,
      'orderNumber': number,
      'status': status,
      'fulfillmentType': type,
      'createdAt': (created ?? kNow.subtract(const Duration(minutes: 3)))
          .toUtc()
          .toIso8601String(),
      'customer': {
        'firstName': customer,
        'lastName': 'Niyonzima',
        'phone': '+250 788 456 789'
      },
      'items': items ??
          [
            {
              'quantity': 2,
              'unitPrice': 1800,
              'subtotal': 3600,
              'listing': {
                'title': 'Artisanal Sourdough (800g)',
                'category': 'baked-goods',
                'timeWindow': {
                  'availableFrom': kNow
                      .subtract(const Duration(hours: 1))
                      .toUtc()
                      .toIso8601String(),
                  'availableUntil': kNow
                      .add(const Duration(hours: 2, minutes: 15))
                      .toUtc()
                      .toIso8601String(),
                },
              },
            },
          ],
      'payment': {'paymentMethod': method, 'paymentStatus': payment},
      'pricing': {
        'subtotal': subtotal,
        'total': subtotal,
        if (vendorAmount != null) 'vendorAmount': vendorAmount
      },
      if (type == 'pickup') 'pickupDetails': {'pickupCode': 'A1B2C3'},
      if (type == 'delivery')
        'deliveryDetails': {
          'address':
              address ?? {'street': 'KG 11 Ave, Kacyiru', 'city': 'Kigali'},
          'recipientName': 'Amina Uwase',
          'recipientPhone': '+250788123456',
          if (note != null) 'instructions': note,
        },
      if (note != null && type == 'pickup') 'notes': {'customerNotes': note},
      if (courierRef != null)
        'courier': {'provider': 'moving_man', 'bookingReference': courierRef},
    };

Iterable<RequestOptions> _sent(String method, String path) =>
    _calls.where((c) => c.method == method && c.path == path);

const _marks = [
  '/business/orders',
  '/business/orders/:id',
  '/business/orders/:id/verify',
  '/business/orders/verify',
  '/business/orders/pickup-confirmed',
  '/business/dashboard',
  '/notifications',
  '/business/more',
];

DateTime clock() => kNow;

Future<ProviderContainer> open(WidgetTester t, Widget screen,
    {Size size = const Size(390, 3200)}) async {
  final c = await pumpOrderScreen(
    t,
    screen,
    _nav,
    size: size,
    extraMarks: _marks,
    overrides: [
      pickupScannerFactoryProvider.overrideWithValue(() => _scanner),
      galleryPickerProvider.overrideWithValue(() async => _galleryPick),
    ],
  );
  await settle(t);
  await t.pump(const Duration(milliseconds: 800));
  return c;
}

/// The detail screen lets a long order number wrap after a hyphen (it adds
/// zero-width spaces), so match its text without them.
Finder numberText(String s) => find.byWidgetPredicate(
    (w) => w is Text && w.data?.replaceAll('​', '') == s);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBrandFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({'vendor_approved_seen_b1': true});
    _orders = [];
    _shop = {
      '_id': 'b1',
      'name': 'Brioche Artisan Bakery',
      'type': 'bakery',
      'status': 'active',
      'address': {'street': 'KG 9 Ave, Nyarutarama'},
      'verification': {'status': 'approved'},
    };
    _override = null;
    _nav = Nav();
    _scanner = _FakeScanner();
    _galleryPick = null;
    _calls = installFakeApi(extra: (o) async {
      final custom = await _override?.call(o);
      if (custom != null) return custom;
      if (o.method == 'GET' && o.path == AppEndpoints.myBusinesses) {
        return FakeResponse(200, {
          'businesses': [_shop]
        });
      }
      if (o.method == 'GET' && o.path == AppEndpoints.orders) {
        return FakeResponse(200, {'orders': _orders});
      }
      if (o.method == 'GET' && o.path == '${AppEndpoints.settings}/public') {
        return const FakeResponse(
            200, {'courierHelpPhone': '+250 781 727 394'});
      }
      return null;
    });
  });
  tearDown(FakeSecureStorage.uninstall);

  // ───────────────────────── Orders list ─────────────────────────
  group('Orders list', () {
    setUp(() {
      _orders = [
        vOrder(id: 'p1', number: 'CN-8501', status: 'paid'),
        vOrder(
            id: 'p2',
            number: 'CN-8502',
            status: 'paid',
            type: 'delivery',
            customer: 'Keza',
            created: kNow.subtract(const Duration(minutes: 7))),
        vOrder(
            id: 'c1',
            number: 'CN-8499',
            status: 'preparing',
            customer: 'Diane'),
        vOrder(
            id: 'r1',
            number: 'CN-8495',
            status: 'ready_for_pickup',
            customer: 'Jean'),
        vOrder(id: 'h1', number: 'CN-8400', status: 'completed'),
        vOrder(id: 'u1', number: 'CN-9999', status: 'pending_payment'),
      ];
    });

    testWidgets('tabs carry counts, and an order awaiting payment is not shown',
        (t) async {
      await open(t, const VendorOrdersScreen(clock: clock));
      expect(find.text('Pending 2'), findsOneWidget);
      expect(find.text('Preparing 1'), findsOneWidget);
      expect(find.text('Ready 1'), findsOneWidget);
      expect(find.text('History 1'), findsOneWidget);
      expect(find.text('#CN-9999'), findsNothing);
      await closeOrderSocket(t);
    });

    testWidgets(
        "a new order's button reads View and accept and opens the details",
        (t) async {
      await open(t, const VendorOrdersScreen(clock: clock));
      expect(find.text('#CN-8501'), findsOneWidget);
      await tapIt(t, find.text('View and accept').first);
      expect(_nav.last, '/business/orders/p2');
      expect(_sent('PUT', AppEndpoints.orderStatus('p2')), isEmpty,
          reason: 'viewing is not accepting');
      await closeOrderSocket(t);
    });

    testWidgets('the card says who, when, how it is paid and what is in it',
        (t) async {
      await open(t, const VendorOrdersScreen(clock: clock));
      expect(find.textContaining('Eric N.'), findsWidgets);
      expect(find.textContaining('3 mins ago'), findsWidgets);
      expect(find.text('3,240 RWF'), findsWidgets);
      expect(find.text('MoMo Paid'), findsWidgets);
      expect(find.textContaining('2x Artisanal Sourdough'), findsWidgets);
      expect(
          find.textContaining('Deliver to KG 11 Ave, Kacyiru'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('Preparing tab: Mark Ready for Pickup sets the status',
        (t) async {
      await open(t, const VendorOrdersScreen(clock: clock));
      await tapIt(t, find.text('Preparing 1'));
      await tapIt(t, find.text('Mark Ready for Pickup'));
      expect(
          (_sent('PUT', AppEndpoints.orderStatus('c1')).single.data
              as Map)['status'],
          'ready_for_pickup');
      await closeOrderSocket(t);
    });

    testWidgets(
        'Ready tab shows the code, and Verify pickup opens the scanner for that order',
        (t) async {
      await open(t, const VendorOrdersScreen(clock: clock));
      await tapIt(t, find.text('Ready 1'));
      expect(find.text('CODE: A1B2C3'), findsOneWidget);
      await tapIt(t, find.text('Verify pickup'));
      expect(_nav.last, '/business/orders/r1/verify');
      await closeOrderSocket(t);
    });

    testWidgets(
        'search by number or customer; the filter keeps pickup or delivery',
        (t) async {
      await open(t, const VendorOrdersScreen(clock: clock));
      await t.enterText(find.byType(TextField), 'keza');
      await settle(t);
      expect(find.text('#CN-8502'), findsOneWidget);
      expect(find.text('#CN-8501'), findsNothing);
      await t.enterText(find.byType(TextField), '');
      await settle(t);
      await tapIt(t, find.bySemanticsLabel('Filter options'));
      await tapIt(t, find.text('Pickup only'));
      expect(find.text('#CN-8502'), findsNothing);
      expect(find.text('#CN-8501'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'zzz');
      await settle(t);
      expect(find.text('NO ORDERS MATCH'), findsOneWidget);
      await tapIt(t, find.text('Clear search and filter'));
      expect(find.text('#CN-8502'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('opens on the first tab that has orders', (t) async {
      _orders = [vOrder(id: 'c1', number: 'CN-8499', status: 'preparing')];
      await open(t, const VendorOrdersScreen(clock: clock));
      expect(find.text('#CN-8499'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('empty tabs say what will appear', (t) async {
      _orders = [];
      await open(t, const VendorOrdersScreen(clock: clock));
      expect(find.text('NO NEW ORDERS'), findsOneWidget);
      await tapIt(t, find.text('History 0'));
      expect(find.text('NO PAST ORDERS YET'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('a failed load offers Try again', (t) async {
      var fail = true;
      _override = (o) async => (fail && o.path == AppEndpoints.orders)
          ? const FakeResponse(500, {'message': 'down'})
          : null;
      await open(t, const VendorOrdersScreen(clock: clock));
      expect(find.text("We couldn't load your orders"), findsOneWidget);
      fail = false;
      await tapIt(t, find.text('Try again'));
      expect(find.text('#CN-8501'), findsOneWidget);
      await closeOrderSocket(t);
    });
  });

  // ───────────────────────── Order details ─────────────────────────
  group('Order details', () {
    testWidgets('a new order: items, note, totals, window, customer, payment',
        (t) async {
      _orders = [
        vOrder(id: 'p1', status: 'paid', note: 'Please pack in a paper bag')
      ];
      await open(t, const VendorOrderDetailScreen(orderId: 'p1', clock: clock));
      expect(find.text('NEW ORDER'), findsOneWidget);
      expect(numberText('#CN-8501'), findsOneWidget);
      expect(find.text('Artisanal Sourdough (800g)'), findsOneWidget);
      expect(find.text('Qty: 2 × 1,800 RWF'), findsOneWidget);
      expect(find.text('Please pack in a paper bag'), findsOneWidget);
      expect(find.textContaining('Subtotal (2 items)'), findsOneWidget);
      expect(find.text('YOU RECEIVE'), findsOneWidget);
      expect(find.text('3,240 RWF'), findsOneWidget);
      expect(find.text('Pickup closes in 2h 15m'), findsOneWidget);
      expect(find.text('Eric Niyonzima'), findsOneWidget);
      expect(find.text('Mobile Money'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('Accept order sets it to confirmed', (t) async {
      _orders = [vOrder(id: 'p1', status: 'paid')];
      await open(t, const VendorOrderDetailScreen(orderId: 'p1', clock: clock));
      await tapIt(t, find.text('Accept order'));
      expect(
          (_sent('PUT', AppEndpoints.orderStatus('p1')).single.data
              as Map)['status'],
          'confirmed');
      await closeOrderSocket(t);
    });

    testWidgets(
        'Decline asks for a reason and uses the cancel route, not the status route',
        (t) async {
      _orders = [vOrder(id: 'p1', status: 'paid')];
      _override = (o) async {
        if (o.method == 'PUT' && o.path == AppEndpoints.cancelOrder('p1')) {
          _orders = [vOrder(id: 'p1', status: 'cancelled')];
          return const FakeResponse(200, {'ok': true});
        }
        return null;
      };
      await open(t, const VendorOrderDetailScreen(orderId: 'p1', clock: clock));
      await tapIt(t, find.text('Decline Order'));
      expect(find.text('DECLINE THIS ORDER?'), findsOneWidget);
      await t.enterText(find.byType(TextField).last, 'Sold out of that item');
      await tapIt(t, find.text('Decline order'));
      final put = _sent('PUT', AppEndpoints.cancelOrder('p1')).single;
      expect((put.data as Map)['reason'], 'Sold out of that item');
      expect(_sent('PUT', AppEndpoints.orderStatus('p1')), isEmpty);
      expect(_nav.last, '/business/orders');
      await closeOrderSocket(t);
    });

    testWidgets('keeping the order sends nothing', (t) async {
      _orders = [vOrder(id: 'p1', status: 'paid')];
      await open(t, const VendorOrderDetailScreen(orderId: 'p1', clock: clock));
      await tapIt(t, find.text('Decline Order'));
      await tapIt(t, find.text('Keep order'));
      expect(_calls.where((c) => c.method == 'PUT'), isEmpty);
      await closeOrderSocket(t);
    });

    testWidgets("the server's refusal is shown in its own words", (t) async {
      _orders = [vOrder(id: 'p1', status: 'paid')];
      _override = (o) async =>
          o.method == 'PUT' && o.path == AppEndpoints.orderStatus('p1')
              ? const FakeResponse(
                  400, {'message': 'This order was already cancelled'})
              : null;
      await open(t, const VendorOrderDetailScreen(orderId: 'p1', clock: clock));
      await tapIt(t, find.text('Accept order'));
      expect(find.text('This order was already cancelled'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets(
        'an accepted order shows the packing checklist and can be started',
        (t) async {
      _orders = [
        vOrder(id: 'c1', status: 'confirmed', items: [
          {
            'quantity': 1,
            'unitPrice': 1800,
            'listing': {'title': 'Sourdough Loaf', 'category': 'baked-goods'}
          },
          {
            'quantity': 1,
            'unitPrice': 1500,
            'listing': {'title': 'Cinnamon Bun', 'category': 'baked-goods'}
          },
        ])
      ];
      await open(t, const VendorOrderDetailScreen(orderId: 'c1', clock: clock));
      expect(find.text('PREPARING ORDER'), findsOneWidget);
      expect(find.text('ITEMS TO PACK'), findsOneWidget);
      expect(find.text('0 of 2 Packed'), findsOneWidget);
      await tapIt(t, find.text('1x Sourdough Loaf'));
      expect(find.text('1 of 2 Packed'), findsOneWidget);
      await tapIt(t, find.text('Start preparing'));
      expect(
          (_sent('PUT', AppEndpoints.orderStatus('c1')).single.data
              as Map)['status'],
          'preparing');
      await closeOrderSocket(t);
    });

    testWidgets('Mark as ready checks the bag first, and only a yes sends it',
        (t) async {
      _orders = [vOrder(id: 'c1', status: 'preparing')];
      await open(t, const VendorOrderDetailScreen(orderId: 'c1', clock: clock));
      await tapIt(t, find.text('Mark as ready for pickup'));
      expect(find.text('EVERYTHING PACKED?'), findsOneWidget);
      await tapIt(t, find.text('Keep packing'));
      expect(_calls.where((c) => c.method == 'PUT'), isEmpty);
      await tapIt(t, find.text('2x Artisanal Sourdough (800g)'));
      await tapIt(t, find.text('Mark as ready for pickup'));
      expect(
          (_sent('PUT', AppEndpoints.orderStatus('c1')).single.data
              as Map)['status'],
          'ready_for_pickup');
      await closeOrderSocket(t);
    });

    testWidgets(
        'a ready pickup order shows its code and asks to verify, never to send out',
        (t) async {
      _orders = [vOrder(id: 'r1', status: 'ready_for_pickup')];
      await open(t, const VendorOrderDetailScreen(orderId: 'r1', clock: clock));
      expect(find.text('READY FOR PICKUP'), findsOneWidget);
      expect(find.text('A1B2C3'), findsOneWidget);
      // Regression: letter spacing was given in pixels-as-em (6 em), which
      // wrapped the code one character per line on a real phone.
      final codeBox = t.getSize(find.text('A1B2C3'));
      expect(codeBox.height, lessThan(80), reason: 'the code must be one line');
      expect(codeBox.width, greaterThan(codeBox.height));
      expect(find.text('Send out for delivery'), findsNothing);
      await tapIt(t, find.text('Verify pickup'));
      expect(_nav.last, '/business/orders/r1/verify');
      await closeOrderSocket(t);
    });

    testWidgets('a finished order has no buttons; a cancelled one says why',
        (t) async {
      _orders = [
        vOrder(id: 'd1', status: 'cancelled')
          ..['cancellation'] = {'by': 'vendor', 'reason': 'Out of stock'},
      ];
      await open(t, const VendorOrderDetailScreen(orderId: 'd1', clock: clock));
      expect(
          find.text('This order was cancelled: Out of stock'), findsOneWidget);
      expect(find.text('Accept order'), findsNothing);
      expect(find.text('Cancel order'), findsNothing);
      await closeOrderSocket(t);
    });

    testWidgets('an order not in the list is fetched', (t) async {
      _override = (o) async {
        if (o.method == 'GET' && o.path == AppEndpoints.orderById('far')) {
          return FakeResponse(200,
              {'order': vOrder(id: 'far', status: 'paid', number: 'CN-FAR')});
        }
        return null;
      };
      await open(
          t, const VendorOrderDetailScreen(orderId: 'far', clock: clock));
      expect(numberText('#CN-FAR'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('an order that cannot be found offers Try again', (t) async {
      _override = (o) async => o.path == AppEndpoints.orderById('nope')
          ? const FakeResponse(404, {'message': 'x'})
          : null;
      await open(
          t, const VendorOrderDetailScreen(orderId: 'nope', clock: clock));
      expect(find.text("We couldn't load this order"), findsOneWidget);
      await closeOrderSocket(t);
    });
  });

  // ─────────────────────── Courier deliveries ───────────────────────
  group('a courier delivery', () {
    testWidgets(
        'is sent out (not completed with a pickup code), after a warning that books a rider',
        (t) async {
      _orders = [vOrder(id: 'd1', status: 'confirmed', type: 'delivery')];
      await open(t, const VendorOrderDetailScreen(orderId: 'd1', clock: clock));
      expect(find.text('Verify pickup'), findsNothing);
      await tapIt(t, find.text('Send out for delivery'));
      expect(find.text('SEND THIS ORDER OUT?'), findsOneWidget);
      expect(find.textContaining('can no longer be cancelled'), findsOneWidget);
      expect(_calls.where((c) => c.method == 'PUT'), isEmpty);
      await tapIt(t, find.text('Book the rider'));
      expect(
          (_sent('PUT', AppEndpoints.orderStatus('d1')).single.data
              as Map)['status'],
          'out_for_delivery');
      expect(
          find.textContaining('courier rider has been booked'), findsWidgets);
      await closeOrderSocket(t);
    });

    testWidgets(
        "a courier that cannot take the order shows the server's reason",
        (t) async {
      _orders = [vOrder(id: 'd1', status: 'confirmed', type: 'delivery')];
      _override = (o) async => o.method == 'PUT'
          ? const FakeResponse(422, {
              'message':
                  'Our courier could not take this order right now. Please try again in a few minutes.',
              'code': 'COURIER_BOOKING_FAILED',
            })
          : null;
      await open(t, const VendorOrderDetailScreen(orderId: 'd1', clock: clock));
      await tapIt(t, find.text('Send out for delivery'));
      await tapIt(t, find.text('Book the rider'));
      expect(find.textContaining('courier could not take this order'),
          findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('waits as long as the courier may need, longer than other calls',
        (t) async {
      _orders = [vOrder(id: 'd1', status: 'confirmed', type: 'delivery')];
      await open(t, const VendorOrderDetailScreen(orderId: 'd1', clock: clock));
      await tapIt(t, find.text('Send out for delivery'));
      await tapIt(t, find.text('Book the rider'));
      expect(_sent('PUT', AppEndpoints.orderStatus('d1')).single.receiveTimeout,
          greaterThan(const Duration(seconds: 150)));
      await closeOrderSocket(t);
    });

    testWidgets('says it is booking, and cannot be tapped away or sent twice',
        (t) async {
      final answer = Completer<FakeResponse>();
      _orders = [vOrder(id: 'd1', status: 'confirmed', type: 'delivery')];
      _override = (o) => o.method == 'PUT' ? answer.future : null;
      await open(t, const VendorOrderDetailScreen(orderId: 'd1', clock: clock));
      await tapIt(t, find.text('Send out for delivery'));
      await t.tap(find.text('Book the rider'));
      await t.pump(const Duration(milliseconds: 600));
      expect(find.text('BOOKING A RIDER'), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.tapAt(const Offset(5, 5));
      await t.pump(const Duration(milliseconds: 600));
      expect(find.text('BOOKING A RIDER'), findsOneWidget);

      answer.complete(const FakeResponse(200, {}));
      await settle(t);
      await t.pump(const Duration(milliseconds: 600));
      expect(find.text('BOOKING A RIDER'), findsNothing);
      expect(
          find.textContaining('courier rider has been booked'), findsWidgets);
      expect(_sent('PUT', AppEndpoints.orderStatus('d1')).length, 1);
      await closeOrderSocket(t);
    });

    testWidgets(
        'no answer in time: says a rider may be coming, and reads the order again',
        (t) async {
      _orders = [vOrder(id: 'd1', status: 'confirmed', type: 'delivery')];
      _override = (o) async {
        if (o.method != 'PUT') return null;
        throw DioException(
            requestOptions: o, type: DioExceptionType.receiveTimeout);
      };
      await open(t, const VendorOrderDetailScreen(orderId: 'd1', clock: clock));
      final reads = _sent('GET', AppEndpoints.orders).length;
      await tapIt(t, find.text('Send out for delivery'));
      await tapIt(t, find.text('Book the rider'));
      expect(find.text('BOOKING A RIDER'), findsNothing);
      expect(find.textContaining('may still be on the way'), findsOneWidget);
      // It stays until read: the shop may have put the phone down meanwhile.
      await t.pump(const Duration(seconds: 30));
      expect(find.text('RIDER NOT CONFIRMED'), findsOneWidget);
      await tapIt(t, find.text('OK'));
      expect(find.text('RIDER NOT CONFIRMED'), findsNothing);
      expect(_sent('GET', AppEndpoints.orders).length, greaterThan(reads));
      await closeOrderSocket(t);
    });

    testWidgets('a screen that is gone when the answer comes causes no error',
        (t) async {
      final answer = Completer<FakeResponse>();
      _orders = [vOrder(id: 'd1', status: 'confirmed', type: 'delivery')];
      _override = (o) => o.method == 'PUT' ? answer.future : null;
      await open(t, const VendorOrderDetailScreen(orderId: 'd1', clock: clock));
      await tapIt(t, find.text('Send out for delivery'));
      await t.tap(find.text('Book the rider'));
      await t.pump(const Duration(milliseconds: 600));
      GoRouter.of(t.element(find.byType(VendorOrderDetailScreen)))
          .go('/business/more');
      await settle(t);
      answer.complete(const FakeResponse(200, {}));
      await settle(t);
      expect(t.takeException(), isNull);
      expect(find.textContaining("couldn't update the order"), findsNothing);
      expect(
          find.textContaining('courier rider has been booked'), findsWidgets);
      await closeOrderSocket(t);
    });

    testWidgets('a real order number is shown in full beside a long status',
        (t) async {
      _orders = [
        vOrder(
            id: 'd1',
            number: 'ORD-20261229-4938FC70',
            status: 'out_for_delivery',
            type: 'delivery',
            courierRef: 'MM-2026-0042')
      ];
      await open(t, const VendorOrderDetailScreen(orderId: 'd1', clock: clock),
          size: const Size(411, 3200));
      final text = t.renderObject<RenderParagraph>(find.descendant(
          of: numberText('#ORD-20261229-4938FC70'),
          matching: find.byType(RichText)));
      expect(text.didExceedMaxLines, isFalse);
      await closeOrderSocket(t);
    });

    testWidgets('shows the address and who receives it', (t) async {
      _orders = [vOrder(id: 'd1', status: 'confirmed', type: 'delivery')];
      await open(t, const VendorOrderDetailScreen(orderId: 'd1', clock: clock));
      expect(find.text('KG 11 Ave, Kacyiru, Kigali'), findsOneWidget);
      expect(find.text('Who receives it'), findsOneWidget);
      expect(find.text('Amina Uwase • +250788123456'), findsOneWidget);
      expect(find.byIcon(Symbols.call), findsWidgets);
      await closeOrderSocket(t);
    });

    testWidgets('an address stored as plain text still shows', (t) async {
      _orders = [
        vOrder(
            id: 'd1',
            status: 'confirmed',
            type: 'delivery',
            address: 'KG 11 Ave, Kigali')
      ];
      await open(t, const VendorOrderDetailScreen(orderId: 'd1', clock: clock));
      expect(find.text('KG 11 Ave, Kigali'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets(
        'on its way with a rider booked: shows the reference and help line, offers no buttons',
        (t) async {
      _orders = [
        vOrder(
            id: 'd1',
            status: 'out_for_delivery',
            type: 'delivery',
            courierRef: 'MM-2026-0042')
      ];
      await open(t, const VendorOrderDetailScreen(orderId: 'd1', clock: clock));
      expect(find.text('MM-2026-0042'), findsOneWidget);
      expect(find.textContaining('+250 781 727 394'), findsOneWidget);
      expect(find.textContaining('ChopNow marks this order delivered'),
          findsOneWidget);
      expect(find.text('Mark delivered'), findsNothing);
      expect(find.text('Cancel order'), findsNothing);
      await closeOrderSocket(t);
    });

    testWidgets(
        "on its way with NO courier (the shop's own rider): the shop can mark it delivered",
        (t) async {
      _orders = [
        vOrder(id: 'd1', status: 'out_for_delivery', type: 'delivery')
      ];
      await open(t, const VendorOrderDetailScreen(orderId: 'd1', clock: clock));
      await tapIt(t, find.text('Mark delivered'));
      expect(find.text('MARK AS DELIVERED?'), findsOneWidget);
      await tapIt(t, find.text('Delivered'));
      expect(
          (_sent('PUT', AppEndpoints.orderStatus('d1')).single.data
              as Map)['status'],
          'completed');
      await closeOrderSocket(t);
    });
  });

  // ───────────────────────── Verify pickup ─────────────────────────
  group('Verify pickup', () {
    Future<void> typeCode(WidgetTester t, String code) async {
      await t.enterText(find.byType(TextField).first, code);
      await settle(t);
    }

    setUp(() {
      _override = (o) async {
        if (o.method == 'POST' &&
            (o.path == AppEndpoints.verifyPickupDirect ||
                o.path == AppEndpoints.verifyPickup('r1'))) {
          final code = (o.data as Map)['code'];
          if (code == 'A1B2C3') {
            return const FakeResponse(200, {
              'message': 'Pickup verified successfully',
              'order': {'_id': 'r1', 'status': 'completed'}
            });
          }
          return const FakeResponse(400, {'message': 'Invalid pickup code'});
        }
        if (o.method == 'GET' && o.path == AppEndpoints.orderById('r1')) {
          return FakeResponse(200, {
            'order': vOrder(id: 'r1', status: 'completed', customer: 'Jean')
          });
        }
        return null;
      };
    });

    testWidgets('Confirm is off until all 6 characters are in', (t) async {
      await open(t, const VerifyPickupScreen());
      expect(find.text('OR ENTER CODE MANUALLY'), findsOneWidget);
      expect(find.text('SCAN THE CODE'), findsOneWidget);
      await typeCode(t, 'A1B2');
      await t.tap(find.text('Confirm pickup'));
      await settle(t);
      expect(_sent('POST', AppEndpoints.verifyPickupDirect), isEmpty);
      await closeOrderSocket(t);
    });

    testWidgets(
        'a typed code (any case) confirms, then goes to Pickup Confirmed with the customer',
        (t) async {
      await open(t, const VerifyPickupScreen());
      await typeCode(t, 'a1b2c3');
      await tapIt(t, find.text('Confirm pickup'));
      expect(
          (_sent('POST', AppEndpoints.verifyPickupDirect).single.data
              as Map)['code'],
          'A1B2C3');
      expect(_nav.last, '/business/orders/pickup-confirmed');
      expect(((_nav.extra as Map)['order'] as Map)['customer'], isA<Map>());
      await closeOrderSocket(t);
    });

    testWidgets("for one order the code goes to that order's route", (t) async {
      await open(t, const VerifyPickupScreen(orderId: 'r1'));
      await typeCode(t, 'A1B2C3');
      await tapIt(t, find.text('Confirm pickup'));
      expect(_sent('POST', AppEndpoints.verifyPickup('r1')), hasLength(1));
      expect(_sent('POST', AppEndpoints.verifyPickupDirect), isEmpty);
      await closeOrderSocket(t);
    });

    testWidgets("a wrong code says so in the server's words and stays",
        (t) async {
      await open(t, const VerifyPickupScreen());
      await typeCode(t, 'ZZZZZZ');
      await tapIt(t, find.text('Confirm pickup'));
      expect(find.text('Invalid pickup code'), findsOneWidget);
      expect(_nav.visited, isEmpty);
      await closeOrderSocket(t);
    });

    testWidgets('scanning a QR with a pickup code confirms it straight away',
        (t) async {
      await open(t, const VerifyPickupScreen());
      _scanner.onCode!('a1b2c3');
      await settle(t);
      expect(_sent('POST', AppEndpoints.verifyPickupDirect), hasLength(1));
      expect(_nav.last, '/business/orders/pickup-confirmed');
      await closeOrderSocket(t);
    });

    testWidgets(
        'a QR that is not a pickup code is explained and nothing is sent',
        (t) async {
      await open(t, const VerifyPickupScreen());
      _scanner.onCode!('https://example.com/menu');
      await settle(t);
      expect(find.text("That QR isn't a ChopNow pickup code."), findsOneWidget);
      expect(_sent('POST', AppEndpoints.verifyPickupDirect), isEmpty);
      await closeOrderSocket(t);
    });

    testWidgets('a picture with no QR is explained', (t) async {
      await open(t, const VerifyPickupScreen());
      _galleryPick = '/tmp/q.png';
      _scanner.imageText = null;
      await tapIt(t, find.bySemanticsLabel('Upload from gallery'));
      expect(find.text("We couldn't find a QR code in that picture."),
          findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('a QR picked from the gallery is read and confirmed',
        (t) async {
      await open(t, const VerifyPickupScreen());
      _galleryPick = '/tmp/q.png';
      _scanner.imageText = 'A1B2C3';
      await tapIt(t, find.bySemanticsLabel('Upload from gallery'));
      expect(_sent('POST', AppEndpoints.verifyPickupDirect), hasLength(1));
      await closeOrderSocket(t);
    });

    testWidgets('the flashlight button reaches the camera', (t) async {
      await open(t, const VerifyPickupScreen());
      await tapIt(t, find.bySemanticsLabel('Toggle flashlight'));
      expect(_scanner.torches, 1);
      await closeOrderSocket(t);
    });

    testWidgets('leaving the screen releases the camera', (t) async {
      await open(t, const VerifyPickupScreen());
      await t.pumpWidget(const SizedBox());
      expect(_scanner.disposed, isTrue);
      await closeOrderSocket(t);
    });
  });

  // ───────────────────────── Pickup confirmed ─────────────────────────
  group('Pickup confirmed', () {
    Map<String, dynamic> done() =>
        vOrder(id: 'r1', status: 'completed', customer: 'Jean')
          ..['pickupDetails'] = {
            'pickupCode': 'A1B2C3',
            'pickedUpAt': kNow.toUtc().toIso8601String()
          }
          ..['impact'] = {'kg': 1.5, 'co2e': 3.75, 'meals': 2};

    testWidgets('shows who, when, what, payment and the impact', (t) async {
      await open(t,
          PickupConfirmedScreen(order: done(), code: 'A1B2C3', clock: clock));
      expect(find.text('PICKUP\nCONFIRMED.'), findsOneWidget);
      expect(find.text('#CN-8501'), findsOneWidget);
      expect(find.text('Jean Niyonzima · Verified'), findsOneWidget);
      expect(find.textContaining('Today at'), findsOneWidget);
      expect(find.text('2x Artisanal Sourdough (800g)'), findsOneWidget);
      expect(find.text('Mobile Money'), findsOneWidget);
      expect(find.text('1.5 kg food and 3.75 kg CO2e saved'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('with only a bare reply it still reads well', (t) async {
      await open(t, const PickupConfirmedScreen(order: {}, code: 'A1B2C3'));
      expect(find.text('The order was handed over to the customer.'),
          findsOneWidget);
      expect(find.textContaining('IMPACT'), findsNothing);
      await closeOrderSocket(t);
    });

    testWidgets('Back to Orders goes to the order list', (t) async {
      await open(t, PickupConfirmedScreen(order: done(), clock: clock));
      await tapIt(t, find.text('Back to Orders'));
      expect(_nav.last, '/business/orders');
      await closeOrderSocket(t);
    });

    testWidgets('Scan Another Pickup opens the scanner', (t) async {
      await open(t, PickupConfirmedScreen(order: done(), clock: clock));
      await tapIt(t, find.text('Scan Another Pickup'));
      expect(_nav.last, '/business/orders/verify');
      await closeOrderSocket(t);
    });
  });
}
