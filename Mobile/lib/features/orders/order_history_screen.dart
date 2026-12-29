import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/models/order_model.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/providers/cart_provider.dart';
import '../../core/models/listing_model.dart';
import '../../core/providers/listings_provider.dart';
import '../../core/providers/orders_provider.dart';
import '../../core/utils/order_display.dart';
import '../../core/utils/order_filters.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_header_panel.dart';
import '../../ui/widgets/cn_button.dart';
import '../../ui/widgets/cn_image.dart';
import '../profile/account_kit.dart' show HairlineCard;
import '../../ui/widgets/cn_sheet.dart';

/// Order history (Stitch flow 6: "Order history - active" and "- past"):
/// what is on its way now, and what was ordered before.
class OrderHistoryScreen extends ConsumerStatefulWidget {
  const OrderHistoryScreen({super.key, this.clock = DateTime.now});

  final DateTime Function() clock;

  @override
  ConsumerState<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends ConsumerState<OrderHistoryScreen> {
  bool _past = false;
  final _search = TextEditingController();
  PastStatus _status = PastStatus.all;
  DateRange _range = DateRange.any;

  @override
  void initState() {
    super.initState();
    // The list is kept for the whole session, so an order the shop has moved
    // on (ready, completed) would still read as it did when last loaded.
    // Read it again each time the tab is opened.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ref.read(authProvider) is AuthAuthenticated) {
        ref.invalidate(ordersProvider);
      }
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool get _hasFilters =>
      _search.text.isNotEmpty ||
      _status != PastStatus.all ||
      _range != DateRange.any;

  void _changed() => setState(() {});
  void _showPast(bool past) => setState(() => _past = past);
  void _setStatus(PastStatus s) => setState(() => _status = s);

  void _reset() {
    setState(() {
      _search.clear();
      _status = PastStatus.all;
      _range = DateRange.any;
    });
  }

  Future<void> _pickRange() async {
    final picked = await showCnChoiceSheet<DateRange>(
      context,
      title: 'Date range',
      options: [for (final r in DateRange.values) (r, r.label)],
      selected: _range,
    );
    if (picked != null && mounted) setState(() => _range = picked);
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = ref.watch(authProvider) is AuthAuthenticated;
    final now = widget.clock();

    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          Consumer(
            builder: (context, ref, _) {
              final cartCount = ref.watch(cartCountProvider);
              final orders =
                  signedIn ? ref.watch(ordersProvider).valueOrNull : null;
              return CnHeaderPanel(
                logoLeading: true,
                rings: false,
                trailing: [
                  CnHeaderCircle(
                    icon: Symbols.shopping_bag,
                    label: cartCount == 0
                        ? 'Cart'
                        : 'Cart ($cartCount ${cartCount == 1 ? 'item' : 'items'})',
                    badge: cartCount,
                    onTap: () => signedIn
                        ? context.push('/cart')
                        : context.push('/auth/login'),
                  ),
                ],
                headline: 'Orders',
                headlineSize: 46,
                bottomPadding: 20,
                bottom: signedIn
                    ? _Tabs(
                        past: _past,
                        activeCount:
                            orders?.where((o) => !o.isPast).length ?? 0,
                        pastCount: orders?.where((o) => o.isPast).length ?? 0,
                        onSelect: _showPast,
                      )
                    : null,
              );
            },
          ),
          Expanded(
            child: !signedIn
                ? _SignedOut(onLogin: () => context.go('/auth/login'))
                : _Body(
                    state: this,
                    now: now,
                  ),
          ),
        ],
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.state, required this.now});

  final _OrderHistoryScreenState state;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(ordersProvider);
    return RefreshIndicator(
      color: CnColors.primary,
      onRefresh: () async {
        ref.invalidate(myReviewListProvider);
        ref.invalidate(ordersProvider);
        await ref.read(ordersProvider.future);
      },
      child: async.when(
        loading: () => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(CnSpace.margin),
          children: const [_Skeleton(), SizedBox(height: 24), _Skeleton()],
        ),
        error: (_, __) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(CnSpace.margin),
          children: [
            const SizedBox(height: 32),
            const Icon(Symbols.cloud_off, size: 48, color: CnColors.outline),
            const SizedBox(height: 12),
            Text(
              'We could not load your orders',
              textAlign: TextAlign.center,
              style: CnText.headlineMd.copyWith(color: CnColors.primary),
            ),
            const SizedBox(height: 20),
            CnButton.cta(
              label: 'Try again',
              onPressed: () => ref.invalidate(ordersProvider),
            ),
          ],
        ),
        data: (orders) => _Loaded(state: state, orders: orders, now: now),
      ),
    );
  }
}

