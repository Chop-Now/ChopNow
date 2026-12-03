import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/api/api_exception.dart';
import '../../core/models/impact_model.dart';
import '../../core/models/order_model.dart';
import '../../core/providers/impact_provider.dart';
import '../../core/providers/orders_provider.dart';
import '../../core/utils/impact_series.dart';
import '../../core/utils/order_display.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_button.dart';
import '../../ui/widgets/cn_image.dart';
import 'impact_kit.dart';

/// "Your impact over time" (Stitch flow 7): meals rescued per month (or per day
/// for the last week), the CO2e avoided so far, and the latest rescues.
///
/// Week and Year come from `GET /analytics/impact/series`; Month is the
/// server's 12 months. Without the series endpoint (an older server) Week is
/// worked out from the person's own orders and Year says it is not available.
class ImpactOverTimeScreen extends ConsumerStatefulWidget {
  const ImpactOverTimeScreen({super.key, this.clock = DateTime.now});

  final DateTime Function() clock;

  @override
  ConsumerState<ImpactOverTimeScreen> createState() =>
      _ImpactOverTimeScreenState();
}

class _ImpactOverTimeScreenState extends ConsumerState<ImpactOverTimeScreen> {
  ImpactRange _range = ImpactRange.month;

  @override
  Widget build(BuildContext context) {
    final impactAsync = ref.watch(impactProvider);
    final orders = ref.watch(ordersProvider).valueOrNull ?? const <Order>[];
    final now = widget.clock();

    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          const ImpactTopBar(title: 'Impact Over Time'),
          Expanded(
            child: impactAsync.when(
              loading: () => const Center(
                child: CircularProgressIndicator(color: CnColors.primary),
              ),
              error: (e, _) => ListView(
                padding: const EdgeInsets.all(CnSpace.margin),
                children: [
                  const SizedBox(height: 48),
                  const Icon(Symbols.cloud_off,
                      size: 48, color: CnColors.outline),
                  const SizedBox(height: 12),
                  Text('We could not load your impact',
                      textAlign: TextAlign.center,
                      style:
                          CnText.headlineMd.copyWith(color: CnColors.primary)),
                  const SizedBox(height: 8),
                  Text(ApiException.fromDioError(e).message,
                      textAlign: TextAlign.center,
                      style: CnText.bodyMd
                          .copyWith(color: CnColors.onSurfaceVariant)),
                  const SizedBox(height: 20),
                  CnButton.cta(
                    label: 'Try again',
                    onPressed: () => ref.invalidate(impactProvider),
                  ),
                ],
              ),
              data: (impact) => _body(impact, orders, now),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(Impact impact, List<Order> orders, DateTime now) {
    final ImpactSeries series;
    switch (_range) {
      case ImpactRange.month:
        series = monthSeries(impact);
      case ImpactRange.week:
        // The server buckets days in Kigali time; until it answers (or on an
        // older server) the person's own orders give the same week.
        series =
            ref.watch(impactSeriesProvider(ImpactRange.week)).valueOrNull ??
                weekSeries(orders, now);
      case ImpactRange.year:
        final async = ref.watch(impactSeriesProvider(ImpactRange.year));
        series = async.valueOrNull ??
            emptySeries(ImpactRange.year,
                caption: async.isLoading ? 'Loading...' : 'Not available yet');
    }
    final recent = recentRescues(orders);
    final loadingOrders = ref.watch(ordersProvider).isLoading;

    return RefreshIndicator(
      color: CnColors.primary,
      onRefresh: () async {
        ref.invalidate(impactProvider);
        ref.invalidate(ordersProvider);
        await ref.read(impactProvider.future);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
            CnSpace.margin - 4, 18, CnSpace.margin - 4, CnSpace.xl),
        children: [
          _Segments(
            range: _range,
            onChanged: (r) => setState(() => _range = r),
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 22),
            decoration: BoxDecoration(
              color: CnColors.primaryContainer,
              borderRadius: BorderRadius.circular(CnRadius.xl),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('CO2E EMISSIONS AVOIDED',
                    style: CnText.monoCustom(
                        size: 11,
                        line: 16,
                        tracking: 0.2,
                        color: CnColors.secondaryContainer)),
                const SizedBox(height: 6),
                Text('${oneDecimal(series.co2)} KG',
                    style: CnText.antonCustom(
                        size: 64, line: 66, color: CnColors.inverseOnSurface)),
                const SizedBox(height: 4),
                Text('Cumulative reduction',
                    style: CnText.bodyLg
                        .copyWith(color: CnColors.inverseOnSurface)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(CnRadius.xl),
              border: Border.all(color: CnColors.hairline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: Text('MEALS RESCUED',
                      style: CnText.antonCustom(
                          size: 30,
                          line: 32,
                          color: CnColors.primaryContainer)),
                ),
                Text(series.caption,
                    style: CnText.labelMd
                        .copyWith(color: CnColors.onSurfaceVariant)),
                const SizedBox(height: 14),
                ImpactBars(
                  bars: series.bars,
                  height: 230,
                  labelled: true,
                  semanticsLabel: '${series.title}. ${series.caption}',
                ),
              ],
            ),
          ),
          const SizedBox(height: 26),
          Semantics(
            header: true,
            child: Text('RECENT ORDERS',
                style: CnText.antonCustom(
                    size: 30, line: 32, color: CnColors.primaryContainer)),
          ),
          const SizedBox(height: 14),
          if (recent.isEmpty)
            ImpactCard(
              color: CnColors.surfaceContainerLow,
              child: Text(
                loadingOrders
                    ? 'Loading your orders...'
                    : 'Your rescues will show up here after your first completed order.',
                style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
              ),
            )
          else
            for (var i = 0; i < recent.length; i++) ...[
              if (i > 0) const SizedBox(height: 12),
              _RecentRescue(order: recent[i], now: now),
            ],
          const SizedBox(height: 22),
          Center(
            child: CnInlineLink(
              label: 'How we calculate these numbers',
              style: CnText.bodySemibold.copyWith(
                color: CnColors.primaryContainer,
                decoration: TextDecoration.underline,
              ),
              onTap: () => context.push('/impact/how-it-works'),
            ),
          ),
        ],
      ),
    );
  }
}

class _Segments extends StatelessWidget {
  const _Segments({required this.range, required this.onChanged});

