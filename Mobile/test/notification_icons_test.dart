import 'package:chopnow/core/models/notification_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

AppNotification n(String type) => AppNotification.fromJson({'_id': 'n1', 'title': 't', 'message': 'm', 'type': type});

void main() {
  // Every type the server can send (Backend/models/Notification.js) should have
  // its own icon rather than the generic bell.
  const serverTypes = [
    'order_confirmed', 'order_ready', 'order_out_for_delivery', 'order_completed',
    'order_cancelled', 'new_listing_nearby', 'favorite_business_new_listing',
    'payment_success', 'delivery_assigned', 'dispute_resolved', 'refund_completed',
    'refund_failed', 'new_order', 'order_status_changed', 'order_reminder',
    'dispute_opened', 'payout_update', 'new_review', 'review_response', 'promotion',
  ];

  for (final type in serverTypes) {
    test('$type has its own icon, not the generic bell', () {
      expect(n(type).iconData, isNot(Icons.notifications_rounded));
    });
  }

  test('refunds look like money, and a failed refund looks like a problem', () {
    expect(n('refund_completed').iconData, Icons.payments_rounded);
    expect(n('refund_failed').iconData, Icons.error_outline_rounded);
  });

  test('an unknown type falls back to the bell instead of failing', () {
    expect(n('something_new').iconData, Icons.notifications_rounded);
    expect(n('system').iconData, Icons.notifications_rounded);
  });
}
