import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/models/business_model.dart';
import '../../../core/providers/business_provider.dart';
import '../../../core/providers/notifications_provider.dart';
import '../../../core/providers/vendor_provider.dart';
import '../../../core/utils/vendor_dashboard.dart';
import '../../../core/utils/vendor_verification.dart';
import '../../../ui/cn_tokens.dart';
import '../../../ui/widgets/cn_header_panel.dart';
import '../../../ui/widgets/cn_button.dart';
import '../../profile/account_kit.dart';
import '../../system/system_flows.dart' show maybeShowNotificationPrimer;
import '../verification/verification_kit.dart';
import '../verification/verification_state.dart';
import '../widgets/vendor_order_actions.dart';
import '../listings/listings_screen.dart' show startNewListing;
import '../widgets/vendor_order_card.dart';
import 'store_hours_sheet.dart';

/// Stitch flow 9B: the vendor home. Today's sales, what needs doing, quick
/// actions, the orders waiting on the shop, and this month's impact.
///
/// The numbers are worked out from the shop's orders and listings
/// ([dashboardNumbers]); the order list is the newest 100.
class VendorDashboardScreen extends ConsumerStatefulWidget {
  const VendorDashboardScreen({super.key, this.clock = DateTime.now});

  final DateTime Function() clock;

  @override
  ConsumerState<VendorDashboardScreen> createState() =>
      _VendorDashboardScreenState();
}

class _VendorDashboardScreenState extends ConsumerState<VendorDashboardScreen> {
  // The stage this screen last acted on. A change (the admin rescinds or approves the
  // shop while the app is open) is acted on again; the same stage is not.
  VerificationStage? _gatedFor;

  /// An unverified shop goes to verification; a newly approved one sees "You
  /// are approved" once.
  void _gate(Business b) {
    final stage = stageOf(b);
    if (_gatedFor == stage) return;
    _gatedFor = stage;
    if (stage == VerificationStage.pending ||
        stage == VerificationStage.needsAction) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go('/business/pending-review');
      });
    } else if (stage == VerificationStage.details) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go('/business/verify');
      });
    } else {
      approvalSeen(b.id).then((seen) {
        if (!mounted) return;
        if (!seen) {
          context.go('/business/approved');
        } else {
          // A shop needs push for new orders, so ask once here too (it was
          // only ever asked on the customer home).
          maybeShowNotificationPrimer(context, ref);
        }
      });
    }
  }

  Future<void> _refresh() async {
    ref.invalidate(myBusinessesProvider);
    ref.invalidate(vendorOrdersProvider);
    ref.invalidate(vendorListingsProvider);
    await ref.read(myBusinessesProvider.future);
  }

  @override
  Widget build(BuildContext context) {
    final shopAsync = ref.watch(myShopProvider);
    return Scaffold(
      backgroundColor: CnColors.surface,
      body: shopAsync.when(
        loading: () => const Center(
            child: CircularProgressIndicator(color: CnColors.primaryContainer)),
        error: (_, __) => _Failed(onRetry: _refresh),
        data: (shop) {
          if (shop == null) return const _NoShop();
          _gate(shop);
          if (stageOf(shop) != VerificationStage.approved) {
            return const Center(
                child: CircularProgressIndicator(
                    color: CnColors.primaryContainer));
          }
          return _Home(shop: shop, now: widget.clock(), onRefresh: _refresh);
        },
      ),
    );
  }
}

class _Home extends ConsumerWidget {
  const _Home({required this.shop, required this.now, required this.onRefresh});

  final Business shop;
  final DateTime now;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(vendorOrderFeedProvider);
    final orders = ref.watch(vendorOrdersProvider);
    final listings = ref.watch(vendorListingsProvider);
    final unread = ref.watch(unreadCountProvider).valueOrNull ?? 0;
    final store =
        storeState(shop.hours, now, acceptingOrders: shop.acceptingOrders);
    final n = dashboardNumbers(
      orders: orders.valueOrNull ?? const [],
      listings: listings.valueOrNull ?? const [],
      now: now,
    );
    final attention = [
      for (final o in orders.valueOrNull ?? const <Map<String, dynamic>>[])
        if (_needsAttention(o)) o,
    ].take(3).toList();

