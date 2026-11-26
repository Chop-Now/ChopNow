import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/models/notification_model.dart';
import '../../core/providers/notifications_provider.dart';
import '../../core/utils/notification_display.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_button.dart';
import '../profile/account_kit.dart';

/// Stitch flow 8A: Notifications (list, filters, empty state).
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  NotifFilter _filter = NotifFilter.all;
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  /// [refresh] asks the server again (a FutureProvider keeps its last error
  /// otherwise); [spinner] shows the loading state (not for pull-to-refresh).
  Future<void> _load({bool refresh = false, bool spinner = true}) async {
    if (spinner && mounted) setState(() => _loading = true);
    try {
      final data = refresh
          ? await ref.refresh(notificationsProvider.future)
          : await ref.read(notificationsProvider.future);
      ref.read(notificationsNotifierProvider.notifier).loadNotifications(data);
      if (mounted) setState(() => _failed = false);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(notificationsNotifierProvider);
    final notifier = ref.read(notificationsNotifierProvider.notifier);
    final unread = unreadIn(all);
    final shown = filterNotifications(all, _filter);

    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          AccountTopBar(
            title: 'Notifications',
            fallback: '/home',
            trailing: TopBarTextAction(
              label: 'Mark all read',
              onTap: unread == 0
                  ? null
                  : () {
                      HapticFeedback.selectionClick();
                      notifier.markAllRead();
                    },
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              color: CnColors.primaryContainer,
              onRefresh: () => _load(refresh: true, spinner: false),
              child: _body(all, shown, unread, notifier),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(List<AppNotification> all, List<AppNotification> shown,
      int unread, NotificationsNotifier notifier) {
    if (_loading && all.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [
          SizedBox(height: 160),
          Center(
            child: CircularProgressIndicator(color: CnColors.primaryContainer),
          ),
        ],
      );
    }
    if (_failed && all.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(CnSpace.margin),
        children: [
          const SizedBox(height: 80),
          Text("We couldn't load your notifications",
              textAlign: TextAlign.center,
              style: CnText.headlineMd.copyWith(color: CnColors.primary)),
          const SizedBox(height: 8),
          Text('Check your connection and try again.',
              textAlign: TextAlign.center,
              style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
          const SizedBox(height: 24),
          Center(
            child: CnButton.filled(
              label: 'Try again',
              expand: false,
              onPressed: () => _load(refresh: true),
            ),
          ),
        ],
      );
    }
    if (all.isEmpty) return const _EmptyNotifications();

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: CnSpace.xl),
      children: [
        _FilterBar(
          selected: _filter,
          unread: unread,
          onSelect: (f) => setState(() => _filter = f),
        ),
        if (shown.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(
                CnSpace.margin, CnSpace.xl, CnSpace.margin, 0),
            child: Text(
              switch (_filter) {
                NotifFilter.unread => "You're all caught up. Nothing unread.",
                NotifFilter.orders => 'No order updates yet.',
                NotifFilter.payments => 'No payment updates yet.',
                NotifFilter.all => 'Nothing here yet.',
              },
              textAlign: TextAlign.center,
              style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
            ),
          )
        else
          for (final n in shown)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  CnSpace.margin, 0, CnSpace.margin, CnSpace.sm),
              child: NotificationCard(
                notification: n,
                now: DateTime.now(),
                onTap: () {
                  HapticFeedback.selectionClick();
                  notifier.markRead(n.id);
                  context.push('/notifications/${n.id}');
                },
                onAction: () {
                  notifier.markRead(n.id);
                  final route = routeFor(n);
                  if (route != null) context.push(route);
                },
                onDelete: () {
                  HapticFeedback.lightImpact();
                  notifier.delete(n.id);
                },
              ),
            ),
      ],
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.selected,
    required this.unread,
    required this.onSelect,
  });

  final NotifFilter selected;
  final int unread;
  final ValueChanged<NotifFilter> onSelect;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(CnSpace.margin, 16, CnSpace.margin, 16),
      child: Row(
        children: [
          for (final f in NotifFilter.values) ...[
            _Chip(
              label: switch (f) {
                NotifFilter.all => 'All',
                NotifFilter.unread => 'Unread',
                NotifFilter.orders => 'Orders',
                NotifFilter.payments => 'Payments',
              },
              count: f == NotifFilter.unread && unread > 0 ? unread : null,
              selected: f == selected,
              onTap: () => onSelect(f),
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.count,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int? count;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: count == null ? label : '$label, $count',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: selected ? CnColors.forest : CnColors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(CnRadius.full),
            border: selected
                ? null
                : Border.all(color: const Color(0xFFDFD9CE)),
            boxShadow: selected ? CnShadow.sm : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: CnText.labelMd.copyWith(
                  color: selected ? CnColors.onPrimary : CnColors.primary,
                ),
              ),
              if (count != null) ...[
                const SizedBox(width: 8),
                Container(
                  constraints:
                      const BoxConstraints(minWidth: 20, minHeight: 20),
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: CnColors.sunnyYellow,
                    shape: BoxShape.rectangle,
                    borderRadius:
                        BorderRadius.all(Radius.circular(CnRadius.full)),
                  ),
                  child: Text(
                    count! > 99 ? '99+' : '$count',
                    style: CnText.labelSm.copyWith(color: CnColors.ink),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The Symbols icon and tint for each kind of notification.
({IconData icon, Color bg, Color fg}) notificationStyle(AppNotification n) {
  final icon = switch (n.type) {
    'order_confirmed' => Symbols.verified,
    'order_ready' => Symbols.shopping_bag,
    'order_out_for_delivery' || 'delivery_assigned' => Symbols.moped,
    'order_completed' => Symbols.check_circle,
    'order_cancelled' => Symbols.cancel,
    'new_order' ||
    'order_status_changed' ||
    'order_reminder' ||
    'order_placed' =>
      Symbols.shopping_bag,
    'payment_success' || 'payout_update' || 'refund_completed' =>
      Symbols.payments,
    'refund_failed' => Symbols.error,
    'dispute_opened' || 'dispute_resolved' => Symbols.flag,
    'new_review' || 'review_response' => Symbols.star,
    'new_listing_nearby' ||
    'favorite_business_new_listing' ||
    'listing_back_in_stock' ||
    'promotion' =>
      Symbols.local_offer,
    'impact' => Symbols.eco,
    _ => Symbols.notifications,
  };
  if (n.isRead) {
    return (
      icon: icon,
      bg: CnColors.surfaceContainer,
      fg: CnColors.primary,
    );
  }
  return switch (categoryOf(n.type)) {
    NotifCategory.payments => (
        icon: icon,
        bg: CnColors.secondaryFixed.withValues(alpha: 0.5),
        fg: CnColors.secondary,
      ),
    _ => (
        icon: icon,
        bg: CnColors.primaryFixed.withValues(alpha: 0.4),
        fg: CnColors.primary,
      ),
  };
}

/// One notification in the list.
class NotificationCard extends StatelessWidget {
  const NotificationCard({
    super.key,
    required this.notification,
    required this.now,
    required this.onTap,
    required this.onAction,
    required this.onDelete,
  });

  final AppNotification notification;
  final DateTime now;
  final VoidCallback onTap;
  final VoidCallback onAction;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final n = notification;
    final style = notificationStyle(n);
    final action = actionFor(n);
    final when = n.createdAt;

    return Dismissible(
      key: ValueKey('notif-${n.id}'),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onDelete(),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: CnColors.errorContainer,
          borderRadius: BorderRadius.circular(CnRadius.lg),
        ),
        child: const Icon(Symbols.delete, color: CnColors.onErrorContainer),
      ),
      child: Semantics(
        button: true,
        label: '${n.title}. ${n.isRead ? 'Read' : 'Unread'}',
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Opacity(
            opacity: n.isRead ? 0.95 : 1,
            child: AccountCard(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration:
                        BoxDecoration(color: style.bg, shape: BoxShape.circle),
                    child: Icon(style.icon, size: 24, color: style.fg),
                  ),
                  const SizedBox(width: CnSpace.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                n.title,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: CnText.headlineMd.copyWith(
                                  fontSize: 16,
                                  height: 22 / 16,
                                  color: n.isRead
                                      ? CnColors.onSurface
                                      : CnColors.primary,
                                ),
                              ),
                            ),
                            if (!n.isRead) ...[
                              const SizedBox(width: 8),
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Container(
                                  width: 10,
                                  height: 10,
                                  decoration: const BoxDecoration(
                                    color: CnColors.secondaryContainer,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (n.body.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            n.body,
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                            style: CnText.bodyMd.copyWith(
                              color: n.isRead
                                  ? CnColors.onSurfaceVariant
                                  : CnColors.onSurface,
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            if (when != null)
                              Expanded(
                                child: Row(
                                  children: [
                                    Icon(
                                      n.isRead
                                          ? Symbols.done_all
                                          : Symbols.schedule,
                                      size: 14,
                                      color: CnColors.onSurfaceVariant,
                                    ),
                                    const SizedBox(width: 4),
                                    Flexible(
                                      child: Text(
                                        notificationTimeLabel(when, now),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: CnText.labelSm.copyWith(
                                          color: CnColors.onSurfaceVariant,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else
                              const Spacer(),
                            if (action != null)
                              GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: onAction,
                                child: ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(minHeight: 32),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        actionLabel(action),
                                        style: CnText.labelSm.copyWith(
                                          color: n.isRead
                                              ? CnColors.onSurfaceVariant
                                              : CnColors.primary,
                                        ),
                                      ),
                                      Icon(Symbols.chevron_right,
                                          size: 16,
                                          color: n.isRead
                                              ? CnColors.onSurfaceVariant
                                              : CnColors.primary),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shown when the person has no notifications at all.
class _EmptyNotifications extends StatelessWidget {
  const _EmptyNotifications();

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
          CnSpace.margin, CnSpace.lg, CnSpace.margin, CnSpace.xl),
      children: [
        Center(
          child: SizedBox(
            width: 176,
            height: 176,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: CnColors.secondaryContainer.withValues(alpha: 0.3),
                    shape: BoxShape.circle,
                  ),
                ),
                Container(
                  width: 112,
                  height: 112,
                  decoration: const BoxDecoration(
                    color: CnColors.forest,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Symbols.notifications,
                      size: 56, color: CnColors.sunnyYellow, fill: 1),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: CnSpace.lg),
        Text(
          'No notifications to display',
          textAlign: TextAlign.center,
          style: CnText.headlineLg.copyWith(color: CnColors.primary),
        ),
        const SizedBox(height: 8),
        Text(
          "You're all caught up! When vendors post surplus drops, your orders "
          'update, or you earn impact badges, they will show up here.',
          textAlign: TextAlign.center,
          style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
        ),
        const SizedBox(height: CnSpace.lg),
        CnButton.filled(
          label: 'Explore surplus food',
          trailing: Symbols.arrow_forward,
          onPressed: () => context.go('/home'),
        ),
        const SizedBox(height: CnSpace.lg),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => context.push('/profile/settings'),
          child: AccountCard(
            color: CnColors.surfaceContainerLow,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(
                    color: CnColors.surfaceContainerHigh,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Symbols.notifications_active,
                      size: 22, color: CnColors.primary),
                ),
                const SizedBox(width: CnSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text('Notification Preferences',
                              style: CnText.titleSm
                                  .copyWith(color: CnColors.primary)),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: CnColors.secondaryFixed
                                  .withValues(alpha: 0.5),
                              borderRadius:
                                  BorderRadius.circular(CnRadius.full),
                            ),
                            child: Text('Kigali Tip',
                                style: CnText.labelSm
                                    .copyWith(color: CnColors.secondary)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Make sure push notifications are enabled on your phone '
                        'so you never miss an evening bakery drop in Kigali.',
                        style: CnText.bodyMd
                            .copyWith(color: CnColors.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
