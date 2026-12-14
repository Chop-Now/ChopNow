import 'package:chopnow/core/models/notification_model.dart';
import 'package:chopnow/features/notifications/notifications_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _done = AppNotification(
  id: 'n1',
  title: 'Order Completed',
  body: 'Thank you! How was it?',
  type: 'order_completed',
  isRead: false,
  orderId: 'o1',
);

Widget _card({required bool reviewed}) => MaterialApp(
      home: Scaffold(
        body: NotificationCard(
          notification: _done,
          now: DateTime(2026, 12, 14),
          onTap: () {},
          onAction: () {},
          onDelete: () {},
          alreadyReviewed: reviewed,
        ),
      ),
    );

void main() {
  testWidgets('a completed order offers Review until it has been reviewed',
      (tester) async {
    await tester.pumpWidget(_card(reviewed: false));
    expect(find.text('Review'), findsOneWidget);

    await tester.pumpWidget(_card(reviewed: true));
    expect(find.text('Review'), findsNothing);
  });
}
