import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/notification_model.dart';
import '../../core/providers/notifications_provider.dart';
import '../../core/providers/orders_provider.dart';
import '../../core/utils/notification_display.dart';
import '../../core/utils/order_display.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_button.dart';
import '../orders/order_detail_screen.dart' show PickupPassCard, OrderShopCard;
import '../profile/account_kit.dart';

/// Stitch flow 8A: one notification in full. For "ready for pickup" it also
/// shows the pickup code, so the person can collect without leaving.
class NotificationDetailScreen extends ConsumerWidget {
  const NotificationDetailScreen({
    super.key,
    required this.notificationId,
    this.clock = DateTime.now,
  });

  final String notificationId;
  final DateTime Function() clock;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(notificationDetailProvider(notificationId));
    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          const AccountTopBar(
              title: 'Notification', fallback: '/notifications'),
          Expanded(
            child: async.when(
              loading: () => const Center(
                child:
                    CircularProgressIndicator(color: CnColors.primaryContainer),
              ),
              error: (_, __) => _Failed(
                onRetry: () =>
                    ref.invalidate(notificationDetailProvider(notificationId)),
              ),
              data: (n) => _Detail(notification: n, now: clock()),
            ),
          ),
        ],
      ),
    );
  }
}

class _Failed extends StatelessWidget {
  const _Failed({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(CnSpace.margin),
      children: [
        const SizedBox(height: 80),
        Text("We couldn't open this notification",
            textAlign: TextAlign.center,
            style: CnText.headlineMd.copyWith(color: CnColors.primary)),
        const SizedBox(height: 8),
        Text('It may have been removed, or your connection dropped.',
            textAlign: TextAlign.center,
            style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
        const SizedBox(height: 24),
        Center(
          child: CnButton.filled(
            label: 'Try again',
            expand: false,
            onPressed: onRetry,
          ),
        ),
        const SizedBox(height: 8),
        Center(
          child: CnButton.text(
            label: 'Back to notifications',
            onPressed: () => context.go('/notifications'),
          ),
        ),
      ],
    );
  }
}

class _Detail extends ConsumerWidget {
  const _Detail({required this.notification, required this.now});

  final AppNotification notification;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = notification;
    final when = n.createdAt;
    final route = routeFor(n);
    final rawAction = actionFor(n);
    final reviewed = n.orderId != null &&
        (ref.watch(myReviewsProvider).valueOrNull ?? const <String, int>{})
            .containsKey(n.orderId);
    final action =
        (reviewed && rawAction == NotifAction.review) ? null : rawAction;
    final subtitle = [
      if (when != null) notificationDetailTime(when, now),
      if (n.businessName != null) n.businessName!,
    ].join(' • ');

    // Only a ready order has a code worth showing here.
    final order = hasPickupCode(n)
        ? ref.watch(orderDetailProvider(n.orderId!)).valueOrNull
        : null;
    final code = order?.pickupCode;
    final showPass = order != null &&
        code != null &&
        !order.isCompleted &&
        !order.isCancelled &&
        !order.isDelivery &&
        !order.awaitingPayment;
    final window = (showPass && order.listingIdsKey.isNotEmpty)
        ? ref.watch(orderPickupWindowProvider(order.listingIdsKey)).valueOrNull
        : null;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
          CnSpace.margin - 4, 18, CnSpace.margin - 4, CnSpace.xl),
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: CnColors.secondaryContainer,
            borderRadius: BorderRadius.circular(CnRadius.full),
          ),
          child: Text(
            notificationBadge(n.type).replaceAll('\u2022', '\u00b7'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: CnText.titleSm.copyWith(color: CnColors.primaryContainer),
          ),
        ),
        const SizedBox(height: 18),
        Semantics(
          header: true,
          child: Text(n.title.toUpperCase(),
              style: CnText.antonCustom(
                  size: 50, line: 50, color: CnColors.primaryContainer)),
        ),
        if (n.body.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(n.body,
              style: CnText.bodyLg.copyWith(color: CnColors.onSurfaceVariant)),
        ],
        if (subtitle.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(subtitle.toUpperCase(),
              style: CnText.monoCustom(
                  size: 11,
                  line: 16,
                  tracking: 0.2,
                  color: CnColors.onSurfaceVariant)),
        ],
        if (showPass) ...[
          const SizedBox(height: 18),
          PickupPassCard(order: order, code: code),
          const SizedBox(height: 14),
          OrderShopCard(
            order: order,
            windowText: _windowText(window, now),
            delivery: false,
          ),
        ],
        const SizedBox(height: CnSpace.lg),
        if (route != null && action != null)
          CnButton.dark(
            label: _primaryLabel(action),
            onPressed: () => context.push(route),
          ),
        const SizedBox(height: 10),
        Center(
          child: CnInlineLink(
            label: 'Back to notifications',
            style: CnText.bodySemibold.copyWith(
              color: CnColors.primaryContainer,
              decoration: TextDecoration.underline,
            ),
            onTap: () =>
                context.canPop() ? context.pop() : context.go('/notifications'),
          ),
        ),
      ],
    );
  }

  static String _primaryLabel(NotifAction a) => switch (a) {
        NotifAction.viewCode => 'View order',
        NotifAction.receipt => 'View order',
        _ => actionLabel(a),
      };

  static String? _windowText(PickupWindow? w, DateTime now) {
    final label = windowLabel(w);
    if (label == null) return null;
    final closes = closesInLabel(w, now);
    return closes == null ? label : '$label • $closes';
  }
}
