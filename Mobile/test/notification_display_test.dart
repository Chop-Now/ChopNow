import 'package:chopnow/core/models/notification_model.dart';
import 'package:chopnow/core/utils/notification_display.dart';
import 'package:flutter_test/flutter_test.dart';

AppNotification n(
  String type, {
  bool read = false,
  String? order,
  String? listing,
}) =>
    AppNotification(
      id: 'id-$type',
      title: 't',
      body: 'b',
      type: type,
      isRead: read,
      orderId: order,
      listingId: listing,
    );

void main() {
  group('tabs', () {
    final all = [
      n('order_ready', order: 'o1'),
      n('payment_success', read: true, order: 'o1'),
      n('order_completed', read: true, order: 'o2'),
      n('new_listing_nearby', listing: 'l1'),
      n('system'),
    ];

    test('every server type lands in one tab', () {
      expect(categoryOf('order_ready'), NotifCategory.orders);
      expect(categoryOf('dispute_resolved'), NotifCategory.orders);
      expect(categoryOf('refund_failed'), NotifCategory.payments);
      expect(categoryOf('payout_update'), NotifCategory.payments);
      expect(categoryOf('new_listing_nearby'), NotifCategory.other);
      expect(categoryOf('something_new'), NotifCategory.other);
    });

    test('filters', () {
      expect(filterNotifications(all, NotifFilter.all), hasLength(5));
      expect(filterNotifications(all, NotifFilter.unread), hasLength(3));
      expect(filterNotifications(all, NotifFilter.orders), hasLength(2));
      expect(filterNotifications(all, NotifFilter.payments), hasLength(1));
      expect(unreadIn(all), 3);
    });
  });

  group('time', () {
    final now = DateTime(2026, 11, 26, 18, 0);

    test('recent', () {
      expect(notificationTimeLabel(now, now), 'Just now');
      expect(notificationTimeLabel(DateTime(2026, 11, 26, 17, 59), now),
          '1 min ago');
      expect(notificationTimeLabel(DateTime(2026, 11, 26, 17, 50), now),
          '10 mins ago');
      expect(notificationTimeLabel(DateTime(2026, 11, 26, 15, 0), now),
          '3 hrs ago');
      expect(notificationTimeLabel(DateTime(2026, 11, 26, 17, 0), now),
          '1 hr ago');
    });

    test('yesterday and older', () {
      expect(notificationTimeLabel(DateTime(2026, 11, 25, 18, 40), now),
          'Yesterday, 6:40 pm');
      expect(notificationTimeLabel(DateTime(2026, 11, 25, 0, 5), now),
          'Yesterday, 12:05 am');
      expect(notificationTimeLabel(DateTime(2026, 10, 12, 9, 0), now),
          '12 Oct 2026');
    });

    test('a clock set ahead of the phone does not say "-5 mins ago"', () {
      expect(notificationTimeLabel(DateTime(2026, 11, 26, 18, 5), now),
          'Just now');
    });

    test('detail wording', () {
      expect(notificationDetailTime(DateTime(2026, 11, 26, 17, 35), now),
          'Today at 5:35 pm');
      expect(notificationDetailTime(DateTime(2026, 11, 25, 18, 40), now),
          'Yesterday at 6:40 pm');
      expect(notificationDetailTime(DateTime(2026, 10, 12, 17, 35), now),
          '12 Oct 2026 at 5:35 pm');
    });
  });

  group('actions', () {
    test('only linked notifications can be opened', () {
      expect(actionFor(n('order_ready')), isNull); // no order attached
      expect(actionFor(n('order_ready', order: 'o1')), NotifAction.viewCode);
      expect(routeFor(n('order_ready', order: 'o1')), '/orders/o1');
      expect(actionFor(n('payment_success', order: 'o1')), NotifAction.receipt);
      expect(routeFor(n('order_completed', order: 'o1')), '/orders/o1/review');
      expect(routeFor(n('listing_back_in_stock', listing: 'l9')),
          '/listings/l9');
      expect(actionFor(n('system')), isNull);
      expect(routeFor(n('system')), isNull);
    });

    test('a shop can open the complaint and its balance from the notifications', () {
      expect(actionFor(n('dispute_opened')), NotifAction.viewReport);
      expect(routeFor(n('dispute_opened')), '/business/reports');
      expect(actionFor(n('payout_update')), NotifAction.viewPayouts);
      expect(routeFor(n('payout_update')), '/business/payouts');
      expect(actionLabel(NotifAction.viewReport), 'View report');
    });

    test('pickup code only for a ready order', () {
      expect(hasPickupCode(n('order_ready', order: 'o1')), isTrue);
      expect(hasPickupCode(n('order_ready')), isFalse);
      expect(hasPickupCode(n('order_completed', order: 'o1')), isFalse);
    });

    test('badge text', () {
      expect(notificationBadge('order_ready'), 'Order update • Ready for pickup');
      expect(notificationBadge('payment_success'), 'Payment • Received');
      expect(notificationBadge('system'), 'Update');
    });
  });

  group('parsing', () {
    test('reads a populated order, business and listing', () {
      final x = AppNotification.fromJson({
        '_id': 'n1',
        'title': 'Ready',
        'message': 'Collect it',
        'type': 'order_ready',
        'read': false,
        'createdAt': '2026-11-26T15:35:00.000Z',
        'relatedOrder': {'_id': 'o1', 'orderNumber': 'CN-8492'},
        'relatedBusiness': {'_id': 'b1', 'name': 'Brioche Bakery Kigali'},
        'relatedListing': 'l1',
      });
      expect(x.orderId, 'o1');
      expect(x.orderNumber, 'CN-8492');
      expect(x.businessName, 'Brioche Bakery Kigali');
      expect(x.businessId, 'b1');
      expect(x.listingId, 'l1');
      expect(x.body, 'Collect it');
      expect(x.isRead, isFalse);
    });

    test('a bare id and missing links are fine', () {
      final x = AppNotification.fromJson(
          {'_id': 'n2', 'type': 'system', 'relatedOrder': 'o7'});
      expect(x.orderId, 'o7');
      expect(x.orderNumber, isNull);
      expect(x.businessName, isNull);
      expect(x.copyWith(isRead: true).orderId, 'o7');
    });
  });
}