class _Loaded extends ConsumerWidget {
  const _Loaded({required this.state, required this.orders, required this.now});

  final _OrderHistoryScreenState state;
  final List<Order> orders;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = orders.where((o) => !o.isPast).toList();
    final past = orders.where((o) => o.isPast).toList();
    final reviews =
        ref.watch(myReviewsProvider).valueOrNull ?? const <String, int>{};

    final onPast = state._past;
    final shown = onPast
        ? matchingQuery(
            filterPast(past,
                status: state._status, range: state._range, now: now),
            state._search.text,
          )
        : matchingQuery(active, state._search.text);

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
          CnSpace.margin - 4, 20, CnSpace.margin - 4, CnSpace.xl + 24),
      children: [
        _SearchField(
          controller: state._search,
          canReset: state._hasFilters,
          onChanged: (_) => state._changed(),
          onReset: state._reset,
        ),
        if (onPast) ...[
          const SizedBox(height: 14),
          _FilterChips(
            status: state._status,
            range: state._range,
            onStatus: state._setStatus,
            onRange: state._pickRange,
          ),
        ],
        const SizedBox(height: 16),
        if (shown.isEmpty)
          _Empty(
            past: onPast,
            hasOrders: orders.isNotEmpty,
            filtered: state._hasFilters,
            onReset: state._reset,
            onBrowse: () => context.go('/home'),
          )
        else
          for (var i = 0; i < shown.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            _OrderRow(
              order: shown[i],
              now: now,
              rating: reviews[shown[i].id],
            ),
          ],
        if (onPast && mealsRescued(past) > 0) ...[
          const SizedBox(height: 16),
          _ImpactCard(meals: mealsRescued(past)),
        ],
      ],
    );
  }
}

// ── Search, tabs, chips ──────────────────────────────────────────────────────

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.canReset,
    required this.onChanged,
    required this.onReset,
  });

  final TextEditingController controller;
  final bool canReset;
  final ValueChanged<String> onChanged;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 50,
      padding: const EdgeInsets.only(left: 16, right: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(CnRadius.xl),
        border: Border.all(color: CnColors.outlineVariant, width: 1.5),
      ),
      child: Row(
        children: [
          const Icon(Symbols.search,
              size: 24, color: CnColors.primaryContainer),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              textInputAction: TextInputAction.search,
              style: CnText.custom(
                  size: 15, line: 20, color: CnColors.primaryContainer),
              cursorColor: CnColors.primaryContainer,
              decoration: InputDecoration(
                isCollapsed: true,
                contentPadding: EdgeInsets.zero,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                focusedErrorBorder: InputBorder.none,
                filled: false,
                hintText: 'Search by vendor',
                hintStyle: CnText.custom(
                    size: 15,
                    line: 20,
                    color: CnColors.onSurfaceVariant.withValues(alpha: 0.7)),
              ),
            ),
          ),
          if (canReset)
            Semantics(
              button: true,
              label: 'Clear search and filters',
              excludeSemantics: true,
              onTap: onReset,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onReset,
                child: const SizedBox(
                  width: 40,
                  height: 40,
                  child: Icon(Symbols.close,
                      size: 20, color: CnColors.primaryContainer),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// "Active (2)" and "Past (12)" in the Moringa header.
class _Tabs extends StatelessWidget {
  const _Tabs({
    required this.past,
    required this.activeCount,
    required this.pastCount,
    required this.onSelect,
  });

  final bool past;
  final int activeCount;
  final int pastCount;
  final ValueChanged<bool> onSelect;

  @override
  Widget build(BuildContext context) {
    Widget tab(String label, int count, bool selected, VoidCallback onTap) {
      final text = count > 0 ? '$label ($count)' : label;
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          label: text,
          excludeSemantics: true,
          onTap: onTap,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              height: 40,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: selected ? CnColors.sunnyYellow : Colors.transparent,
                borderRadius: BorderRadius.circular(CnRadius.base),
              ),
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: CnText.labelLg.copyWith(
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected
                      ? CnColors.primaryContainer
                      : CnColors.inverseOnSurface,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: CnColors.forestLight,
        borderRadius: BorderRadius.circular(CnRadius.lg),
      ),
      child: Row(
        children: [
          tab('Active', activeCount, !past, () => onSelect(false)),
          tab('Past', pastCount, past, () => onSelect(true)),
        ],
      ),
    );
  }
}

class _FilterChips extends StatelessWidget {
  const _FilterChips({
    required this.status,
    required this.range,
    required this.onStatus,
    required this.onRange,
  });

  final PastStatus status;
  final DateRange range;
  final ValueChanged<PastStatus> onStatus;
  final VoidCallback onRange;

  @override
  Widget build(BuildContext context) {
    // [spoken] is what a screen reader says when the printed word is shorter.
    Widget chip(String label, bool selected, VoidCallback onTap,
        {bool menu = false, String? spoken}) {
      final fg = selected ? Colors.white : CnColors.primaryContainer;
      return Semantics(
        button: true,
        selected: selected,
        label: spoken ?? label,
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: selected ? CnColors.primaryContainer : Colors.white,
              borderRadius: BorderRadius.circular(CnRadius.full),
              border: selected
                  ? null
                  : Border.all(color: CnColors.outlineVariant, width: 1.5),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label,
                    style: CnText.bodySemibold
                        .copyWith(color: fg, fontWeight: FontWeight.w500)),
                if (menu) ...[
                  const SizedBox(width: 6),
                  Icon(Symbols.expand_more, size: 20, color: fg),
                ],
              ],
            ),
          ),
        ),
      );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        chip(range == DateRange.any ? 'Any time' : range.label,
            range != DateRange.any, onRange,
            menu: true),
        chip('All', status == PastStatus.all, () => onStatus(PastStatus.all),
            spoken: 'All statuses'),
        chip('Completed', status == PastStatus.completed,
            () => onStatus(PastStatus.completed)),
        chip('Cancelled', status == PastStatus.cancelled,
            () => onStatus(PastStatus.cancelled)),
      ],
    );
  }
}

