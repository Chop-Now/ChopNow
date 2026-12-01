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
import 'widgets/order_kit.dart';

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
    final picked = await showModalBottomSheet<DateRange>(
      context: context,
      backgroundColor: CnColors.surfaceContainerLowest,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding:
              const EdgeInsets.fromLTRB(CnSpace.margin, 12, CnSpace.margin, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 48,
                  height: 6,
                  decoration: BoxDecoration(
                    color: CnColors.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(CnRadius.full),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text('DATE RANGE',
                  style: CnText.headlineLg.copyWith(color: CnColors.primary)),
              const SizedBox(height: 8),
              for (final r in DateRange.values)
                Semantics(
                  button: true,
                  selected: r == _range,
                  label: r.label,
                  excludeSemantics: true,
                  onTap: () => Navigator.of(ctx).pop(r),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => Navigator.of(ctx).pop(r),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 52),
                      alignment: Alignment.centerLeft,
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              r.label,
                              style: (r == _range
                                      ? CnText.bodySemibold
                                      : CnText.bodyMd)
                                  .copyWith(color: CnColors.onSurface),
                            ),
                          ),
                          if (r == _range)
                            const Icon(Symbols.check,
                                size: 20, color: CnColors.primary),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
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
        ref.invalidate(myReviewsProvider);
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
          CnSpace.margin - 4, 16, CnSpace.margin - 4, CnSpace.xl + 24),
      children: [
        if (onPast)
          Align(
            alignment: Alignment.centerRight,
            child: Semantics(
              button: true,
              label: 'Choose a date range',
              excludeSemantics: true,
              onTap: state._pickRange,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: state._pickRange,
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: CnColors.surfaceContainerLowest,
                    shape: BoxShape.circle,
                    border: Border.all(color: CnColors.outlineVariant),
                  ),
                  child: const Icon(Symbols.calendar_month,
                      size: 22, color: CnColors.primaryContainer),
                ),
              ),
            ),
          ),
        const SizedBox(height: 8),
        _SearchField(
          controller: state._search,
          canReset: state._hasFilters,
          onChanged: (_) => state._changed(),
          onReset: state._reset,
        ),
        const SizedBox(height: 16),
        _Tabs(
          past: onPast,
          activeCount: active.length,
          pastCount: past.length,
          onSelect: state._showPast,
        ),
        if (onPast) ...[
          const SizedBox(height: 12),
          _FilterChips(
            status: state._status,
            range: state._range,
            onStatus: state._setStatus,
            onRange: state._pickRange,
          ),
        ],
        const SizedBox(height: 24),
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
            if (i > 0) SizedBox(height: onPast ? 16 : 24),
            onPast
                ? _PastCard(
                    order: shown[i], now: now, rating: reviews[shown[i].id])
                : _ActiveCard(order: shown[i], now: now),
          ],
        if (onPast && mealsRescued(past) > 0) ...[
          const SizedBox(height: 24),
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
      height: 48,
      padding: const EdgeInsets.only(left: 16, right: 8),
      decoration: BoxDecoration(
        color: CnColors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(CnRadius.full),
        boxShadow: CnShadow.sm,
      ),
      child: Row(
        children: [
          const Icon(Symbols.search, size: 22, color: CnColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              textInputAction: TextInputAction.search,
              style: CnText.bodyMd.copyWith(color: CnColors.onSurface),
              cursorColor: CnColors.primary,
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                focusedErrorBorder: InputBorder.none,
                filled: false,
                hintText: 'Search by vendor',
                hintStyle: CnText.bodyMd.copyWith(
                    color: CnColors.onSurfaceVariant.withValues(alpha: 0.7)),
              ),
            ),
          ),
          Semantics(
            button: true,
            label: canReset ? 'Clear search and filters' : 'Filters',
            excludeSemantics: true,
            onTap: canReset ? onReset : null,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: canReset ? onReset : null,
              child: Container(
                width: 32,
                height: 32,
                decoration: const BoxDecoration(
                  color: CnColors.surfaceContainerLowest,
                  shape: BoxShape.circle,
                  boxShadow: CnShadow.sm,
                ),
                child: Icon(canReset ? Symbols.close : Symbols.tune,
                    size: 18, color: CnColors.primary),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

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
    Widget tab(String label, int count, bool selected, bool badge,
        VoidCallback onTap) {
      final fg = selected ? Colors.white : CnColors.primaryContainer;
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          label: count > 0 ? '$label, $count' : label,
          excludeSemantics: true,
          onTap: onTap,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              constraints: const BoxConstraints(minHeight: 44),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color:
                    selected ? CnColors.primaryContainer : Colors.transparent,
                borderRadius: BorderRadius.circular(CnRadius.md),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      !badge && count > 0 ? '$label ($count)' : label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CnText.labelLg
                          .copyWith(fontWeight: FontWeight.w700, color: fg),
                    ),
                  ),
                  if (badge && count > 0) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: selected
                            ? CnColors.secondaryContainer
                            : CnColors.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(CnRadius.full),
                      ),
                      child: Text(
                        '$count',
                        style: CnText.labelSm.copyWith(
                          color: selected
                              ? CnColors.onSecondaryContainer
                              : CnColors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: CnColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(CnRadius.base),
        border: Border.all(color: CnColors.outlineVariant),
      ),
      child: Row(
        children: [
          tab('Active', activeCount, !past, false, () => onSelect(false)),
          tab('Past', pastCount, past, true, () => onSelect(true)),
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
    Widget chip(String label, bool selected, VoidCallback onTap,
        {bool menu = false}) {
      final fg = selected ? CnColors.onPrimary : CnColors.onSurfaceVariant;
      return Semantics(
        button: true,
        selected: selected,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            alignment: Alignment.center,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color:
                    selected ? CnColors.primary : CnColors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(CnRadius.full),
                boxShadow: selected ? CnShadow.sm : null,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(label, style: CnText.labelMd.copyWith(color: fg)),
                  if (menu) ...[
                    const SizedBox(width: 4),
                    Icon(Symbols.expand_more, size: 18, color: fg),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          chip('All statuses', status == PastStatus.all,
              () => onStatus(PastStatus.all)),
          const SizedBox(width: 8),
          chip('Completed', status == PastStatus.completed,
              () => onStatus(PastStatus.completed)),
          const SizedBox(width: 8),
          chip('Cancelled', status == PastStatus.cancelled,
              () => onStatus(PastStatus.cancelled)),
          const SizedBox(width: 8),
          chip(range == DateRange.any ? 'Date range' : range.label,
              range != DateRange.any, onRange,
              menu: true),
        ],
      ),
    );
  }
}

// ── Cards ────────────────────────────────────────────────────────────────────

/// The shop line every card starts with: picture, name, kind and area, status.
class _CardHeader extends StatelessWidget {
  const _CardHeader({required this.order, required this.uppercase});

  final Order order;
  final bool uppercase;

  @override
  Widget build(BuildContext context) {
    final kind = order.shopKind;
    final area = order.shopArea;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ShopAvatar(url: order.photo),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                order.shopName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: CnText.headlineMd.copyWith(color: CnColors.onSurface),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (kind != null || area != null)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (kind != null)
                          Text(kind,
                              style: CnText.labelMd.copyWith(
                                  color: CnColors.primary,
                                  fontWeight: FontWeight.w600)),
                        if (kind != null && area != null)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Text('•',
                                style: CnText.labelMd.copyWith(
                                    color: CnColors.onSurfaceVariant)),
                          ),
                        if (area != null) ...[
                          const Icon(Symbols.location_on,
                              size: 14, color: CnColors.onSurfaceVariant),
                          const SizedBox(width: 2),
                          Flexible(
                            child: Text(area,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: CnText.labelMd.copyWith(
                                    color: CnColors.onSurfaceVariant)),
                          ),
                        ],
                      ],
                    ),
                  OrderStatusPill(order, uppercase: uppercase),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ActiveCard extends ConsumerWidget {
  const _ActiveCard({required this.order, required this.now});

  final Order order;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = order.status;
    final window = (order.isDelivery || order.listingIdsKey.isEmpty)
        ? null
        : ref.watch(orderPickupWindowProvider(order.listingIdsKey)).valueOrNull;
    final closes = closesInLabel(window, now);
    final windowText = windowLabel(window);
    final eta = order.estimatedDelivery;
    final minsAway = eta?.difference(now).inMinutes;
    final code = order.pickupCode;
    final paidLabel = order.paidByMobileMoney
        ? '${order.totalLabel} (MoMo)'
        : order.totalLabel;

    final ready = status == 'ready_for_pickup' && !order.isDelivery;
    final onTheWay = status == 'out_for_delivery';
    final needsPayment = order.awaitingPayment;

    void open() => context.push('/orders/${order.id}');

    return Semantics(
      button: true,
      label: '${order.shopName}, ${order.statusLabel}',
      onTap: open,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: open,
        child: OrderCard(
          radius: CnRadius.lg,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _CardHeader(order: order, uppercase: true),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: CnColors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(CnRadius.base),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      order.itemsSummary,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: CnText.bodySemibold
                          .copyWith(color: CnColors.onSurface),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: 12,
                      runSpacing: 2,
                      children: [
                        Text('Order ${order.reference}',
                            style: CnText.labelSm.copyWith(
                                color: CnColors.onSurfaceVariant,
                                fontWeight: FontWeight.w500)),
                        if (order.createdAt != null)
                          Text(whenLabel(order.createdAt!, now),
                              style: CnText.labelSm.copyWith(
                                  color: CnColors.onSurfaceVariant,
                                  fontWeight: FontWeight.w500)),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  children: [
                    Text(paidLabel,
                        style: CnText.bodyMd
                            .copyWith(color: CnColors.onSurfaceVariant)),
                    Text(rwf(order.total),
                        style: CnText.priceDisplay
                            .copyWith(color: CnColors.primary)),
                  ],
                ),
              ),
              if (ready && code != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: CnColors.primaryContainer.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(CnRadius.base),
                  ),
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    runSpacing: 6,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Symbols.qr_code_2,
                              size: 20, color: CnColors.primary),
                          const SizedBox(width: 8),
                          Text('Pickup Code: $code',
                              style: CnText.labelMd.copyWith(
                                  color: CnColors.primary,
                                  fontWeight: FontWeight.w700)),
                        ],
                      ),
                      if (closes != null)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Symbols.schedule,
                                size: 14, color: CnColors.tertiaryContainer),
                            const SizedBox(width: 4),
                            Text(closes,
                                style: CnText.labelSm.copyWith(
                                    color: CnColors.tertiaryContainer,
                                    fontWeight: FontWeight.w600)),
                          ],
                        ),
                    ],
                  ),
                ),
              ],
              if (!ready &&
                  !order.isDelivery &&
                  windowText != null &&
                  !needsPayment) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Symbols.access_time,
                        size: 16, color: CnColors.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          style: CnText.labelMd
                              .copyWith(color: CnColors.onSurfaceVariant),
                          children: [
                            const TextSpan(text: 'Pickup window: '),
                            TextSpan(
                              text: windowText,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              if (onTheWay && eta != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: CnColors.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(CnRadius.full),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: const BoxDecoration(
                          color: CnColors.primary,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            style: CnText.labelMd
                                .copyWith(color: CnColors.onSurface),
                            children: [
                              const TextSpan(text: 'Estimated delivery: '),
                              TextSpan(
                                text: clockLabel(eta),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800),
                              ),
                              if (minsAway != null && minsAway > 0)
                                TextSpan(text: ' ($minsAway mins away)'),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (ready) ...[
                const SizedBox(height: 16),
                CnButton.filled(
                  label: 'View pickup QR & details',
                  height: 56,
                  background: CnColors.secondaryContainer,
                  foreground: CnColors.onSecondaryContainer,
                  trailing: Symbols.arrow_forward,
                  onPressed: open,
                ),
              ] else if (onTheWay) ...[
                const SizedBox(height: 16),
                CnButton.filled(
                  label: 'Track live courier',
                  height: 56,
                  background: CnColors.surfaceContainerHigh,
                  foreground: CnColors.primary,
                  trailing: Symbols.two_wheeler,
                  onPressed: () => context.push('/orders/${order.id}/tracking'),
                ),
              ] else if (needsPayment) ...[
                const SizedBox(height: 16),
                CnButton.filled(
                  label: 'Complete payment',
                  height: 56,
                  trailing: Symbols.arrow_forward,
                  onPressed: open,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PastCard extends ConsumerWidget {
  const _PastCard(
      {required this.order, required this.now, required this.rating});

  final Order order;
  final DateTime now;

  /// The stars the person already gave, or null if they have not reviewed it.
  final int? rating;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cancelled = order.isCancelled;
    final co2 = order.co2eKg;
    final refund = cancelled ? order.refundLabel : null;

    void open() => context.push('/orders/${order.id}');

    return Semantics(
      button: true,
      label: '${order.shopName}, ${order.statusLabel}',
      onTap: open,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: open,
        child: OrderCard(
          radius: CnRadius.lg,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _CardHeader(order: order, uppercase: false),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: CnColors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(CnRadius.base),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 12,
                      runSpacing: 2,
                      children: [
                        if (order.createdAt != null)
                          Text(whenLabel(order.createdAt!, now),
                              style: CnText.labelSm.copyWith(
                                  color: CnColors.onSurfaceVariant,
                                  fontWeight: FontWeight.w500)),
                        Text(order.reference,
                            style: CnText.labelSm
                                .copyWith(color: CnColors.primary)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(order.itemsSummary,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style:
                            CnText.bodyMd.copyWith(color: CnColors.onSurface)),
                    const SizedBox(height: 4),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      runSpacing: 6,
                      children: [
                        Text(
                          rwf(order.total),
                          style: CnText.priceDisplay.copyWith(
                            color: cancelled
                                ? CnColors.onSurfaceVariant
                                : CnColors.primary,
                            decoration:
                                cancelled ? TextDecoration.lineThrough : null,
                          ),
                        ),
                        if (refund != null)
                          _Chip(
                            icon: Symbols.currency_exchange,
                            label: refund,
                            background:
                                CnColors.errorContainer.withValues(alpha: 0.6),
                            foreground: CnColors.onErrorContainer,
                          )
                        else if (!cancelled)
                          _Chip(
                            icon: order.isCash ? Symbols.payments : null,
                            dot: !order.isCash,
                            label: order.isCash
                                ? order.paymentLabel
                                : 'Mobile Money',
                            background: CnColors.surfaceContainerHigh,
                            foreground: CnColors.onSurfaceVariant,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              if (order.isCompleted && rating == null) ...[
                const SizedBox(height: 12),
                _RatePrompt(order: order),
              ] else if (order.isCompleted && rating != null) ...[
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Symbols.star,
                              size: 16, fill: 1, color: CnColors.secondary),
                          const SizedBox(width: 4),
                          Text('$rating.0',
                              style: CnText.labelSm
                                  .copyWith(color: CnColors.secondary)),
                          const SizedBox(width: 4),
                          Text('(You reviewed)',
                              style: CnText.labelSm.copyWith(
                                  color: CnColors.onSurfaceVariant,
                                  fontWeight: FontWeight.w500)),
                        ],
                      ),
                      if (co2 != null)
                        Text('Saved ~${kgLabel(co2)} CO2',
                            style: CnText.labelSm.copyWith(
                                color: CnColors.onSurfaceVariant,
                                fontWeight: FontWeight.w500)),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  if (cancelled) ...[
                    Expanded(
                      child: CnButton.filled(
                        label: 'View details',
                        height: 48,
                        background: CnColors.surfaceContainer,
                        foreground: CnColors.onSurface,
                        shadow: const [],
                        textStyle: CnText.labelLg,
                        onPressed: open,
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: CnButton.filled(
                      label: 'Reorder',
                      height: 48,
                      background: CnColors.primary,
                      foreground: CnColors.onPrimary,
                      leading: Symbols.replay,
                      textStyle: CnText.labelLg,
                      onPressed: () => reorder(context, ref, order, now: now),
                    ),
                  ),
                  if (!cancelled) ...[
                    const SizedBox(width: 8),
                    Semantics(
                      button: true,
                      label: 'View receipt',
                      excludeSemantics: true,
                      onTap: open,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: open,
                        child: Container(
                          width: 48,
                          height: 48,
                          decoration: const BoxDecoration(
                            color: CnColors.surfaceContainer,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Symbols.receipt,
                              size: 22, color: CnColors.onSurface),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.background,
    required this.foreground,
    this.icon,
    this.dot = false,
  });

  final String label;
  final Color background;
  final Color foreground;
  final IconData? icon;
  final bool dot;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(CnRadius.full),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (dot)
              Container(
                width: 8,
                height: 8,
                margin: const EdgeInsets.only(right: 4),
                decoration: const BoxDecoration(
                  color: CnColors.secondaryContainer,
                  shape: BoxShape.circle,
                ),
              ),
            if (icon != null) ...[
              Icon(icon, size: 14, color: foreground),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(label,
                  style: CnText.labelSm.copyWith(
                      color: foreground, fontWeight: FontWeight.w500)),
            ),
          ],
        ),
      );
}

/// "How was the food from X?" with five stars; tapping one opens the review
/// with that rating already chosen.
class _RatePrompt extends StatelessWidget {
  const _RatePrompt({required this.order});

  final Order order;

  void _rate(BuildContext context, int stars) =>
      context.push('/orders/${order.id}/review', extra: stars);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: CnColors.secondaryFixed.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(CnRadius.base),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Symbols.star,
                  size: 18, fill: 1, color: CnColors.secondary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'How was the food from ${order.shopName}?',
                  style: CnText.labelMd.copyWith(color: CnColors.onSurface),
                ),
              ),
              const SizedBox(width: 8),
              Semantics(
                button: true,
                label: 'Rate order',
                excludeSemantics: true,
                onTap: () => _rate(context, 0),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _rate(context, 0),
                  child: ConstrainedBox(
                    constraints:
                        const BoxConstraints(minHeight: 32, minWidth: 44),
                    child: Align(
                      alignment: Alignment.centerRight,
                      widthFactor: 1,
                      child: Text('Rate order',
                          style: CnText.labelSm
                              .copyWith(color: CnColors.secondary)),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              for (var i = 1; i <= 5; i++)
                Semantics(
                  button: true,
                  label: i == 1 ? '1 star' : '$i stars',
                  excludeSemantics: true,
                  onTap: () => _rate(context, i),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _rate(context, i),
                    child: SizedBox(
                      width: 40,
                      height: 40,
                      child: Icon(Symbols.star,
                          size: 26,
                          color: CnColors.secondary.withValues(alpha: 0.6)),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ImpactCard extends StatelessWidget {
  const _ImpactCard({required this.meals});

  final int meals;

  @override
  Widget build(BuildContext context) {
    return OrderCard(
      color: CnColors.surfaceContainerLow,
      radius: CnRadius.lg,
      padding: const EdgeInsets.all(20),
      shadow: const [],
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: CnColors.secondaryContainer.withValues(alpha: 0.4),
              shape: BoxShape.circle,
            ),
            child: const Icon(Symbols.eco,
                size: 24, fill: 1, color: CnColors.onSecondaryContainer),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "You've rescued $meals ${meals == 1 ? 'meal' : 'meals'}!",
                  style: CnText.titleSm.copyWith(color: CnColors.onSurface),
                ),
                const SizedBox(height: 4),
                Text(
                  'Total meals rescued through your orders.',
                  style:
                      CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
                ),
                const SizedBox(height: 8),
                CnInlineLink(
                  label: 'View My Impact',
                  trailing: Symbols.arrow_forward,
                  color: CnColors.secondary,
                  onTap: () => context.push('/impact'),
                ),
              ],
            ),
          ),
        ],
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