    return Column(
      children: [
        _Header(
          shop: shop,
          unread: unread,
          store: store,
          onStore: () => showStoreHoursSheet(context, shop),
        ),
        Expanded(
          child: RefreshIndicator(
            color: CnColors.primaryContainer,
            onRefresh: onRefresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                  CnSpace.margin - 4, 20, CnSpace.margin - 4, CnSpace.xl),
              children: [
                _SalesCard(
                    numbers: n, loading: orders.isLoading && !orders.hasValue),
                const SizedBox(height: CnSpace.md),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                          child: _Stat(
                              value: n.toPrepare,
                              label: 'To prepare',
                              hot: n.toPrepare > 0)),
                      const SizedBox(width: 10),
                      Expanded(
                          child: _Stat(
                              value: n.completedToday, label: 'Completed')),
                      const SizedBox(width: 10),
                      Expanded(
                          child: _Stat(
                              value: n.surplusLeft, label: 'Surplus left')),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Semantics(
                  header: true,
                  child: Text('QUICK ACTIONS',
                      style: CnText.antonCustom(
                          size: 28,
                          line: 30,
                          color: CnColors.primaryContainer)),
                ),
                const SizedBox(height: 10),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _QuickAction(
                          icon: Symbols.add,
                          title: 'New listing',
                          sub: 'Add surplus',
                          dark: true,
                          onTap: () => startNewListing(context, ref),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _QuickAction(
                          icon: Symbols.qr_code_scanner,
                          title: 'Scan code',
                          sub: 'Verify order',
                          onTap: () => context.push('/business/orders/verify'),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _QuickAction(
                          icon: Symbols.shopping_bag,
                          title: 'Orders',
                          sub: '${n.activeOrders} active',
                          onTap: () => context.go('/business/orders'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _QuickAction(
                          icon: Symbols.storefront,
                          title: 'Store Controls',
                          sub: store.short,
                          onTap: () => showStoreHoursSheet(context, shop),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: CnSpace.md),
                Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text('ORDERS NEEDING ATTENTION',
                            style: CnText.antonCustom(
                                size: 28,
                                line: 30,
                                color: CnColors.primaryContainer)),
                      ),
                    ),
                    if (n.pendingOrders > 0)
                      Container(
                        margin: const EdgeInsets.only(right: 8),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: CnColors.secondaryFixed,
                          borderRadius: BorderRadius.circular(CnRadius.full),
                        ),
                        child: Text('${n.pendingOrders} pending',
                            style: CnText.labelSm.copyWith(
                                color: CnColors.onSecondaryContainer)),
                      ),
                    Semantics(
                        button: true,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => context.go('/business/orders'),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 44),
                            child: Row(
                              children: [
                                Text('View all',
                                    style: CnText.bodySemibold.copyWith(
                                        color: CnColors.primaryContainer,
                                        decoration: TextDecoration.underline)),
                              ],
                            ),
                          ),
                        )),
                  ],
                ),
                const SizedBox(height: 8),
                if (orders.hasError && !orders.hasValue)
                  _InlineRetry(
                    text: "We couldn't load your orders",
                    onRetry: () => ref.invalidate(vendorOrdersProvider),
                  )
                else if (attention.isEmpty)
                  AccountCard(
                    color: CnColors.surfaceContainerLow,
                    child: Row(
                      children: [
                        const Icon(Symbols.task_alt,
                            size: 28, color: CnColors.primaryContainer),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                              'All caught up. New orders will show up here.',
                              style: CnText.bodyMd
                                  .copyWith(color: CnColors.onSurfaceVariant)),
                        ),
                      ],
                    ),
                  )
                else
                  for (final o in attention)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: VendorOrderCard(
                        order: o,
                        now: now,
                        showSecondary: false,
                        onAction: (a) => runVendorAction(context, ref, o, a),
                        onOpen: () => context
                            .push('/business/orders/${o['_id'] ?? o['id']}'),
                      ),
                    ),
                const SizedBox(height: CnSpace.sm),
                _Impact(numbers: n, shopName: shop.name),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// New orders, and orders in progress, oldest need first.
  static bool _needsAttention(Map<String, dynamic> o) {
    final s = '${o['status']}';
    return const [
      'pending',
      'paid',
      'confirmed',
      'preparing',
      'ready_for_pickup'
    ].contains(s);
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.shop,
    required this.unread,
    required this.store,
    required this.onStore,
  });

  final Business shop;
  final int unread;
  final StoreState store;
  final VoidCallback onStore;

  @override
  Widget build(BuildContext context) {
    return CnHeaderPanel(
      logoLeading: true,
      rings: false,
      trailing: [
        CnHeaderCircle(
          icon: Symbols.notifications,
          label: 'Notifications',
          badge: unread,
          onTap: () => context.push('/notifications'),
        ),
      ],
      headline: shop.name,
      headlineSize: 34,
      bottom: Semantics(
        button: true,
        label: '${store.headline}. Change store controls',
        excludeSemantics: true,
        onTap: onStore,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onStore,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: store.open
                        ? CnColors.secondaryContainer
                        : (store.paused
                            ? CnColors.tertiaryFixedDim
                            : CnColors.outline),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    store.headline,
                    style: CnText.bodySemibold
                        .copyWith(color: CnColors.secondaryContainer),
                  ),
                ),
                if (store.detail != null) ...[
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(store.detail!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CnText.labelMd
                            .copyWith(color: CnColors.inverseOnSurface)),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      bottomPadding: 12,
    );
  }
}

class _SalesCard extends StatelessWidget {
  const _SalesCard({required this.numbers, required this.loading});

