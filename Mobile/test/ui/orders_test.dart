import 'dart:async';
import 'dart:convert';

import 'package:chopnow/core/api/api_endpoints.dart';
import 'package:chopnow/core/providers/cart_provider.dart';
import 'package:chopnow/features/orders/dispute_screen.dart';
import 'package:chopnow/features/orders/dispute_submitted_screen.dart';
import 'package:chopnow/features/orders/order_detail_screen.dart';
import 'package:chopnow/features/orders/order_history_screen.dart';
import 'package:chopnow/features/orders/order_tracking_screen.dart';
import 'package:chopnow/features/orders/review_screen.dart';
import 'package:dio/dio.dart';
import 'package:chopnow/features/orders/cancel_order_sheet.dart' show kCancelReasons;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/discovery_kit.dart';
import '../helpers/fake_dio_adapter.dart';
import '../helpers/fake_secure_storage.dart';
import '../helpers/load_fonts.dart';
import '../helpers/orders_host.dart';
import '../helpers/orders_kit.dart';

late List<RequestOptions> _calls;
late List<Map<String, dynamic>> _orders;
late Map<String, Map<String, dynamic>> _byId;
late List<Map<String, dynamic>> _myReviews;
late Map<String, Map<String, dynamic>> _listings;
FutureOr<FakeResponse?> Function(RequestOptions)? _override;
late Nav _nav;

// A 1x1 picture, so a chosen photo can really be drawn.
final _png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==');

const _settings = {
  'courierHelpPhone': '+250 781 727 394',
  'supportEmail': 'help@chopnow.app',
  'supportPhone': '+250 788 000 111',
};

Iterable<RequestOptions> _sent(String method, String path) =>
    _calls.where((c) => c.method == method && c.path == path);

void _serve(Map<String, dynamic> json) {
  _byId[json['_id'] as String] = json;
  _orders.add(json);
}