// ── Cards ────────────────────────────────────────────────────────────────────

/// The status pill of a list row.
class _StatusPill extends StatelessWidget {
  const _StatusPill(this.order);

  final Order order;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, border) = switch (order.status) {
      'ready_for_pickup' => (
          CnColors.sunnyYellow,
          CnColors.primaryContainer,
          null
        ),
      'pending_payment' || 'pending' when !order.isCash => (
          CnColors.tertiaryContainer,
          Colors.white,
          null
        ),
      'cancelled' => (CnColors.errorContainer, CnColors.onErrorContainer, null),
      'completed' => (
          CnColors.surfaceContainerLow,
          CnColors.primaryContainer,
          null
        ),
      'out_for_delivery' || 'preparing' || 'confirmed' || 'paid' => (
          Colors.white,
          CnColors.primaryContainer,
          CnColors.outlineVariant
        ),
      _ => (CnColors.surfaceContainerLow, CnColors.primaryContainer, null),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(CnRadius.full),
        border: border == null ? null : Border.all(color: border, width: 1.5),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 130),
        child: Text(
          order.statusLabel,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style:
              CnText.labelMd.copyWith(color: fg, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

/// One order in the list: picture, where it is from, what it is, where it is
/// now, and the next thing to do.
class _OrderRow extends ConsumerWidget {
  const _OrderRow(
      {required this.order, required this.now, required this.rating});

  final Order order;
  final DateTime now;

  /// The stars the person already gave (past orders), else null.
  final int? rating;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = order.status;
    final past = order.isPast;
    final ready = status == 'ready_for_pickup' && !order.isDelivery;
    final onTheWay = status == 'out_for_delivery';
    final needsPayment = order.awaitingPayment;

    final window = (past || order.isDelivery || order.listingIdsKey.isEmpty)
        ? null
        : ref.watch(orderPickupWindowProvider(order.listingIdsKey)).valueOrNull;
    final windowText = windowLabel(window);
    final eta = order.estimatedDelivery;

    final String sub;
    if (past) {
      final day =
          order.createdAt == null ? null : shortDayLabel(order.createdAt!, now);
      final tail = order.isCancelled
          ? (order.refundLabel ?? rwf(order.total))
          : rwf(order.total);
      sub = day == null ? tail : '$day · $tail';
    } else if (needsPayment) {
      sub = order.paymentLabel;
    } else if (onTheWay && eta != null) {
      sub = 'Arrives about ${clockLabel(eta)}';
    } else if (windowText != null && !order.isDelivery) {
      sub = 'Pickup $windowText';
    } else {
      sub = order.statusMessage;
    }

    final caption =
        [order.shopKind, order.shopArea].whereType<String>().join(' · ');

    void open() => context.push('/orders/${order.id}');

    Widget cta;
    if (past) {
      final canRate = order.isCompleted && rating == null;
      cta = Row(
        children: [
          Expanded(
            child: _RowButton(
              label: 'Reorder',
              onTap: () => reorder(context, ref, order, now: now),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: _RowButton(label: 'Receipt', onTap: open)),
          if (canRate) ...[
            const SizedBox(width: 10),
            Expanded(
              child: _RowButton(
                label: 'Rate order',
                onTap: () =>
                    context.push('/orders/${order.id}/review', extra: 0),
              ),
            ),
          ] else if (order.isCompleted) ...[
            const SizedBox(width: 10),
            Expanded(child: _RowButton(label: 'Reviewed', onTap: open)),
          ],
        ],
      );
    } else if (needsPayment) {
      cta = CnButton.filled(
        label: 'Complete payment',
        height: 44,
        background: CnColors.sunnyYellow,
        foreground: CnColors.primaryContainer,
        shadow: const [],
        textStyle: CnText.bodySemibold.copyWith(fontWeight: FontWeight.w700),
        onPressed: open,
      );
    } else if (onTheWay) {
      cta = CnButton.filled(
        background: CnColors.primaryContainer,
        foreground: Colors.white,
        shadow: const [],
        textStyle: CnText.bodySemibold.copyWith(fontWeight: FontWeight.w700),
        // The courier shares no live position, so none is promised.
        label: 'Track order',
        height: 44,
        onPressed: () => context.push('/orders/${order.id}/tracking'),
      );
    } else if (ready) {
      cta = CnButton.filled(
          background: CnColors.primaryContainer,
          foreground: Colors.white,
          shadow: const [],
          textStyle: CnText.bodySemibold.copyWith(fontWeight: FontWeight.w700),
          label: 'View pickup QR & details',
          height: 44,
          onPressed: open);
    } else {
      cta = CnButton.filled(
          background: CnColors.primaryContainer,
          foreground: Colors.white,
          shadow: const [],
          textStyle: CnText.bodySemibold.copyWith(fontWeight: FontWeight.w700),
          label: 'View order details',
          height: 44,
          onPressed: open);
    }

    return Semantics(
      container: true,
      label: '${order.shopName}, ${order.listTitle}, ${order.statusLabel}',
      child: HairlineCard(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                  button: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: open,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(CnRadius.md),
                          child: SizedBox(
                            width: 64,
                            height: 64,
                            child: CnImage(order.photo,
                                icon: Symbols.storefront, iconSize: 28),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Text(
                                      (caption.isEmpty
                                              ? order.shopName
                                              : caption)
                                          .toUpperCase(),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: CnText.monoCustom(
                                        size: 10,
                                        line: 14,
                                        tracking: 0.12,
                                        color: CnColors.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  _StatusPill(order),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(order.listTitle,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: CnText.titleSm.copyWith(
                                      color: CnColors.primaryContainer)),
                              const SizedBox(height: 2),
                              Text(sub,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: CnText.bodyMd.copyWith(
                                      color: CnColors.onSurfaceVariant)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  )),
              const SizedBox(height: 14),
              cta,
            ],
          ),
        ),
      ),
    );
  }
}

/// An outlined pill under a past order (Reorder, Receipt, Rate order).
class _RowButton extends StatelessWidget {
  const _RowButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(CnRadius.full),
              border: Border.all(color: CnColors.primaryContainer, width: 1.5),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: CnText.bodySemibold.copyWith(
                    color: CnColors.primaryContainer,
                    fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ),
      );
}

