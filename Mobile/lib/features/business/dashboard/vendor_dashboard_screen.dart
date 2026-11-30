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
import '../../../ui/widgets/cn_button.dart';
import '../../profile/account_kit.dart';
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
  ConsumerState<VendorDashboardScreen> createState() => _VendorDashboardScreenState();
}

class _VendorDashboardScreenState extends ConsumerState<VendorDashboardScreen> {
  bool _gated = false;

  /// An unverified shop goes to verification; a newly approved one sees "You
  /// are approved" once.
  void _gate(Business b) {
    if (_gated) return;
    final stage = stageOf(b);
    if (stage == VerificationStage.pending || stage == VerificationStage.needsAction) {
      _gated = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go('/business/pending-review');
      });
    } else if (stage == VerificationStage.details) {
      _gated = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go('/business/verify');
      });
    } else {
      approvalSeen(b.id).then((seen) {
        if (!seen && mounted) context.go('/business/approved');
      });
      _gated = true;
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
        loading: () => const Center(child: CircularProgressIndicator(color: CnColors.primaryContainer)),
        error: (_, __) => _Failed(onRetry: _refresh),
        data: (shop) {
          if (shop == null) return const _NoShop();
          _gate(shop);
          if (stageOf(shop) != VerificationStage.approved) {
            return const Center(child: CircularProgressIndicator(color: CnColors.primaryContainer));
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
    final store = storeState(shop.hours, now);
    final n = dashboardNumbers(
      orders: orders.valueOrNull ?? const [],
      listings: listings.valueOrNull ?? const [],
      now: now,
    );
    final attention = [
      for (final o in orders.valueOrNull ?? const <Map<String, dynamic>>[])
        if (_needsAttention(o)) o,
    ].take(3).toList();
    final area = shop.address?.split(',').first.trim();

    return Column(
      children: [
        _Header(shop: shop, area: area, unread: unread),
        Expanded(
          child: RefreshIndicator(
            color: CnColors.primaryContainer,
            onRefresh: onRefresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(CnSpace.margin, CnSpace.md, CnSpace.margin, CnSpace.xl),
              children: [
                _StoreStatus(state: store, onTap: () => showStoreHoursSheet(context, shop)),
                const SizedBox(height: CnSpace.md),
                _SalesCard(numbers: n, loading: orders.isLoading && !orders.hasValue),
                const SizedBox(height: CnSpace.md),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: _Stat(value: n.toPrepare, label: 'To prepare', hot: n.toPrepare > 0)),
                      const SizedBox(width: 10),
                      Expanded(child: _Stat(value: n.completedToday, label: 'Completed')),
                      const SizedBox(width: 10),
                      Expanded(child: _Stat(value: n.surplusLeft, label: 'Surplus left')),
                    ],
                  ),
                ),
                const AccountSectionLabel('Quick Actions'),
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
                          sub: store.open ? 'Open now' : 'Closed',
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
                      child: Text('Orders Needing Attention',
                          style: CnText.headlineMd.copyWith(color: CnColors.primary)),
                    ),
                    if (n.pendingOrders > 0)
                      Container(
                        margin: const EdgeInsets.only(right: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: CnColors.secondaryFixed,
                          borderRadius: BorderRadius.circular(CnRadius.full),
                        ),
                        child: Text('${n.pendingOrders} pending',
                            style: CnText.labelSm.copyWith(color: CnColors.onSecondaryContainer)),
                      ),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => context.go('/business/orders'),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 44),
                        child: Row(
                          children: [
                            Text('View all', style: CnText.labelMd.copyWith(color: CnColors.secondary)),
                            const Icon(Symbols.arrow_forward, size: 16, color: CnColors.secondary),
                          ],
                        ),
                      ),
                    ),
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
                        const Icon(Symbols.task_alt, size: 28, color: CnColors.primaryContainer),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text('All caught up. New orders will show up here.',
                              style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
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
                        onOpen: () => context.push('/business/orders/${o['_id'] ?? o['id']}'),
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
    return const ['pending', 'paid', 'confirmed', 'preparing', 'ready_for_pickup'].contains(s);
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.shop, required this.area, required this.unread});

  final Business shop;
  final String? area;
  final int unread;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: CnColors.surface.withValues(alpha: 0.95),
        boxShadow: const [BoxShadow(color: Color(0x0A000000), offset: Offset(0, 1), blurRadius: 8)],
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(CnSpace.margin, 8, CnSpace.margin - 8, 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(shop.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: CnText.headlineMd.copyWith(color: CnColors.primary)),
                    if (area != null && area!.isNotEmpty)
                      Row(
                        children: [
                          const Icon(Symbols.location_on, size: 14, color: CnColors.onSurfaceVariant),
                          const SizedBox(width: 2),
                          Flexible(
                            child: Text('$area, Kigali',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: CnText.labelMd.copyWith(
                                    color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              _HeaderIcon(
                icon: Symbols.notifications,
                label: 'Notifications',
                dot: unread > 0,
                onTap: () => context.push('/notifications'),
              ),
              Semantics(
                button: true,
                label: 'More',
                excludeSemantics: true,
                onTap: () => context.go('/business/more'),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => context.go('/business/more'),
                  child: const SizedBox(
                    width: 48,
                    height: 48,
                    child: Center(
                      child: DecoratedBox(
                        decoration: BoxDecoration(color: CnColors.primary, shape: BoxShape.circle),
                        child: SizedBox(
                          width: 34,
                          height: 34,
                          child: Icon(Symbols.person, size: 18, color: CnColors.onPrimary),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeaderIcon extends StatelessWidget {
  const _HeaderIcon({required this.icon, required this.label, required this.onTap, this.dot = false});

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool dot;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(
            width: 48,
            height: 48,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(icon, size: 26, color: CnColors.primary),
                if (dot)
                  Positioned(
                    top: 11,
                    right: 12,
                    child: Container(
                      width: 9,
                      height: 9,
                      decoration: const BoxDecoration(color: CnColors.orange, shape: BoxShape.circle),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
}

class _StoreStatus extends StatelessWidget {
  const _StoreStatus({required this.state, required this.onTap});

  final StoreState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final open = state.open;
    return Semantics(
      button: true,
      label: 'Store ${open ? 'open' : 'closed'}. Change hours',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AccountCard(
          color: open ? CnColors.primaryFixed.withValues(alpha: 0.55) : CnColors.surfaceContainer,
          shadow: const [],
          padding: const EdgeInsets.symmetric(horizontal: CnSpace.md, vertical: 12),
          child: Row(
            children: [
              _PulseDot(on: open),
              const SizedBox(width: 10),
              Expanded(
                child: Text(open ? 'Store Open • Accepting Orders' : 'Store Closed',
                    style: CnText.bodySemibold.copyWith(color: CnColors.primary)),
              ),
              if (state.detail != null) ...[
                const Icon(Symbols.schedule, size: 16, color: CnColors.onSurfaceVariant),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(state.detail!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A small dot that gently pulses while the store is open.
class _PulseDot extends StatefulWidget {
  const _PulseDot({required this.on});

  final bool on;

  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.of(context).disableAnimations;
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = (widget.on && !reduce) ? _c.value : 0.0;
        return Container(
          width: 20,
          height: 20,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: (widget.on ? CnColors.primaryContainer : CnColors.outline).withValues(alpha: 0.15 + 0.2 * t),
            shape: BoxShape.circle,
          ),
          child: Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: widget.on ? CnColors.primaryContainer : CnColors.outline,
              shape: BoxShape.circle,
            ),
          ),
        );
      },
    );
  }
}

class _SalesCard extends StatelessWidget {
  const _SalesCard({required this.numbers, required this.loading});

  final DashboardNumbers numbers;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final max = numbers.bars.fold<num>(0, (a, b) => b.amount > a ? b.amount : a);
    return AccountCard(
      color: CnColors.forest,
      radius: CnRadius.lg,
      padding: const EdgeInsets.all(CnSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("TODAY'S SALES", style: CnText.labelSm.copyWith(color: CnColors.sunnyYellow)),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(
                child: Text(loading ? '...' : groupedNumber(numbers.salesToday),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: CnText.displayLg.copyWith(color: CnColors.onPrimary)),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('RWF', style: CnText.labelLg.copyWith(color: CnColors.onPrimaryContainer)),
              ),
            ],
          ),
          const SizedBox(height: CnSpace.md),
          if (numbers.bars.isEmpty)
            Text('No sales yet today. Your first order will show here.',
                style: CnText.bodyMd.copyWith(color: CnColors.onPrimaryContainer))
          else
            SizedBox(
              height: 84,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final b in numbers.bars)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TweenAnimationBuilder<double>(
                              tween: Tween(begin: 0, end: max == 0 ? 0 : (b.amount / max).toDouble()),
                              duration: const Duration(milliseconds: 600),
                              curve: Curves.easeOutCubic,
                              builder: (context, v, _) => Container(
                                height: 4 + 46 * v,
                                decoration: BoxDecoration(
                                  color: b.amount == max ? CnColors.sunnyYellow : CnColors.onPrimaryContainer,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(b.label,
                                maxLines: 1,
                                style: CnText.labelSm.copyWith(
                                    color: CnColors.onPrimaryContainer, fontWeight: FontWeight.w500)),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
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
  Widget build(BuildContext context) => AccountCard(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        color: hot ? CnColors.secondaryFixed.withValues(alpha: 0.6) : CnColors.surfaceContainerLowest,
        child: Column(
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: value.toDouble()),
              duration: const Duration(milliseconds: 500),
              builder: (context, v, _) => Text('${v.round()}',
                  style: CnText.displayMd.copyWith(color: CnColors.primary)),
            ),
            const SizedBox(height: 2),
            Text(label,
                textAlign: TextAlign.center,
                style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w500)),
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
          child: AccountCard(
            color: dark ? CnColors.forest : CnColors.surfaceContainerLowest,
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: dark ? CnColors.sunnyYellow : CnColors.primaryFixed,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 22, color: dark ? CnColors.primary : CnColors.primaryContainer),
                ),
                const SizedBox(height: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: CnText.titleSm.copyWith(color: dark ? CnColors.onPrimary : CnColors.primary)),
                    Text(sub,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CnText.labelMd.copyWith(
                            color: dark ? CnColors.onPrimaryContainer : CnColors.onSurfaceVariant,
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

  String _kg(num v) => v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) => AccountCard(
        color: CnColors.surfaceContainerLow,
        padding: const EdgeInsets.all(CnSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Symbols.eco, size: 20, color: CnColors.primaryContainer),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('Shop Sustainability Impact',
                      style: CnText.titleSm.copyWith(color: CnColors.primary)),
                ),
                Text('This Month', style: CnText.labelMd.copyWith(color: CnColors.secondary)),
              ],
            ),
            const SizedBox(height: 12),
            _ImpactRow(
              icon: Symbols.compost,
              value: groupedNumber(numbers.mealsMonth),
              label: 'Meals Rescued',
              note: 'Prevented waste from $shopName',
            ),
            const Divider(height: 24),
            _ImpactRow(
              icon: Symbols.scale,
              value: '${_kg(numbers.kgMonth)} kg',
              label: 'Food saved',
              note: 'Diverted from Kigali landfills',
            ),
            const Divider(height: 24),
            _ImpactRow(
              icon: Symbols.cloud_off,
              value: '${_kg(numbers.co2eMonth)} kg',
              label: 'CO2e avoided',
              note: 'CO2e emissions avoided',
            ),
          ],
        ),
      );
}

class _ImpactRow extends StatelessWidget {
  const _ImpactRow({required this.icon, required this.value, required this.label, required this.note});

  final IconData icon;
  final String value;
  final String label;
  final String note;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(color: CnColors.primaryFixed, shape: BoxShape.circle),
            child: Icon(icon, size: 20, color: CnColors.primaryContainer),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Flexible(
                      child: Text(value, style: CnText.headlineMd.copyWith(color: CnColors.primary)),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(label,
                          style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant)),
                    ),
                  ],
                ),
                Text(note,
                    style: CnText.labelSm.copyWith(
                        color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
              ],
            ),
          ),
        ],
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
            Expanded(child: Text(text, style: CnText.bodyMd.copyWith(color: CnColors.onErrorContainer))),
            CnButton.text(label: 'Try again', expand: false, onPressed: onRetry),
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
          Center(child: CnButton.filled(label: 'Try again', expand: false, onPressed: onRetry)),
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
          const Icon(Symbols.storefront, size: 56, color: CnColors.primaryContainer),
          const SizedBox(height: 16),
          Text('ADD YOUR SHOP TO START SELLING',
              textAlign: TextAlign.center,
              style: CnText.headlineLg.copyWith(color: CnColors.primary)),
          const SizedBox(height: 24),
          CnButton.filled(label: 'Add my shop', onPressed: () => context.push('/business/create')),
        ],
      );
}