  final ImpactRange range;
  final ValueChanged<ImpactRange> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget seg(String label, ImpactRange r) {
      final on = range == r;
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          label: label,
          excludeSemantics: true,
          onTap: () => onChanged(r),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onChanged(r),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              constraints: const BoxConstraints(minHeight: 52),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: on ? CnColors.primaryContainer : Colors.transparent,
                borderRadius: BorderRadius.circular(CnRadius.base),
              ),
              child: Text(label,
                  style: CnText.titleSm.copyWith(
                      color: on
                          ? CnColors.inverseOnSurface
                          : CnColors.primaryContainer)),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: CnColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(CnRadius.lg),
      ),
      child: Row(
        children: [
          seg('Week', ImpactRange.week),
          seg('Month', ImpactRange.month),
          seg('Year', ImpactRange.year),
        ],
      ),
    );
  }
}

class _RecentRescue extends StatelessWidget {
  const _RecentRescue({required this.order, required this.now});

  final Order order;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final photo = order.items.isEmpty ? null : order.items.first.photo;
    return Semantics(
      button: true,
      label: '${order.shopName}, ${order.itemsSummary}',
      excludeSemantics: true,
      onTap: () => context.push('/orders/${order.id}'),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => context.push('/orders/${order.id}'),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(CnRadius.xl),
            border: Border.all(color: CnColors.hairline),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(CnRadius.md),
                child: SizedBox(
                  width: 64,
                  height: 64,
                  child: photo == null || photo.isEmpty
                      ? const ColoredBox(
                          color: CnColors.surfaceContainerLow,
                          child: Icon(Symbols.shopping_bag,
                              color: CnColors.primaryContainer),
                        )
                      : CnImage(photo, fit: BoxFit.cover),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(order.shopName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: CnText.titleSm
                            .copyWith(color: CnColors.primaryContainer)),
                    Text(order.itemsSummary,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: CnText.bodyMd
                            .copyWith(color: CnColors.onSurfaceVariant)),
                    if ((order.handedOverAt ?? order.createdAt) != null)
                      Text(
                          whenLabel(
                              (order.handedOverAt ?? order.createdAt)!, now),
                          style: CnText.labelMd
                              .copyWith(color: CnColors.onSurfaceVariant)),
                    if (rescueChip(order) != null)
                      Text(rescueChip(order)!,
                          style: CnText.labelMd
                              .copyWith(color: CnColors.primaryContainer)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Symbols.chevron_right,
                  size: 24, color: CnColors.primaryContainer),
            ],
          ),
        ),
      ),
    );
  }
}