class _ImpactCard extends StatelessWidget {
  const _ImpactCard({required this.meals});

  final int meals;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$meals ${meals == 1 ? 'meal' : 'meals'} rescued. View My Impact',
      excludeSemantics: true,
      onTap: () => context.push('/impact'),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => context.push('/impact'),
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          decoration: BoxDecoration(
            color: CnColors.sunnyYellow,
            borderRadius: BorderRadius.circular(CnRadius.xl),
          ),
          child: Row(
            children: [
              const Icon(Symbols.eco,
                  size: 30, color: CnColors.primaryContainer),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Total meals rescued through your orders',
                        style: CnText.bodyMd
                            .copyWith(color: CnColors.primaryContainer)),
                    Text('$meals ${meals == 1 ? 'MEAL' : 'MEALS'}',
                        style: CnText.antonCustom(
                            size: 28,
                            line: 30,
                            color: CnColors.primaryContainer)),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Text('View My Impact',
                  textAlign: TextAlign.right,
                  style: CnText.bodySemibold.copyWith(
                      color: CnColors.primaryContainer,
                      fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Empty, signed-out, loading ───────────────────────────────────────────────

class _Empty extends StatelessWidget {
  const _Empty({
    required this.past,
    required this.hasOrders,
    required this.filtered,
    required this.onReset,
    required this.onBrowse,
  });

  final bool past;
  final bool hasOrders;
  final bool filtered;
  final VoidCallback onReset;
  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context) {
    final String title;
    final String body;
    if (filtered) {
      title = 'No orders match';
      body = 'Try a different shop name or clear the filters.';
    } else if (past) {
      title = 'No past orders yet';
      body = 'Orders you have collected or cancelled will show up here.';
    } else {
      title = 'No active orders';
      body = hasOrders
          ? 'Nothing is on its way right now. Your earlier orders are under Past.'
          : 'Find a surplus deal near you and it will show up here.';
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        children: [
          Container(
            width: 88,
            height: 88,
            decoration: const BoxDecoration(
              color: CnColors.surfaceContainer,
              shape: BoxShape.circle,
            ),
            child: const Icon(Symbols.receipt_long,
                size: 40, color: CnColors.primaryContainer),
          ),
          const SizedBox(height: 20),
          Text(title,
              textAlign: TextAlign.center,
              style: CnText.headlineMd.copyWith(color: CnColors.primary)),
          const SizedBox(height: 8),
          Text(body,
              textAlign: TextAlign.center,
              style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
          const SizedBox(height: 24),
          if (filtered)
            CnButton.outlined(label: 'Clear filters', onPressed: onReset)
          else if (!past)
            CnButton.cta(label: 'Find a deal', onPressed: onBrowse),
        ],
      ),
    );
  }
}

class _SignedOut extends StatelessWidget {
  const _SignedOut({required this.onLogin});

  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(CnSpace.margin),
        children: [
          const SizedBox(height: 48),
          const Icon(Symbols.receipt_long,
              size: 56, color: CnColors.primaryContainer),
          const SizedBox(height: 16),
          Text('LOG IN TO SEE YOUR ORDERS',
              textAlign: TextAlign.center,
              style: CnText.headlineLg.copyWith(color: CnColors.primary)),
          const SizedBox(height: 8),
          Text('Your active orders and pickups will be here.',
              textAlign: TextAlign.center,
              style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
          const SizedBox(height: 24),
          CnButton.cta(label: 'Log in', onPressed: onLogin),
        ],
      );
}

class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) => Container(
        height: 220,
        decoration: BoxDecoration(
          color: CnColors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(CnRadius.lg),
        ),
      );
}

// ── Reorder ──────────────────────────────────────────────────────────────────

/// Puts what is still on offer from this order back in the cart. Surplus deals
/// are one-off, so anything gone is said plainly; if nothing is left the shop's
/// page opens instead.
Future<void> reorder(
  BuildContext context,
  WidgetRef ref,
  Order order, {
  required DateTime now,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final router = GoRouter.of(context);
  final shopId = order.business?['_id']?.toString();

  void say(String text) {
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: CnColors.forest,
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(CnRadius.base)),
        content:
            Text(text, style: CnText.labelLg.copyWith(color: CnColors.cream)),
      ),
    );
  }

  try {
    final live = <Listing>[];
    for (final id in order.items
        .map((i) => i.listingId)
        .where((i) => i.isNotEmpty)
        .toSet()) {
      try {
        live.add(await ref.refresh(listingDetailProvider(id).future));
      } catch (_) {
        // A listing that cannot be read any more is simply not on offer.
      }
    }
    final plan = planReorder(order, live, now);
    if (plan.isEmpty) {
      say('Those items are no longer on offer.');
      if (shopId != null && shopId.isNotEmpty) {
        router.push('/business/$shopId/profile');
      }
      return;
    }
    final cart = ref.read(cartProvider.notifier);
    for (final line in plan.available) {
      for (var i = 0; i < line.quantity; i++) {
        cart.addItem(line.listing);
      }
    }
    if (plan.missing > 0) {
      say(plan.missing == 1
          ? '1 item is no longer on offer, so it was left out.'
          : '${plan.missing} items are no longer on offer, so they were left out.');
    }
    router.push('/cart');
  } catch (_) {
    say('We could not check what is on offer. Please try again.');
  }
}