DateTime _at(int h, int m) => DateTime(2026, 11, 22, h, m);
String _iso(DateTime d) => d.toUtc().toIso8601String();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBrandFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    _orders = [];
    _byId = {};
    _myReviews = [];
    _override = null;
    _nav = Nav();
    _listings = {
      'l1': listingJson('l1', 'Artisanal Sourdough Loaf', endsIn: const Duration(hours: 1, minutes: 25)),
      'l2': listingJson('l2', 'Butter Croissants Box', endsIn: const Duration(hours: 1, minutes: 25)),
    };
    _calls = installFakeApi(extra: (o) async {
      final custom = await _override?.call(o);
      if (custom != null) return custom;
      if (o.method == 'GET' && o.path == AppEndpoints.orders) {
        return FakeResponse(200, {'orders': _orders});
      }
      if (o.method == 'GET' && o.path == AppEndpoints.myReviews) {
        return FakeResponse(200, _myReviews);
      }
      if (o.method == 'GET' && o.path == '${AppEndpoints.settings}/public') {
        return const FakeResponse(200, _settings);
      }
      if (o.method == 'GET' && o.path.startsWith('/orders/')) {
        final id = o.path.substring('/orders/'.length);
        final json = _byId[id];
        return json == null
            ? const FakeResponse(404, {'message': 'Order not found'})
            : FakeResponse(200, json);
      }
      if (o.method == 'GET' && o.path.startsWith('/listings/')) {
        final json = _listings[o.path.substring('/listings/'.length)];
        return json == null
            ? const FakeResponse(404, {'message': 'Listing not found'})
            : FakeResponse(200, json);
      }
      return null;
    });
  });
  tearDown(FakeSecureStorage.uninstall);

  // ───────────────────────── Order history ─────────────────────────
  Finder pastTab() => find.byWidgetPredicate((w) => w is Text && (w.data ?? '').startsWith('Past'));

  group('Order history - active', () {
    Future<void> openHistory(WidgetTester t) async {
      await pumpOrderScreen(t, OrderHistoryScreen(clock: () => kNow), _nav);
      await settle(t);
    }

    testWidgets('lists active orders with the right call to action', (t) async {
      _serve(orderJson());
      _serve(deliveryOrderJson(eta: kNow.add(const Duration(minutes: 15))));
      _serve(orderJson(id: 'o3', status: 'completed', shop: 'Inzora Rooftop Cafe'));
      await openHistory(t);

      expect(find.text('ORDERS'), findsOneWidget);
      expect(find.text('Active (2)'), findsOneWidget);
      expect(find.text('Past (1)'), findsOneWidget);
      expect(find.text('Ready for pickup'), findsOneWidget);
      expect(find.text('Pickup 1:00 pm – 3:25 pm'), findsOneWidget);
      expect(find.text('View pickup QR & details'), findsOneWidget);
      expect(find.text('On the way'), findsOneWidget);
      expect(find.text('Arrives about 2:15 pm'), findsOneWidget);
      expect(find.text('Track live courier'), findsOneWidget);
      // What the order is, and where it is from.
      expect(find.text('Artisanal Sourdough Loaf x1 +1 more'), findsWidgets);
      expect(find.textContaining('BAKERY'), findsWidgets);
      // A past order is not on this tab.
      expect(find.text('Completed'), findsNothing);
      await closeOrderSocket(t);
    });

    testWidgets('the buttons and the card open the right screen', (t) async {
      _serve(orderJson());
      _serve(deliveryOrderJson(eta: kNow.add(const Duration(minutes: 15))));
      await openHistory(t);

      await tapIt(t, find.text('Track live courier'));
      expect(_nav.last, '/orders/o2/tracking');
      await closeOrderSocket(t);
    });

    testWidgets('View pickup QR opens the order', (t) async {
      _serve(orderJson());
      await openHistory(t);
      await tapIt(t, find.text('View pickup QR & details'));
      expect(_nav.last, '/orders/o1');
      await closeOrderSocket(t);
    });

    testWidgets('a preparing order is on the Active tab and shows its pickup window', (t) async {
      _serve(orderJson(status: 'preparing', shop: 'Baso Pâtissier'));
      await openHistory(t);
      expect(find.text('Preparing'), findsOneWidget);
      expect(find.text('Pickup 1:00 pm – 3:25 pm'), findsOneWidget);
      expect(find.text('View pickup QR & details'), findsNothing);
      expect(find.text('View order details'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('an unpaid mobile-money order offers Complete payment', (t) async {
      _serve(orderJson(status: 'pending_payment', paymentStatus: 'pending'));
      await openHistory(t);
      expect(find.text('Awaiting payment'), findsNWidgets(1));
      expect(find.text('Mobile Money'), findsOneWidget);
      await tapIt(t, find.text('Complete payment'));
      expect(_nav.last, '/orders/o1');
      await closeOrderSocket(t);
    });

    testWidgets('search narrows by shop name and can be cleared', (t) async {
      _serve(orderJson());
      _serve(deliveryOrderJson());
      await openHistory(t);

      await t.enterText(find.byType(TextField), 'meze');
      await settle(t);
      expect(find.text('Track live courier'), findsOneWidget);
      expect(find.text('View pickup QR & details'), findsNothing);

      await t.enterText(find.byType(TextField), 'zzz');
      await settle(t);
      expect(find.text('No orders match'), findsOneWidget);
      await tapIt(t, find.text('Clear filters'));
      expect(find.text('View pickup QR & details'), findsOneWidget);
      expect(find.text('Track live courier'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('empty states', (t) async {
      await openHistory(t);
      expect(find.text('No active orders'), findsOneWidget);
      expect(find.text('Find a deal'), findsOneWidget);
      await tapIt(t, find.text('Find a deal'));
      expect(_nav.last, '/home');
      await closeOrderSocket(t);
    });

    testWidgets('only past orders: Active says nothing is on its way', (t) async {
      _serve(orderJson(status: 'completed'));
      await openHistory(t);
      expect(find.textContaining('Your earlier orders are under Past'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('a failed load can be retried', (t) async {
      var failing = true;
      _override = (o) {
        if (failing && o.path == AppEndpoints.orders) {
          return const FakeResponse(500, {'message': 'boom'});
        }
        return null;
      };
      await openHistory(t);
      expect(find.text('We could not load your orders'), findsOneWidget);
      failing = false;
      _serve(orderJson());
      await tapIt(t, find.text('Try again'));
      expect(find.text('View pickup QR & details'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('signed out: asks to log in and asks the server nothing', (t) async {
      await pumpOrderScreen(t, OrderHistoryScreen(clock: () => kNow), _nav, signedIn: false);
      await settle(t);
      expect(find.text('LOG IN TO SEE YOUR ORDERS'), findsOneWidget);
      expect(_sent('GET', AppEndpoints.orders), isEmpty);
      await tapIt(t, find.text('Log in'));
      expect(_nav.last, '/auth/login');
      await closeOrderSocket(t);
    });

    testWidgets('asks for the whole history, not the server default of 10', (t) async {
      _serve(orderJson());
      await openHistory(t);
      final call = _sent('GET', AppEndpoints.orders).first;
      expect(call.queryParameters['limit'], 100);
      expect(call.queryParameters['role'], 'consumer');
      await closeOrderSocket(t);
    });
  });

  group('Order history - past', () {
    Future<void> openPast(WidgetTester t) async {
      await pumpOrderScreen(t, OrderHistoryScreen(clock: () => kNow), _nav);
      await settle(t);
      await tapIt(t, pastTab());
    }

    void pastOrders() {
      _serve(orderJson(
          id: 'a', status: 'completed', shop: 'Inzora Rooftop Cafe', number: 'ORD-A',
          createdAt: kNow.subtract(const Duration(days: 1)),
          items: [orderItem('l1', 'Garlic Focaccia', 1500, 1), orderItem('l2', 'Cold Brew Coffee', 1300, 1)],
          subtotal: 2800));
      _serve(orderJson(
          id: 'b', status: 'completed', shop: 'Brioche Bakery Kigali', number: 'ORD-B',
          createdAt: DateTime(2026, 10, 12, 17, 15), method: 'cash', paymentStatus: 'completed',
          items: [orderItem('l1', 'Artisanal Sourdough Loaf', 1800, 2)], subtotal: 3600,
          impact: {'kg': 1.0, 'co2e': 1.2, 'meals': 4}));
      _serve(orderJson(
          id: 'c', status: 'cancelled', shop: 'Simba Supermarket', number: 'ORD-C',
          createdAt: DateTime(2026, 10, 8, 16, 20), paymentStatus: 'refunded',
          items: [orderItem('l1', 'Fresh Organic Apples Bag', 2400, 1)], subtotal: 2400));
      _myReviews = [
        {'rating': 5, 'order': {'_id': 'b', 'orderNumber': 'ORD-B'}},
      ];
    }

    testWidgets('lists finished orders with chips, ratings, refunds and impact', (t) async {
      pastOrders();
      await openPast(t);

      expect(find.text('Any time'), findsOneWidget);
      expect(find.text('All'), findsOneWidget);
      expect(find.text('Completed'), findsWidgets);
      expect(find.text('Cancelled'), findsWidgets);
      // The title, then the day and the amount (the first order was yesterday).
      expect(find.text('Garlic Focaccia x1 +1 more'), findsOneWidget);
      expect(find.text('Sat · 2,800 RWF'), findsOneWidget);
      expect(find.text('Artisanal Sourdough Loaf x2'), findsOneWidget);
      expect(find.text('12 Oct · 3,600 RWF'), findsOneWidget);
      // Cancelled: the refund is said instead of the amount.
      expect(find.text('8 Oct · Refunded 2,400 RWF to Mobile Money'), findsOneWidget);
      // Unreviewed -> Rate order; reviewed -> Reviewed; cancelled -> neither.
      expect(find.text('Rate order'), findsOneWidget);
      expect(find.text('Reviewed'), findsOneWidget);
      expect(find.text('Reorder'), findsNWidgets(3));
      expect(find.text('Receipt'), findsNWidgets(3));
      expect(find.text('4 MEALS'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('the Past tab shows its count', (t) async {
      pastOrders();
      await openPast(t);
      expect(find.text('Past (3)'), findsOneWidget);
      expect(find.text('Active'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('status chips filter', (t) async {
      pastOrders();
      await openPast(t);
      await tapIt(t, find.text('Cancelled').first);
      expect(find.text('Fresh Organic Apples Bag x1'), findsOneWidget);
      expect(find.text('Garlic Focaccia x1 +1 more'), findsNothing);
      await tapIt(t, find.text('All'));
      expect(find.text('Garlic Focaccia x1 +1 more'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('the date range sheet filters and the chip says what is chosen', (t) async {
      pastOrders();
      await openPast(t);
      await tapIt(t, find.text('Any time'));
      expect(find.text('Last 7 days'), findsOneWidget);
      await tapIt(t, find.text('Last 7 days'));
      expect(find.text('Garlic Focaccia x1 +1 more'), findsOneWidget);
      expect(find.text('Artisanal Sourdough Loaf x2'), findsNothing);
      expect(find.text('Last 7 days'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('"Rate order" opens the review with no rating yet', (t) async {
      pastOrders();
      await openPast(t);
      await tapIt(t, find.text('Rate order'));
      expect(_nav.last, '/orders/a/review');
      expect(_nav.extra, 0);
      await closeOrderSocket(t);
    });

    testWidgets('the Receipt button opens the order', (t) async {
      pastOrders();
      await openPast(t);
      await tapIt(t, find.text('Receipt').first);
      expect(_nav.last, '/orders/a');
      await closeOrderSocket(t);
    });

    testWidgets('View My Impact opens the impact screen', (t) async {
      pastOrders();
      await openPast(t);
      await tapIt(t, find.text('View My Impact'));
      expect(_nav.last, '/impact');
      await closeOrderSocket(t);
    });

    testWidgets('Reorder puts what is still on offer in the cart', (t) async {
      pastOrders();
      // l2 is gone.
      _listings.remove('l2');
      await pumpOrderScreen(t, OrderHistoryScreen(clock: () => kNow), _nav).then((c) async {
        await settle(t);
        await tapIt(t, pastTab());
        await tapIt(t, find.text('Reorder').first);
        await settle(t);
        // Order "a" has l1 and l2.
        expect(c.read(cartProvider).length, 1);
        expect(c.read(cartProvider).first.listing.id, 'l1');
      });
      expect(find.text('ROUTE:/cart'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('Reorder says so when nothing is on offer and opens the shop', (t) async {
      pastOrders();
      _listings.clear();
      await openPast(t);
      await tapIt(t, find.text('Reorder').first);
      await settle(t);
      expect(find.text('Those items are no longer on offer.'), findsOneWidget);
      expect(_nav.last, '/business/b1/profile');
      await closeOrderSocket(t);
    });

    testWidgets('Reorder tells what was left out', (t) async {
      pastOrders();
      _listings.remove('l2');
      await openPast(t);
      await tapIt(t, find.text('Reorder').first);
      await settle(t);
      expect(find.text('1 item is no longer on offer, so it was left out.'), findsOneWidget);
      await closeOrderSocket(t);
    });
  });

  // ───────────────────────── Order detail ─────────────────────────
  group('Order detail', () {
    Future<void> openDetail(WidgetTester t, {String id = 'o1', Size? size}) async {
      await pumpOrderScreen(t, OrderDetailScreen(orderId: id, clock: () => kNow), _nav,
          size: size ?? const Size(390, 2600));
      await settle(t);
    }

    testWidgets('ready for pickup: header, steps, pass, shop, items, receipt', (t) async {
      _serve(orderJson());
      await openDetail(t);

      expect(find.text('ORDER #ORD-20261122-AB12CD34'), findsOneWidget);
      for (final step in ['Paid', 'Confirmed', 'Prep', 'Ready', 'Picked up']) {
        expect(find.text(step), findsOneWidget, reason: step);
      }
      expect(find.text('Your order is bagged and waiting!'), findsOneWidget);

      expect(find.byType(QrImageView), findsOneWidget);
      expect(find.text('PICKUP CODE'), findsOneWidget);
      expect(find.text('KGL482'), findsOneWidget);
      expect(
        find.textContaining('Show this QR code or 6-character code at the Brioche Bakery Kigali counter'),
        findsOneWidget,
      );
      expect(find.text('Pickup window: 1:00 pm – 3:25 pm'), findsOneWidget);
      expect(find.text('Get directions'), findsOneWidget);

      await t.scrollUntilVisible(find.text('RECEIPT DETAILS'), 300,
          scrollable: find.byType(Scrollable).first);
      expect(find.text('ITEMS'), findsOneWidget);
      expect(find.text('Artisanal Sourdough Loaf'), findsOneWidget);
      expect(find.text('1,800 RWF'), findsOneWidget);
      expect(find.text('4,500 RWF'), findsOneWidget);
      expect(find.text('Subtotal'), findsOneWidget);
      expect(find.text('Total Paid'), findsOneWidget);
      expect(find.text('Mobile Money'), findsOneWidget);
      expect(find.text('PAID'), findsOneWidget);
      expect(find.text('Need help with this order?'), findsOneWidget);
      // A ready order cannot be cancelled any more.
      expect(find.text('Cancel order'), findsNothing);
      await closeOrderSocket(t);
    });

    testWidgets('tapping the code copies it', (t) async {
      _serve(orderJson());
      await openDetail(t);
      await tapIt(t, find.text('Copy code'));
      expect(_nav.copied, ['KGL482']);
      await closeOrderSocket(t);
    });

    testWidgets('directions use the shop address when there is no map point', (t) async {
      _serve(orderJson());
      await openDetail(t);
      await tapIt(t, find.text('Get directions'));
      // The phone's own maps app (a geo: link on Android), never a web page.
      expect(_nav.launched.single, startsWith('geo:0,0?q='));
      expect(_nav.launched.single, contains('Brioche'));
      await closeOrderSocket(t);
    });

    testWidgets('directions use the real map point when the server has one', (t) async {
      _serve(orderJson(shopPoint: [30.0619, -1.9441]));
      await openDetail(t);
      await tapIt(t, find.text('Get directions'));
      expect(_nav.launched.single, startsWith('geo:0,0?q=-1.9441,30.0619'));
      expect(_nav.launched.single, isNot(contains('http')));
      await closeOrderSocket(t);
    });

    testWidgets('the pass is not shown for an unpaid order', (t) async {
      _serve(orderJson(status: 'pending_payment', paymentStatus: 'pending'));
      await openDetail(t);
      expect(find.byType(QrImageView), findsNothing);
      expect(find.text('Waiting for your payment.'), findsOneWidget);
      expect(find.text('Complete payment'), findsOneWidget);
      expect(find.text('AWAITING PAYMENT'), findsOneWidget);
      // An unpaid order may be cancelled.
      expect(find.text('Cancel order'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('a cash order says where to pay and has no "Total Paid"', (t) async {
      _serve(orderJson(
          status: 'confirmed', method: 'cash', paymentStatus: 'pending', code: 'CASH12'));
      await openDetail(t);
      await t.scrollUntilVisible(find.text('RECEIPT DETAILS'), 300,
          scrollable: find.byType(Scrollable).first);
      expect(find.text('PAY AT PICKUP'), findsOneWidget);
      expect(find.text('Total Paid'), findsNothing);
      expect(find.text('Total'), findsOneWidget);
      expect(find.text('Cash on pickup'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('a cancelled cash order does not tell the person to pay at pickup',
        (t) async {
      _serve(orderJson(
          status: 'cancelled', method: 'cash', paymentStatus: 'pending', code: 'CASH12'));
      await openDetail(t);
      await t.scrollUntilVisible(find.text('RECEIPT DETAILS'), 300,
          scrollable: find.byType(Scrollable).first);
      expect(find.text('CANCELLED'), findsOneWidget);
      expect(find.text('PAY AT PICKUP'), findsNothing);
      expect(find.text('Get directions'), findsNothing);
      await closeOrderSocket(t);
    });

    testWidgets('a delivery shows address, note, courier reference and no pass', (t) async {
      _serve(deliveryOrderJson(courier: {'bookingReference': 'BK-778', 'estMinutes': 18}));
      await openDetail(t, id: 'o2');

      expect(find.byType(QrImageView), findsNothing);
      expect(find.text('DELIVERY ADDRESS'), findsOneWidget);
      expect(find.text('KG 11 Ave, House 24, Kimironko, Kigali'), findsOneWidget);
      expect(find.text('Note: Ring gate bell, 2nd compound on the left'), findsOneWidget);
      expect(find.text('A courier rider has been booked.'), findsOneWidget);
      expect(find.text('Delivery reference'), findsOneWidget);
      expect(find.text('BK-778'), findsOneWidget);
      expect(find.text('Call delivery help'), findsOneWidget);
      expect(find.text('On the way'), findsOneWidget);
      expect(find.text('Delivered'), findsOneWidget);
      // Cannot cancel once a rider is booked, and says why.
      expect(find.text('Cancel order'), findsNothing);
      await t.scrollUntilVisible(find.text('RECEIPT DETAILS'), 300,
          scrollable: find.byType(Scrollable).first);
      expect(find.textContaining('can no longer be cancelled'), findsOneWidget);
      expect(find.text('Delivery'), findsWidgets);
      expect(find.text('1,370 RWF'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('Call delivery help rings the help line from settings', (t) async {
      _serve(deliveryOrderJson(courier: {'bookingReference': 'BK-778'}));
      await openDetail(t, id: 'o2');
      await tapIt(t, find.text('Call delivery help'));
      expect(_nav.launched.single, 'tel:+250781727394');
      await closeOrderSocket(t);
    });

    testWidgets('a delivery on its way offers Track order', (t) async {
      _serve(deliveryOrderJson());
      await openDetail(t, id: 'o2');
      await tapIt(t, find.text('Track order'));
      expect(_nav.last, '/orders/o2/tracking');
      await closeOrderSocket(t);
    });

    testWidgets('completed: invites a rating, or shows the one given', (t) async {
      _serve(orderJson(status: 'completed', impact: {'kg': 1.8, 'co2e': 1.8, 'meals': 4}));
      await openDetail(t);
      await t.scrollUntilVisible(find.text('Rate this order'), 300,
          scrollable: find.byType(Scrollable).first);
      expect(find.text('1.8 kg CO2 Saved'), findsOneWidget);
      await tapIt(t, find.text('Rate this order'));
      expect(_nav.last, '/orders/o1/review');
      await closeOrderSocket(t);
    });

    testWidgets('completed and already reviewed', (t) async {
      _serve(orderJson(status: 'completed'));
      _myReviews = [
        {'rating': 5, 'order': 'o1'},
      ];
      await openDetail(t);
      await t.scrollUntilVisible(find.text('You rated this 5 out of 5'), 300,
          scrollable: find.byType(Scrollable).first);
      expect(find.text('Rate this order'), findsNothing);
      await closeOrderSocket(t);
    });

    testWidgets('completed, reviewed and the shop replied: the reply is shown', (t) async {
      _serve(orderJson(status: 'completed'));
      _myReviews = [
        {
          'rating': 4,
          'order': 'o1',
          'businessResponse': {'comment': 'Thanks, see you soon!'},
        },
      ];
      await openDetail(t);
      await t.scrollUntilVisible(find.text('You rated this 4 out of 5'), 300,
          scrollable: find.byType(Scrollable).first);
      await t.scrollUntilVisible(find.text('Thanks, see you soon!'), 100,
          scrollable: find.byType(Scrollable).first);
      expect(find.text('REPLY FROM THE SHOP'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('cancelled: says so and offers no actions but help', (t) async {
      _serve(orderJson(status: 'cancelled', paymentStatus: 'refunded'));
      await openDetail(t);
      expect(find.text('This order was cancelled.'), findsOneWidget);
      expect(find.text('Refunded 4,000 RWF to Mobile Money'), findsWidgets);
      expect(find.text('Prep'), findsNothing);
      expect(find.byType(QrImageView), findsNothing);
      expect(find.text('Cancel order'), findsNothing);
      await closeOrderSocket(t);
    });

    testWidgets('an order that cannot be loaded says why and can be retried', (t) async {
      await openDetail(t, id: 'missing');
      expect(find.text('We could not load this order'), findsOneWidget);
      expect(find.text('Order not found'), findsOneWidget);
      _serve(orderJson(id: 'missing'));
      await tapIt(t, find.text('Try again'));
      expect(find.text('ORDER #ORD-20261122-AB12CD34'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('Help offers Report a problem, support phone and email', (t) async {
      _serve(orderJson());
      await openDetail(t);
      await tapIt(t, find.byIcon(Symbols.help).first);
      expect(find.text('HOW CAN WE HELP?'), findsOneWidget);
      expect(find.text('Call support'), findsOneWidget);
      expect(find.text('+250 788 000 111'), findsOneWidget);
      expect(find.text('Email support'), findsOneWidget);
      expect(find.text('help@chopnow.app'), findsOneWidget);

      await tapIt(t, find.text('Call support'));
      expect(_nav.launched.single, 'tel:+250788000111');
      await tapIt(t, find.text('Email support'));
      expect(_nav.launched.last, 'mailto:help@chopnow.app');

      await tapIt(t, find.text('Report a problem with this order'));
      expect(_nav.last, '/orders/o1/dispute');
      await closeOrderSocket(t);
    });

    testWidgets('Help hides contact lines the server has not set', (t) async {
      _serve(orderJson());
      _override = (o) => o.path == '${AppEndpoints.settings}/public'
          ? const FakeResponse(200, {'courierHelpPhone': '+250 781 727 394'})
          : null;
      await openDetail(t);
      await tapIt(t, find.byIcon(Symbols.help).first);
      expect(find.text('Call support'), findsNothing);
      expect(find.text('Email support'), findsNothing);
      expect(find.text('Help centre'), findsOneWidget);
      await closeOrderSocket(t);
    });
  });

  // ───────────────────────── Cancel sheet ─────────────────────────
  group('Cancel order', () {
    Future<void> openCancel(WidgetTester t, {Map<String, dynamic>? json}) async {
      _serve(json ?? orderJson(status: 'confirmed'));
      await pumpOrderScreen(t, OrderDetailScreen(orderId: 'o1', clock: () => kNow), _nav);
      await settle(t);
      await tapIt(t, find.text('Cancel order').last);
    }

    testWidgets('shows what is being cancelled and the refund promise', (t) async {
      await openCancel(t);
      expect(find.text('ORDER ACTION'), findsOneWidget);
      expect(find.text('CANCEL THIS ORDER?'), findsOneWidget);
      expect(find.textContaining('Are you sure you want to cancel Order #ORD-20261122-AB12CD34 from Brioche Bakery Kigali?'),
          findsOneWidget);
      expect(find.textContaining('refunded to your original payment method (Mobile Money)'),
          findsOneWidget);
      expect(find.text('ITEMS TO RESTORE'), findsOneWidget);
      expect(find.text('2 Surplus Items'), findsOneWidget);
      expect(find.text('You paid:'), findsOneWidget);
      expect(find.text('Keep order'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('an unpaid order makes no refund promise', (t) async {
      await openCancel(t,
          json: orderJson(status: 'pending_payment', paymentStatus: 'pending'));
      expect(find.textContaining('refunded'), findsNothing);
      expect(find.text('Order total:'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('asks why, with no reason chosen for the person', (t) async {
      await openCancel(t);
      expect(find.text('REASON (OPTIONAL)'), findsOneWidget);
      for (final r in kCancelReasons) {
        expect(find.text(r), findsOneWidget, reason: r);
      }
      await tapIt(t, find.text('Cancel order').last);
      await settle(t);
      // Nothing picked -> no reason sent (it is optional).
      expect(_sent('PUT', AppEndpoints.cancelOrder('o1')).single.data, isEmpty);
      await closeOrderSocket(t);
    });

    testWidgets('sends the reason the person picked, and picking it again clears it', (t) async {
      await openCancel(t);
      await tapIt(t, find.text('Cannot make it to pickup window'));
      await tapIt(t, find.text('Cannot make it to pickup window')); // clears
      await tapIt(t, find.text('Ordered by mistake'));
      await tapIt(t, find.text('Cancel order').last);
      await settle(t);
      expect(_sent('PUT', AppEndpoints.cancelOrder('o1')).single.data, {'reason': 'Ordered by mistake'});
      await closeOrderSocket(t);
    });

    testWidgets('Keep order closes the sheet and sends nothing', (t) async {
      await openCancel(t);
      await tapIt(t, find.text('Keep order'));
      expect(find.text('CANCEL THIS ORDER?'), findsNothing);
      expect(_sent('PUT', AppEndpoints.cancelOrder('o1')), isEmpty);
      await closeOrderSocket(t);
    });

    testWidgets('Cancel order cancels, closes the sheet and reloads the order', (t) async {
      await openCancel(t);
      final before = _sent('GET', AppEndpoints.orderById('o1')).length;
      await tapIt(t, find.text('Cancel order').last);
      await settle(t);
      expect(_sent('PUT', AppEndpoints.cancelOrder('o1')), hasLength(1));
      expect(find.text('CANCEL THIS ORDER?'), findsNothing);
      expect(find.text('Order cancelled. Your payment will be refunded.'), findsOneWidget);
      expect(_sent('GET', AppEndpoints.orderById('o1')).length, greaterThan(before));
      await closeOrderSocket(t);
    });

    testWidgets("the server's refusal is shown and the sheet stays", (t) async {
      _override = (o) => o.method == 'PUT'
          ? const FakeResponse(409, {
              'message': 'A delivery rider has already been booked for this order, so it can no longer be cancelled.',
              'code': 'COURIER_BOOKED',
            })
          : null;
      await openCancel(t);
      await tapIt(t, find.text('Cancel order').last);
      expect(find.textContaining('rider has already been booked'), findsOneWidget);
      expect(find.text('CANCEL THIS ORDER?'), findsOneWidget);
      await closeOrderSocket(t);
    });
  });

  // ───────────────────────── Tracking ─────────────────────────
  group('Track order', () {
    Future<void> openTracking(WidgetTester t, {String id = 'o2'}) async {
      await pumpOrderScreen(
        t,
        OrderTrackingScreen(
          orderId: id,
          clock: () => kNow,
          pollEvery: null,
          showTiles: false,
          trackLive: false,
        ),
        _nav,
      );
      await settle(t);
    }

    testWidgets('a pickup order shows the order itself', (t) async {
      _serve(orderJson());
      await openTracking(t, id: 'o1');
      expect(find.text('RECEIPT DETAILS'), findsWidgets);
      expect(find.text('TRACK ORDER'), findsNothing);
      await closeOrderSocket(t);
    });

    testWidgets('on the way: arrival, steps, courier, address, order', (t) async {
      _serve(deliveryOrderJson(
        eta: kNow.add(const Duration(minutes: 15)),
        courier: {'bookingReference': 'BK-778', 'estMinutes': 18},
      ));
      await openTracking(t);

      expect(find.text('TRACK ORDER'), findsOneWidget);
      expect(find.text('#ORD-20261122-EF56AB78'), findsOneWidget);
      expect(find.text('ON THE WAY'), findsOneWidget);
      expect(find.text('Meze Fresh Kigali to KG 11 Ave, House 24, Kimironko, Kigali'), findsOneWidget);
      expect(find.text('ESTIMATED ARRIVAL'), findsOneWidget);
      expect(find.text('Arriving in about 15 mins'), findsOneWidget);
      expect(find.text('2:15 PM'), findsOneWidget);
      for (final step in ['Confirmed', 'Preparing', 'On The Way', 'Delivered']) {
        expect(find.text(step), findsOneWidget, reason: step);
      }
      expect(find.text('A courier rider is on the job'), findsOneWidget);
      expect(find.textContaining('Reference BK-778'), findsOneWidget);
      expect(find.text('DELIVERY ADDRESS'), findsOneWidget);
      expect(find.text('Note: Ring gate bell, 2nd compound on the left'), findsOneWidget);
      expect(find.text('2 items from Meze Fresh Kigali'), findsOneWidget);
      expect(find.text('5,400 RWF'), findsOneWidget);
      expect(find.text('Need help with this delivery?'), findsOneWidget);
      // No coordinates from the server -> no map is drawn.
      expect(find.byType(FlutterMap), findsNothing);
      await closeOrderSocket(t);
    });

    testWidgets('a rider with a name and number can be called', (t) async {
      _serve(deliveryOrderJson(
        delivery: {'riderName': 'Emmanuel Kayitare', 'riderPhone': '+250788111222'},
      ));
      await openTracking(t);
      expect(find.text('Emmanuel Kayitare'), findsOneWidget);
      expect(find.text('Rider'), findsOneWidget);
      expect(find.text('EK'), findsOneWidget);
      await tapIt(t, find.text('Call Emmanuel'));
      expect(_nav.launched.single, 'tel:+250788111222');
      await closeOrderSocket(t);
    });

    testWidgets('draws a map when the server has the shop and drop-off points', (t) async {
      final json = deliveryOrderJson(
        delivery: {
          'pickupLocation': {
            'location': {'type': 'Point', 'coordinates': [30.0900, -1.9500]},
          },
          'dropoffLocation': {
            'location': {'type': 'Point', 'coordinates': [30.1100, -1.9400]},
          },
        },
      );
      _serve(json);
      await openTracking(t);
      expect(find.byType(FlutterMap), findsOneWidget);
      expect(find.byIcon(Symbols.storefront), findsOneWidget);
      expect(find.byIcon(Symbols.home), findsOneWidget);
      expect(find.byIcon(Symbols.navigation), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('before the shop sends it out, says a rider is booked later', (t) async {
      _serve(deliveryOrderJson(status: 'preparing'));
      await openTracking(t);
      expect(find.text('Getting your order ready'), findsOneWidget);
      expect(find.text('A courier rider is booked when the shop sends your order out.'),
          findsOneWidget);
      expect(find.text('ON THE WAY'), findsNothing);
      expect(find.text('PREPARING'), findsNothing);
      await closeOrderSocket(t);
    });

    testWidgets('out for delivery with no clock time falls back to the quote', (t) async {
      _serve(deliveryOrderJson(courier: {'estMinutes': 18}));
      await openTracking(t);
      expect(find.text('About 18 min trip'), findsOneWidget);
      expect(find.textContaining('ETA'), findsNothing);
      await closeOrderSocket(t);
    });

    testWidgets('past the estimate says "any moment"', (t) async {
      _serve(deliveryOrderJson(eta: kNow.subtract(const Duration(minutes: 3))));
      await openTracking(t);
      expect(find.text('Arriving any moment'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('delivered: says when and offers a rating', (t) async {
      final json = deliveryOrderJson(status: 'completed');
      json['deliveryDetails'] = {
        ...(json['deliveryDetails'] as Map<String, dynamic>),
        'deliveredAt': _iso(_at(16, 38)),
      };
      _serve(json);
      await openTracking(t);
      expect(find.text('Delivered at 4:38 pm'), findsOneWidget);
      await tapIt(t, find.text('Rate this order'));
      expect(_nav.last, '/orders/o2/review');
      await closeOrderSocket(t);
    });

    testWidgets('cancelled: no steps', (t) async {
      _serve(deliveryOrderJson(status: 'cancelled'));
      await openTracking(t);
      expect(find.text('This order was cancelled'), findsOneWidget);
      expect(find.text('On The Way'), findsNothing);
      await closeOrderSocket(t);
    });

    testWidgets('the items strip opens the order', (t) async {
      _serve(deliveryOrderJson());
      await openTracking(t);
      await tapIt(t, find.text('2 items from Meze Fresh Kigali'));
      expect(_nav.last, '/orders/o2');
      await closeOrderSocket(t);
    });

    testWidgets('an order that cannot be loaded says why', (t) async {
      await openTracking(t, id: 'nope');
      expect(find.text('Order not found'), findsOneWidget);
      await closeOrderSocket(t);
    });
  });

  // ───────────────────────── Review ─────────────────────────
  group('Review', () {
    Future<void> openReview(WidgetTester t, {int initial = 0, String id = 'o1'}) async {
      await pumpOrderScreen(
        t,
        ReviewScreen(orderId: id, initialRating: initial, clock: () => kNow),
        _nav,
      );
      await settle(t);
    }

    Finder star(int n) => find.byIcon(Symbols.star).at(n - 1);

    testWidgets('pickup wording and the time it was collected', (t) async {
      _serve(orderJson(
          status: 'completed', pickedUp: {'pickedUpAt': _iso(_at(15, 41))}));
      await openReview(t);
      expect(find.text('ORDER PICKED UP SUCCESSFULLY'), findsOneWidget);
      expect(find.text('You collected your order from Brioche Bakery Kigali at 3:41 pm.'),
          findsOneWidget);
      expect(find.text('How was your order?'), findsOneWidget);
      expect(find.text('Rate your food quality and rescue experience.'), findsOneWidget);
      expect(find.text('Tap a star to rate'), findsOneWidget);
      expect(find.text('0/500'), findsOneWidget);
      expect(find.text('Skip for now'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('delivery wording', (t) async {
      final json = deliveryOrderJson(status: 'completed');
      json['deliveryDetails'] = {'deliveredAt': _iso(_at(16, 38))};
      _serve(json);
      await openReview(t, id: 'o2');
      expect(find.text('ORDER DELIVERED SUCCESSFULLY'), findsOneWidget);
      expect(find.text('Your order from Meze Fresh Kigali arrived at 4:38 pm.'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('the rescue banner shows only when the server counted it', (t) async {
      _serve(orderJson(status: 'completed', impact: {'kg': 1.84, 'co2e': 2.0, 'meals': 4}));
      await openReview(t);
      expect(find.text('RESCUE IMPACT'), findsOneWidget);
      expect(find.text('You rescued 1.8 kg of food from waste today!'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('no rescue banner without impact numbers', (t) async {
      _serve(orderJson(status: 'completed'));
      await openReview(t);
      expect(find.text('RESCUE IMPACT'), findsNothing);
      await closeOrderSocket(t);
    });

    testWidgets('submit is off until a star is chosen', (t) async {
      _serve(orderJson(status: 'completed'));
      await openReview(t);
      await tapIt(t, find.text('Submit review'));
      expect(_sent('POST', AppEndpoints.reviews), isEmpty);
      await closeOrderSocket(t);
    });

    testWidgets('a star names the rating, and the history rating is kept', (t) async {
      _serve(orderJson(status: 'completed'));
      await openReview(t, initial: 5);
      expect(find.text('Excellent (5 of 5 stars)'), findsOneWidget);
      await tapIt(t, star(4));
      expect(find.text('Great (4 of 5 stars)'), findsOneWidget);
      await tapIt(t, star(1));
      expect(find.text('Poor (1 of 5 stars)'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('sends the order, the rating and the comment, then goes to orders', (t) async {
      _serve(orderJson(status: 'completed'));
      await openReview(t);
      await tapIt(t, star(4));
      await t.enterText(find.byType(TextField), '  Lovely bread, still warm  ');
      await t.pump();
      expect(find.text('28/500'), findsOneWidget);
      await tapIt(t, find.text('Submit review'));

      final post = _sent('POST', AppEndpoints.reviews).single;
      expect(post.data, {'order': 'o1', 'rating': 4, 'comment': 'Lovely bread, still warm'});
      expect(find.text('ROUTE:/orders'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('offers the highlights, hides Fast Delivery for a pickup, and sends the chosen ones', (t) async {
      _serve(orderJson(status: 'completed'));
      await openReview(t);
      expect(find.text('HIGHLIGHT WHAT STOOD OUT'), findsOneWidget);
      expect(find.text('Fresh & Delicious'), findsOneWidget);
      expect(find.text('Great Packaging'), findsOneWidget);
      expect(find.text('Great Value'), findsOneWidget);
      expect(find.text('Fast Delivery'), findsNothing);
      await tapIt(t, star(4));
      await tapIt(t, find.text('Great Value'));
      await tapIt(t, find.text('Fresh & Delicious'));
      await tapIt(t, find.text('Great Packaging'));
      await tapIt(t, find.text('Great Packaging')); // changed their mind
      await tapIt(t, find.text('Submit review'));
      // In the order the app lists them, not the order tapped.
      expect(_sent('POST', AppEndpoints.reviews).single.data,
          {'order': 'o1', 'rating': 4, 'tags': ['fresh_delicious', 'great_value']});
      await closeOrderSocket(t);
    });

    testWidgets('a delivery order also offers Fast Delivery', (t) async {
      final json = deliveryOrderJson(status: 'completed');
      _serve(json);
      await openReview(t, id: 'o2');
      expect(find.text('Fast Delivery'), findsOneWidget);
      await tapIt(t, star(5));
      await tapIt(t, find.text('Fast Delivery'));
      await tapIt(t, find.text('Submit review'));
      expect(_sent('POST', AppEndpoints.reviews).single.data['tags'], ['fast_delivery']);
      await closeOrderSocket(t);
    });

    testWidgets('leaves the comment out when it is empty', (t) async {
      _serve(orderJson(status: 'completed'));
      await openReview(t);
      await tapIt(t, star(5));
      await tapIt(t, find.text('Submit review'));
      expect(_sent('POST', AppEndpoints.reviews).single.data, {'order': 'o1', 'rating': 5});
      await closeOrderSocket(t);
    });

    testWidgets("shows the server's words when it refuses, and lets them retry", (t) async {
      _serve(orderJson(status: 'completed'));
      _override = (o) => o.method == 'POST' && o.path == AppEndpoints.reviews
          ? const FakeResponse(400, {'message': 'Review already exists for this order'})
          : null;
      await openReview(t);
      await tapIt(t, star(3));
      await tapIt(t, find.text('Submit review'));
      expect(find.text('Review already exists for this order'), findsOneWidget);
      expect(find.text('ROUTE:/orders'), findsNothing);
      await tapIt(t, find.text('Submit review'));
      expect(_sent('POST', AppEndpoints.reviews), hasLength(2));
      await closeOrderSocket(t);
    });

    testWidgets('Skip for now leaves without sending', (t) async {
      _serve(orderJson(status: 'completed'));
      await openReview(t);
      await tapIt(t, find.text('Skip for now'));
      expect(find.text('ROUTE:/orders'), findsOneWidget);
      expect(_sent('POST', AppEndpoints.reviews), isEmpty);
      await closeOrderSocket(t);
    });
  });

  // ───────────────────────── Report a problem ─────────────────────────
  group('Report a problem', () {
    Future<void> openReport(WidgetTester t) async {
      _serve(orderJson(status: 'completed'));
      await pumpOrderScreen(
          t, DisputeScreen(orderId: 'o1', clock: () => kNow), _nav);
      await settle(t);
    }

    Future<void> describe(WidgetTester t, String text) async {
      await t.enterText(find.byType(TextField), text);
      await t.pump();
    }

    testWidgets('shows the order, the five reasons and the promise', (t) async {
      await openReport(t);
      expect(find.text('ORDER CONTEXT'), findsOneWidget);
      expect(find.text('Order #ORD-20261122-AB12CD34'), findsOneWidget);
      expect(find.text('Completed'), findsOneWidget);
      expect(find.text('REPORT A PROBLEM'), findsNWidgets(2)); // top bar caption + title
      for (final r in [
        'Food was not as described',
        'Order not received',
        'Wrong item',
        'Payment issue',
        'Other',
      ]) {
        await t.scrollUntilVisible(find.text(r), 200, scrollable: find.byType(Scrollable).first);
        expect(find.text(r), findsOneWidget, reason: r);
      }
      expect(find.text('0/500'), findsOneWidget);
      expect(find.textContaining('reply by email to your registered account'), findsOneWidget);
      expect(find.textContaining('+250 788 000 111 or help@chopnow.app'), findsOneWidget);
      expect(find.textContaining('Add photos'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('Submit stays off until a reason and enough words, and says why', (t) async {
      await openReport(t);
      await t.scrollUntilVisible(find.text('Submit report'), 300, scrollable: find.byType(Scrollable).first);
      expect(find.text('Choose what went wrong to continue.'), findsOneWidget);
      await tapIt(t, find.text('Submit report'));
      expect(_sent('POST', AppEndpoints.disputes), isEmpty);

      await tapIt(t, find.text('Wrong item'));
      expect(find.text('Add a few words (at least 10 characters) so we can help.'), findsOneWidget);
      await describe(t, 'too short');
      await tapIt(t, find.text('Submit report'));
      expect(_sent('POST', AppEndpoints.disputes), isEmpty);

      await describe(t, 'The bag had plain bread, not croissants');
      await t.scrollUntilVisible(find.text('Submit report'), 300, scrollable: find.byType(Scrollable).first);
      expect(find.textContaining('Choose what went wrong'), findsNothing);
      expect(find.textContaining('at least 10 characters'), findsNothing);
      await closeOrderSocket(t);
    });

    testWidgets('sends the reason, its server type and the description, then shows the receipt',
        (t) async {
      _override = (o) => o.method == 'POST' && o.path == AppEndpoints.disputes
          ? FakeResponse(201, {
              '_id': '65f0aa11bb22cc33dd44ee55',
              'createdAt': _iso(_at(13, 42)),
            })
          : null;
      await openReport(t);
      await tapIt(t, find.text('Food was not as described'));
      await describe(t, '  The croissants were stale and cold  ');
      await tapIt(t, find.text('Submit report'));

      final post = _sent('POST', AppEndpoints.disputes).single;
      expect(post.data, {
        'order': 'o1',
        'reason': 'Food was not as described',
        'type': 'poor_quality',
        'description': 'The croissants were stale and cold',
      });
      expect(_nav.last, '/orders/o1/dispute/submitted');
      final receipt = _nav.extra as DisputeReceipt;
      // No ticket number from the server: the last six characters of the case id.
      expect(receipt.reference, '#44EE55');
      expect(receipt.orderRef, '#ORD-20261122-AB12CD34');
      expect(receipt.shopName, 'Brioche Bakery Kigali');
      expect(receipt.issue, 'Food was not as described');
      expect(receipt.submittedAt.isAtSameMomentAs(_at(13, 42)), isTrue);
      await closeOrderSocket(t);
    });

    testWidgets('has an add-photos tile, and no upload happens without photos', (t) async {
      _override = (o) => o.method == 'POST' && o.path == AppEndpoints.disputes
          ? const FakeResponse(201, {'_id': 'abc', 'ticketNumber': 'TKT-1A2B3C4D'})
          : null;
      await openReport(t);
      expect(find.textContaining('Add photos'), findsOneWidget);
      expect(find.text('Clear photos help our Kigali team resolve issues much faster.'), findsOneWidget);
      expect(find.text('Gallery'), findsOneWidget);
      await tapIt(t, find.text('Other'));
      await describe(t, 'Something went wrong here');
      await tapIt(t, find.text('Submit report'));
      expect(_sent('POST', AppEndpoints.disputeEvidence), isEmpty);
      expect(_sent('POST', AppEndpoints.disputes).single.data.containsKey('evidence'), isFalse);
      await closeOrderSocket(t);
    });

    testWidgets('uploads the photos first, then sends their links with the report', (t) async {
      _override = (o) {
        if (o.method == 'POST' && o.path == AppEndpoints.disputeEvidence) {
          return const FakeResponse(200, {
            'urls': [
              'https://res.cloudinary.com/demo/image/upload/chopnow/disputes/a.jpg',
              'https://res.cloudinary.com/demo/image/upload/chopnow/disputes/b.jpg',
            ],
          });
        }
        if (o.method == 'POST' && o.path == AppEndpoints.disputes) {
          return const FakeResponse(201, {'_id': 'abc', 'ticketNumber': 'TKT-1A2B3C4D'});
        }
        return null;
      };
      _serve(orderJson(status: 'completed'));
      await pumpOrderScreen(
        t,
        DisputeScreen(
          orderId: 'o1',
          clock: () => kNow,
          pickPhotos: (max) async => [
            EvidencePhoto('a.png', _png),
            EvidencePhoto('b.png', _png),
          ],
        ),
        _nav,
      );
      await settle(t);
      await tapIt(t, find.text('Gallery'));
      expect(find.byType(Image), findsNWidgets(2));
      await tapIt(t, find.text('Food was not as described'));
      await describe(t, 'The croissants were stale and cold');
      await tapIt(t, find.text('Submit report'));

      final up = _sent('POST', AppEndpoints.disputeEvidence).single;
      expect(up.data, isA<FormData>());
      expect((up.data as FormData).files, hasLength(2));
      final report = _sent('POST', AppEndpoints.disputes).single.data as Map;
      expect(report['evidence'], [
        'https://res.cloudinary.com/demo/image/upload/chopnow/disputes/a.jpg',
        'https://res.cloudinary.com/demo/image/upload/chopnow/disputes/b.jpg',
      ]);
      expect((_nav.extra as DisputeReceipt).reference, '#TKT-1A2B3C4D');
      await closeOrderSocket(t);
    });

    testWidgets('at most three photos; a photo can be removed', (t) async {
      _serve(orderJson(status: 'completed'));
      await pumpOrderScreen(
        t,
        DisputeScreen(
          orderId: 'o1',
          clock: () => kNow,
          pickPhotos: (max) async => [for (var i = 0; i < max + 2; i++) EvidencePhoto('p$i.png', _png)],
        ),
        _nav,
      );
      await settle(t);
      await tapIt(t, find.text('Gallery'));
      expect(find.byType(Image), findsNWidgets(3));
      expect(find.text('Gallery'), findsNothing);
      await tapIt(t, find.byIcon(Symbols.close).at(1));
      expect(find.byType(Image), findsNWidgets(2));
      expect(find.text('Gallery'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets("a failed upload shows the server's words, sends no report, and keeps the photos", (t) async {
      _override = (o) => o.method == 'POST' && o.path == AppEndpoints.disputeEvidence
          ? const FakeResponse(400, {'message': 'Each photo must be under 5 MB'})
          : null;
      _serve(orderJson(status: 'completed'));
      await pumpOrderScreen(
        t,
        DisputeScreen(
          orderId: 'o1',
          clock: () => kNow,
          pickPhotos: (max) async => [EvidencePhoto('a.png', _png)],
        ),
        _nav,
      );
      await settle(t);
      await tapIt(t, find.text('Gallery'));
      await tapIt(t, find.text('Other'));
      await describe(t, 'Something went wrong here');
      await tapIt(t, find.text('Submit report'));
      expect(find.text('Each photo must be under 5 MB'), findsOneWidget);
      expect(_sent('POST', AppEndpoints.disputes), isEmpty);
      expect(find.byType(Image), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('a picker that fails says so instead of crashing', (t) async {
      _serve(orderJson(status: 'completed'));
      await pumpOrderScreen(
        t,
        DisputeScreen(
          orderId: 'o1',
          clock: () => kNow,
          pickPhotos: (max) async => throw Exception('no permission'),
        ),
        _nav,
      );
      await settle(t);
      await tapIt(t, find.text('Gallery'));
      expect(find.textContaining('could not open your photos'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('each reason files under the server type that fits', (t) async {
      const expected = {
        'Order not received': 'delivery_issue',
        'Wrong item': 'other',
        'Payment issue': 'refund',
        'Other': 'other',
      };
      for (final e in expected.entries) {
        _calls.clear();
        await openReport(t);
        await tapIt(t, find.text(e.key));
        await describe(t, 'Something went wrong here');
        await tapIt(t, find.text('Submit report'));
        expect(_sent('POST', AppEndpoints.disputes).single.data['type'], e.value, reason: e.key);
        expect(_sent('POST', AppEndpoints.disputes).single.data['reason'], e.key);
        _orders.clear();
        _byId.clear();
        _nav = Nav();
      }
      await closeOrderSocket(t);
    });

    testWidgets("shows the server's refusal and keeps what was typed", (t) async {
      _override = (o) => o.method == 'POST' && o.path == AppEndpoints.disputes
          ? const FakeResponse(409, {
              'message': 'You have already reported a problem with this order. Our team is looking into it.',
            })
          : null;
      await openReport(t);
      await tapIt(t, find.text('Other'));
      await describe(t, 'It was not what I ordered');
      await tapIt(t, find.text('Submit report'));
      expect(find.textContaining('already reported a problem'), findsOneWidget);
      expect(find.text('ROUTE:/orders/o1/dispute/submitted'), findsNothing);
      expect(find.text('It was not what I ordered'), findsOneWidget);
      await closeOrderSocket(t);
    });

    testWidgets('the description box stops at 500 characters', (t) async {
      await openReport(t);
      await describe(t, 'x' * 600);
      expect(find.text('500/500'), findsOneWidget);
      await closeOrderSocket(t);
    });
  });

  group('Report received', () {
    final receipt = DisputeReceipt(
      reference: '#EE55AA',
      orderRef: '#ORD-20261122-AB12CD34',
      shopName: 'Brioche Bakery Kigali',
      issue: 'Food was not as described',
      submittedAt: kNow,
    );

    testWidgets('shows the case, how we will answer, and the support contacts', (t) async {
      await pumpOrderScreen(
          t, DisputeSubmittedScreen(receipt: receipt, clock: () => kNow), _nav);
      await settle(t);
      expect(find.text('REPORT RECEIVED.'), findsOneWidget);
      expect(
        find.textContaining(
            'We have received your report regarding Order #ORD-20261122-AB12CD34. Our team is investigating'),
        findsOneWidget,
      );
      expect(find.text('Case Details'), findsOneWidget);
      expect(find.text('#EE55AA'), findsWidgets);
      expect(find.text('#ORD-20261122-AB12CD34 (Brioche Bakery Kigali)'), findsOneWidget);
      expect(find.text('Food was not as described'), findsOneWidget);
      expect(find.text('Today, 2:00 pm'), findsOneWidget);
      expect(find.text('We will reply by email'), findsOneWidget);
      expect(find.text('+250 788 000 111'), findsOneWidget);
      expect(find.text('help@chopnow.app'), findsOneWidget);

      await tapIt(t, find.text('+250 788 000 111'));
      expect(_nav.launched.single, 'tel:+250788000111');
      await closeOrderSocket(t);
    });

    testWidgets('Back to orders and Return to home', (t) async {
      await pumpOrderScreen(
          t, DisputeSubmittedScreen(receipt: receipt, clock: () => kNow), _nav);
      await settle(t);
      await tapIt(t, find.text('Back to orders'));
      expect(_nav.last, '/orders');
      await closeOrderSocket(t);
    });

    testWidgets('Return to home', (t) async {
      await pumpOrderScreen(
          t, DisputeSubmittedScreen(receipt: receipt, clock: () => kNow), _nav);
      await settle(t);
      await tapIt(t, find.text('Return to home'));
      expect(_nav.last, '/home');
      await closeOrderSocket(t);
    });

    testWidgets('opened without a case it still thanks them and shows no details', (t) async {
      await pumpOrderScreen(
          t, DisputeSubmittedScreen(receipt: null, clock: () => kNow), _nav);
      await settle(t);
      expect(find.text('REPORT RECEIVED.'), findsOneWidget);
      expect(find.text('Case Details'), findsNothing);
      expect(find.textContaining('We have received your report.'), findsOneWidget);
      await closeOrderSocket(t);
    });
  });
}
