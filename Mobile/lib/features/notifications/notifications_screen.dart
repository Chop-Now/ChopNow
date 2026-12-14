import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/models/notification_model.dart';
import '../../core/providers/notifications_provider.dart';
import '../../core/providers/orders_provider.dart';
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
    // Always ask the server when the screen opens: a cached list from earlier
    // in the session would hide what happened since (order accepted, refund...).
    WidgetsBinding.instance.addPostFrameCallback((_) => _load(refresh: true));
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
        Padding(
          padding: const EdgeInsets.fromLTRB(
              CnSpace.margin - 4, 18, CnSpace.margin - 4, 0),
          child: Semantics(
            header: true,
            child: Text('NOTIFICATIONS',
                style: CnText.antonCustom(
                    size: 46, line: 48, color: CnColors.primaryContainer)),
          ),
        ),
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
                  CnSpace.margin - 4, 0, CnSpace.margin - 4, 12),
              child: NotificationCard(
                notification: n,
                alreadyReviewed: n.orderId != null &&
                    (ref.watch(myReviewsProvider).valueOrNull ??
                            const <String, int>{})
                        .containsKey(n.orderId),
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
        const _PreferencesRow(),
        if (defaultTargetPlatform != TargetPlatform.iOS) const _PushTip(),
      ],
    );
  }
}

/// "Notification Preferences" row under the list.
class _PreferencesRow extends StatelessWidget {
  const _PreferencesRow();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(
            CnSpace.margin - 4, 8, CnSpace.margin - 4, 0),
        child: Semantics(
          button: true,
          label: 'Notification Preferences',
          excludeSemantics: true,
          onTap: () => context.push('/profile/settings'),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => context.push('/profile/settings'),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 18),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: CnColors.hairline)),
              ),
              child: Row(
                children: [
                  const Icon(Symbols.settings,
                      size: 26, color: CnColors.primaryContainer),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text('Notification Preferences',
                        style: CnText.headlineMd
                            .copyWith(color: CnColors.primaryContainer)),
                  ),
                  const Icon(Symbols.chevron_right,
                      size: 24, color: CnColors.primaryContainer),
                ],
              ),
            ),
          ),
        ),
      );
}

/// The Moringa "Kigali tip" card (push is Android-only for now).
class _PushTip extends StatelessWidget {
  const _PushTip();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(
            CnSpace.margin - 4, 16, CnSpace.margin - 4, 0),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: CnColors.primaryContainer,
            borderRadius: BorderRadius.circular(CnRadius.xl),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Symbols.notifications,
                  size: 26, color: CnColors.secondaryContainer),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('KIGALI TIP',
                        style: CnText.monoCustom(
                            size: 11,
                            line: 16,
                            tracking: 0.2,
                            color: CnColors.secondaryContainer)),
                    const SizedBox(height: 2),
                    Text(
                        'Turn on push so you hear the moment your food is ready.',
                        style: CnText.bodyLg
                            .copyWith(color: CnColors.inverseOnSurface)),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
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
      padding: const EdgeInsets.fromLTRB(
          CnSpace.margin - 4, 18, CnSpace.margin - 4, 18),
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
          constraints: const BoxConstraints(minHeight: 44),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          decoration: BoxDecoration(
            color: selected ? CnColors.primaryContainer : Colors.white,
            borderRadius: BorderRadius.circular(CnRadius.full),
            border: selected
                ? null
                : Border.all(color: CnColors.hairline, width: 1.5),
          ),
          child: Text(
            label,
            style: CnText.titleSm.copyWith(
              color: selected
                  ? CnColors.inverseOnSurface
                  : CnColors.primaryContainer,
            ),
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
    'payment_success' ||
    'payout_update' ||
    'refund_completed' =>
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
  // Unread ones take the colour of their kind; read ones are all cream.
  if (n.isRead) {
    return (
      icon: icon,
      bg: CnColors.surfaceContainerLow,
      fg: CnColors.primaryContainer
    );
  }
  final deal = const {
    'new_listing_nearby',
    'favorite_business_new_listing',
    'listing_back_in_stock',
    'promotion',
  }.contains(n.type);
  if (deal) {
    return (
      icon: Symbols.local_fire_department,
      bg: CnColors.tertiaryContainer,
      fg: Colors.white
    );
  }
  return switch (categoryOf(n.type)) {
    NotifCategory.payments => (
        icon: Symbols.account_balance_wallet,
        bg: CnColors.primaryContainer,
        fg: CnColors.secondaryContainer,
      ),
    NotifCategory.orders => (
        icon: icon == Symbols.shopping_bag ? Symbols.package_2 : icon,
        bg: CnColors.secondaryContainer,
        fg: CnColors.primaryContainer,
      ),
    _ => (
        icon: icon,
        bg: CnColors.surfaceContainerLow,
        fg: CnColors.primaryContainer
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
    this.alreadyReviewed = false,
  });

  /// The person has already reviewed this order, so "Review" is not offered again.
  final bool alreadyReviewed;

  final AppNotification notification;
  final DateTime now;
  final VoidCallback onTap;
  final VoidCallback onAction;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final n = notification;
    final style = notificationStyle(n);
    final rawAction = actionFor(n);
    final action =
        (alreadyReviewed && rawAction == NotifAction.review) ? null : rawAction;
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
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(CnRadius.xl),
              border: Border.all(color: CnColors.hairline),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration:
                      BoxDecoration(color: style.bg, shape: BoxShape.circle),
                  child: Icon(style.icon, size: 28, color: style.fg),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              notificationBadge(n.type).toUpperCase(),
                              style: CnText.monoCustom(
                                  size: 11,
                                  line: 16,
                                  tracking: 0.2,
                                  color: CnColors.onSurfaceVariant),
                            ),
                          ),
                          if (!n.isRead) ...[
                            const SizedBox(width: 8),
                            Container(
                              width: 12,
                              height: 12,
                              margin: const EdgeInsets.only(top: 2),
                              decoration: const BoxDecoration(
                                color: CnColors.tertiaryContainer,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        n.title,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: CnText.headlineMd
                            .copyWith(color: CnColors.primaryContainer),
                      ),
                      if (n.body.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          n.body,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: CnText.bodyMd
                              .copyWith(color: CnColors.onSurfaceVariant),
                        ),
                      ],
                      if (when != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          notificationTimeLabel(when, now).toUpperCase(),
                          style: CnText.monoCustom(
                              size: 11,
                              line: 16,
                              tracking: 0.2,
                              color: CnColors.onSurfaceVariant),
                        ),
                      ],
                      if (action != null) ...[
                        const SizedBox(height: 10),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Semantics(
                              button: true,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: onAction,
                                child: Container(
                                  constraints:
                                      const BoxConstraints(minHeight: 44),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 22),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: CnColors.secondaryContainer,
                                    borderRadius:
                                        BorderRadius.circular(CnRadius.full),
                                  ),
                                  child: Text(
                                    actionLabel(action),
                                    style: CnText.titleSm.copyWith(
                                        color: CnColors.primaryContainer),
                                  ),
                                ),
                              )),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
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
          'NO NOTIFICATIONS TO DISPLAY',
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
        Semantics(
            button: true,
            child: GestureDetector(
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
            )),
      ],
    );
  }
}
