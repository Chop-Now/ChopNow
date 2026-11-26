import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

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
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          const AccountTopBar(title: 'Notification', fallback: '/notifications'),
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
    final action = actionFor(n);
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
          CnSpace.margin, CnSpace.md, CnSpace.margin, CnSpace.xl),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: CnColors.secondaryContainer,
              borderRadius: BorderRadius.circular(CnRadius.full),
              boxShadow: CnShadow.sm,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: CnColors.primary,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    notificationBadge(n.type).toUpperCase(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: CnText.labelSm
                        .copyWith(color: CnColors.onSecondaryContainer),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: CnSpace.md - 4),
        Text(n.title,
            style: CnText.headlineLg.copyWith(color: CnColors.primary)),
        if (subtitle.isNotEmpty) ...[
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 2),
                child: Icon(Symbols.schedule,
                    size: 16, color: CnColors.onSurfaceVariant),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(subtitle,
                    style: CnText.labelMd.copyWith(
                        color: CnColors.onSurfaceVariant,
                        fontWeight: FontWeight.w500)),
              ),
            ],
          ),
        ],
        if (n.body.isNotEmpty) ...[
          const SizedBox(height: CnSpace.md),
          AccountCard(
            color: CnColors.surfaceContainerLow,
            radius: CnRadius.base,
            child: Text(n.body,
                style: CnText.bodyMd.copyWith(color: CnColors.onSurface)),
          ),
        ],
        if (showPass) ...[
          const SizedBox(height: CnSpace.md),
          PickupPassCard(order: order, code: code),
          const SizedBox(height: CnSpace.md),
          OrderShopCard(
            order: order,
            windowText: _windowText(window, now),
            delivery: false,
          ),
        ],
        const SizedBox(height: CnSpace.lg),
        if (route != null && action != null)
          CnButton.filled(
            label: _primaryLabel(action),
            trailing: Symbols.arrow_forward,
            onPressed: () => context.push(route),
          ),
        const SizedBox(height: 8),
        Center(
          child: CnButton.text(
            label: 'Back to notifications',
            onPressed: () => context.canPop()
                ? context.pop()
                : context.go('/notifications'),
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