  final DashboardNumbers numbers;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 18),
      decoration: BoxDecoration(
        color: CnColors.secondaryContainer,
        borderRadius: BorderRadius.circular(CnRadius.xl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('SALES TODAY',
              style: CnText.monoCustom(
                  size: 11,
                  line: 16,
                  tracking: 0.2,
                  color: CnColors.primaryContainer)),
          const SizedBox(height: 2),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                      loading ? '...' : groupedNumber(numbers.salesToday),
                      maxLines: 1,
                      style: CnText.antonCustom(
                          size: 54,
                          line: 58,
                          color: CnColors.primaryContainer)),
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('RWF',
                    style: CnText.antonCustom(
                        size: 24, line: 28, color: CnColors.primaryContainer)),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            numbers.bars.isEmpty
                ? 'No sales yet today. Your first order will show here.'
                : 'Kigali time',
            style: CnText.bodyMd.copyWith(color: CnColors.primaryContainer),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, this.hot = false});

  final int value;
  final String label;
  final bool hot;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(CnRadius.lg),
          border: Border.all(color: CnColors.hairline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: value.toDouble()),
              duration: const Duration(milliseconds: 500),
              builder: (context, v, _) => FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text('${v.round()}',
                    style: CnText.antonCustom(
                        size: 36, line: 38, color: CnColors.primaryContainer)),
              ),
            ),
            const SizedBox(height: 2),
            Text(label,
                style:
                    CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
          ],
        ),
      );
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.title,
    required this.sub,
    required this.onTap,
    this.dark = false,
  });

  final IconData icon;
  final String title;
  final String sub;
  final VoidCallback onTap;
  final bool dark;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: '$title, $sub',
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(CnRadius.lg),
              border: Border.all(color: CnColors.hairline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: const BoxDecoration(
                    color: CnColors.secondaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 22, color: CnColors.primaryContainer),
                ),
                const SizedBox(height: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: CnText.titleSm
                            .copyWith(color: CnColors.primaryContainer)),
                    Text(sub,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CnText.labelMd.copyWith(
                            color: CnColors.onSurfaceVariant,
                            fontWeight: FontWeight.w400)),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
}

class _Impact extends StatelessWidget {
  const _Impact({required this.numbers, required this.shopName});

  final DashboardNumbers numbers;
  final String shopName;

  String _kg(num v) =>
      v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: CnColors.primaryContainer,
          borderRadius: BorderRadius.circular(CnRadius.xl),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('SHOP SUSTAINABILITY IMPACT · THIS MONTH',
                style: CnText.monoCustom(
                    size: 11,
                    line: 16,
                    tracking: 0.2,
                    color: CnColors.secondaryContainer)),
            const SizedBox(height: 4),
            Semantics(
              label: 'Meals Rescued ${groupedNumber(numbers.mealsMonth)}',
              child: Text(
                  '${groupedNumber(numbers.mealsMonth)} ${numbers.mealsMonth == 1 ? 'MEAL' : 'MEALS'} RESCUED',
                  style: CnText.antonCustom(
                      size: 34, line: 36, color: CnColors.inverseOnSurface)),
            ),
            const SizedBox(height: 6),
            Text(
              '${_kg(numbers.kgMonth)} kg food saved · ${_kg(numbers.co2eMonth)} kg CO2e avoided',
              style: CnText.bodyMd.copyWith(color: CnColors.inverseOnSurface),
            ),
          ],
        ),
      );
}

class _InlineRetry extends StatelessWidget {
  const _InlineRetry({required this.text, required this.onRetry});

  final String text;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => AccountCard(
        color: CnColors.errorContainer.withValues(alpha: 0.4),
        child: Row(
          children: [
            Expanded(
                child: Text(text,
                    style: CnText.bodyMd
                        .copyWith(color: CnColors.onErrorContainer))),
            CnButton.text(
                label: 'Try again', expand: false, onPressed: onRetry),
          ],
        ),
      );
}

class _Failed extends StatelessWidget {
  const _Failed({required this.onRetry});

  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(CnSpace.margin),
        children: [
          const SizedBox(height: 120),
          Text("We couldn't load your shop",
              textAlign: TextAlign.center,
              style: CnText.headlineMd.copyWith(color: CnColors.primary)),
          const SizedBox(height: 8),
          Text('Check your connection and try again.',
              textAlign: TextAlign.center,
              style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
          const SizedBox(height: 24),
          Center(
              child: CnButton.filled(
                  label: 'Try again', expand: false, onPressed: onRetry)),
        ],
      );
}

class _NoShop extends StatelessWidget {
  const _NoShop();

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(CnSpace.margin),
        children: [
          const SizedBox(height: 100),
          const Icon(Symbols.storefront,
              size: 56, color: CnColors.primaryContainer),
          const SizedBox(height: 16),
          Text('ADD YOUR SHOP TO START SELLING',
              textAlign: TextAlign.center,
              style: CnText.headlineLg.copyWith(color: CnColors.primary)),
          const SizedBox(height: 24),
          CnButton.filled(
              label: 'Add my shop',
              onPressed: () => context.push('/business/create')),
        ],
      );
}
