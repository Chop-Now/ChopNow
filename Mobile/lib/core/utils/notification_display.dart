import '../models/notification_model.dart';

/// The tabs on the Notifications screen (Stitch flow 8A).
enum NotifFilter { all, unread, orders, payments }

/// Which tab a notification type belongs to. Types are the server's
/// (`Backend/models/Notification.js`).
enum NotifCategory { orders, payments, other }

NotifCategory categoryOf(String type) => switch (type) {
      'order_confirmed' ||
      'order_ready' ||
      'order_out_for_delivery' ||
      'order_completed' ||
      'order_cancelled' ||
      'delivery_assigned' ||
      'new_order' ||
      'order_status_changed' ||
      'order_reminder' ||
      'order_placed' ||
      'dispute_opened' ||
      'dispute_resolved' =>
        NotifCategory.orders,
      'payment_success' ||
      'refund_completed' ||
      'refund_failed' ||
      'payout_update' ||
      'payment' =>
        NotifCategory.payments,
      _ => NotifCategory.other,
    };

/// The notifications that belong under [filter], newest first as given.
List<AppNotification> filterNotifications(
  List<AppNotification> all,
  NotifFilter filter,
) =>
    switch (filter) {
      NotifFilter.all => all,
      NotifFilter.unread => all.where((n) => !n.isRead).toList(),
      NotifFilter.orders =>
        all.where((n) => categoryOf(n.type) == NotifCategory.orders).toList(),
      NotifFilter.payments =>
        all.where((n) => categoryOf(n.type) == NotifCategory.payments).toList(),
    };

int unreadIn(List<AppNotification> all) => all.where((n) => !n.isRead).length;

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec', //
];

String _clock(DateTime t) {
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final m = t.minute.toString().padLeft(2, '0');
  return '$h:$m ${t.hour >= 12 ? 'pm' : 'am'}';
}

/// "Just now", "10 mins ago", "3 hrs ago", "Yesterday, 6:40 pm", "12 Oct 2024".
String notificationTimeLabel(DateTime when, DateTime now) {
  final t = when.toLocal();
  final n = now.toLocal();
  final diff = n.difference(t);
  if (diff.isNegative || diff.inMinutes < 1) return 'Just now';
  if (diff.inMinutes < 60) {
    final m = diff.inMinutes;
    return '$m ${m == 1 ? 'min' : 'mins'} ago';
  }
  final sameDay = t.year == n.year && t.month == n.month && t.day == n.day;
  if (sameDay) {
    final h = diff.inHours;
    return '$h ${h == 1 ? 'hr' : 'hrs'} ago';
  }
  final yesterday = DateTime(n.year, n.month, n.day).subtract(
    const Duration(days: 1),
  );
  if (t.year == yesterday.year &&
      t.month == yesterday.month &&
      t.day == yesterday.day) {
    return 'Yesterday, ${_clock(t)}';
  }
  return '${t.day} ${_months[t.month - 1]} ${t.year}';
}

/// "Today at 5:35 pm", "Yesterday at 6:40 pm", "12 Oct 2024 at 5:35 pm".
String notificationDetailTime(DateTime when, DateTime now) {
  final t = when.toLocal();
  final n = now.toLocal();
  final today = DateTime(n.year, n.month, n.day);
  final day = DateTime(t.year, t.month, t.day);
  final days = today.difference(day).inDays;
  final clock = _clock(t);
  if (days == 0) return 'Today at $clock';
  if (days == 1) return 'Yesterday at $clock';
  return '${t.day} ${_months[t.month - 1]} ${t.year} at $clock';
}

/// What the small link at the bottom-right of a card says, if the
/// notification can open something. Null means the card is not actionable.
enum NotifAction {
  viewCode,
  viewOrder,
  receipt,
  review,
  viewDeal,
  viewImpact,

  /// A shop opens the complaint a customer filed (what, who, which order).
  viewReport,

  /// A shop opens its balance history (a refund taken, a payout update).
  viewPayouts,
}

NotifAction? actionFor(AppNotification n) {
  switch (n.type) {
    case 'order_ready':
      return n.orderId != null ? NotifAction.viewCode : null;
    case 'order_confirmed':
    case 'order_out_for_delivery':
    case 'delivery_assigned':
    case 'order_cancelled':
    case 'order_status_changed':
    case 'order_reminder':
    case 'new_order':
      return n.orderId != null ? NotifAction.viewOrder : null;
    case 'payment_success':
    case 'refund_completed':
    case 'refund_failed':
      return n.orderId != null ? NotifAction.receipt : null;
    case 'order_completed':
      return n.orderId != null ? NotifAction.review : null;
    case 'new_listing_nearby':
    case 'favorite_business_new_listing':
    case 'listing_back_in_stock':
      return n.listingId != null ? NotifAction.viewDeal : null;
    // Only ever sent to a shop owner, so these open the shop's own screens.
    case 'dispute_opened':
      return NotifAction.viewReport;
    case 'payout_update':
      return NotifAction.viewPayouts;
    default:
      return null;
  }
}

String actionLabel(NotifAction a) => switch (a) {
      NotifAction.viewCode => 'View code',
      NotifAction.viewOrder => 'View order',
      NotifAction.receipt => 'Receipt',
      NotifAction.review => 'Review',
      NotifAction.viewDeal => 'View deal',
      NotifAction.viewImpact => 'My impact',
      NotifAction.viewReport => 'View report',
      NotifAction.viewPayouts => 'View balance',
    };

/// The app route a notification opens. Null when it links to nothing.
String? routeFor(AppNotification n) {
  final a = actionFor(n);
  if (a == null) return null;
  return switch (a) {
    NotifAction.viewCode || NotifAction.viewOrder => '/orders/${n.orderId}',
    NotifAction.receipt => '/orders/${n.orderId}',
    NotifAction.review => '/orders/${n.orderId}/review',
    NotifAction.viewDeal => '/listings/${n.listingId}',
    NotifAction.viewImpact => '/impact',
    NotifAction.viewReport => '/business/reports',
    NotifAction.viewPayouts => '/business/payouts',
  };
}

/// The detail screen shows the pickup code only for these.
bool hasPickupCode(AppNotification n) =>
    n.type == 'order_ready' && n.orderId != null;

/// The small pill above a notification's title: "Order update • Ready for pickup".
String notificationBadge(String type) {
  final kind = switch (categoryOf(type)) {
    NotifCategory.orders => 'Order update',
    NotifCategory.payments => 'Payment',
    NotifCategory.other => switch (type) {
        'new_listing_nearby' ||
        'favorite_business_new_listing' ||
        'listing_back_in_stock' =>
          'Deal alert',
        'new_review' || 'review_response' => 'Review',
        _ => 'Update',
      },
  };
  final detail = switch (type) {
    'order_confirmed' => 'Confirmed',
    'order_ready' => 'Ready for pickup',
    'order_out_for_delivery' => 'Out for delivery',
    'order_completed' => 'Completed',
    'order_cancelled' => 'Cancelled',
    'delivery_assigned' => 'Courier booked',
    'payment_success' => 'Received',
    'refund_completed' => 'Refunded',
    'refund_failed' => 'Refund problem',
    'payout_update' => 'Payout',
    'listing_back_in_stock' => 'Back in stock',
    'new_listing_nearby' => 'Near you',
    _ => null,
  };
  return detail == null ? kind : '$kind • $detail';
}
