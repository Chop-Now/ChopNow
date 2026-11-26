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
        series = ref.watch(impactSeriesProvider(ImpactRange.week)).valueOrNull ??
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
            CnSpace.margin, 12, CnSpace.margin, CnSpace.xl),
        children: [
          Text('Your impact over time',
              style: CnText.displayMd.copyWith(color: CnColors.onSurface)),
          const SizedBox(height: 4),
          Text(
            'Track your personal environmental savings and food rescued across Kigali.',
            style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          _Segments(
            range: _range,
            onChanged: (r) => setState(() => _range = r),
          ),
          const SizedBox(height: 16),
          ImpactCard(
            color: CnColors.surfaceContainerLowest,
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(series.title,
                    style: CnText.bodySemibold
                        .copyWith(color: CnColors.onSurface)),
                Text(series.caption,
                    style: CnText.labelSm.copyWith(
                        color: CnColors.onSurfaceVariant,
                        fontWeight: FontWeight.w500)),
                const SizedBox(height: 16),
                ImpactBars(
                  bars: series.bars,
                  height: 196,
                  labelled: true,
                  semanticsLabel: '${series.title}. ${series.caption}',
                ),
                const SizedBox(height: 16),
                const Divider(height: 1, color: CnColors.surfaceContainerHigh),
                const SizedBox(height: 16),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('CO2e Emissions Avoided',
                            style: CnText.bodySemibold
                                .copyWith(color: CnColors.onSurface)),
                        Text('Cumulative reduction',
                            style: CnText.labelSm.copyWith(
                                color: CnColors.onSurfaceVariant,
                                fontWeight: FontWeight.w500)),
                      ],
                    ),
                    Text('${oneDecimal(series.co2)} kg',
                        style: CnText.headlineMd
                            .copyWith(color: CnColors.primary)),
                  ],
                ),
                const SizedBox(height: 12),
                ImpactSparkline(values: series.cumulativeCo2),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: Text('Recent orders',
                    style:
                        CnText.headlineMd.copyWith(color: CnColors.onSurface)),
              ),
              if (recent.isNotEmpty)
                Text('Latest ${recent.length}',
                    style: CnText.labelSm.copyWith(
                        color: CnColors.onSurfaceVariant,
                        fontWeight: FontWeight.w500)),
            ],
          ),
          const SizedBox(height: 12),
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
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerLeft,
            child: CnInlineLink(
              label: 'How we calculate these numbers',
              trailing: Symbols.arrow_forward,
              color: CnColors.primary,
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
              constraints: const BoxConstraints(minHeight: 44),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: on ? CnColors.primary : Colors.transparent,
                borderRadius: BorderRadius.circular(CnRadius.full),
                boxShadow: on ? CnShadow.sm : null,
              ),
              child: Text(label,
                  style: CnText.labelMd.copyWith(
                      color: on
                          ? CnColors.secondaryContainer
                          : CnColors.onSurfaceVariant)),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: CnColors.surfaceContainer,
        borderRadius: BorderRadius.circular(CnRadius.full),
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
    final area = order.shopArea;
    final when = order.handedOverAt ?? order.createdAt;
    final chip = rescueChip(order);
    return Semantics(
      button: true,
      label: '${order.shopName}, ${order.itemsSummary}',
      excludeSemantics: true,
      onTap: () => context.push('/orders/${order.id}'),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => context.push('/orders/${order.id}'),
        child: ImpactCard(
          color: CnColors.surfaceContainerLowest,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          children: [
                            Text(order.shopName,
                                style: CnText.bodySemibold
                                    .copyWith(color: CnColors.onSurface)),
                            if (area != null)
                              Text('• $area',
                                  style: CnText.labelSm.copyWith(
                                      color: CnColors.onSurfaceVariant,
                                      fontWeight: FontWeight.w500)),
                          ],
                        ),
                        Text(order.itemsSummary,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: CnText.bodyMd
                                .copyWith(color: CnColors.onSurfaceVariant)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 28,
                    height: 28,
                    decoration: const BoxDecoration(
                      color: CnColors.primaryFixed,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Symbols.check,
                        size: 16, color: CnColors.primary),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (when != null)
                    Text(whenLabel(when, now),
                        style: CnText.labelSm.copyWith(
                            color: CnColors.onSurfaceVariant,
                            fontWeight: FontWeight.w500)),
                  if (chip != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 2),
                      decoration: BoxDecoration(
                        color: CnColors.surfaceContainer,
                        borderRadius: BorderRadius.circular(CnRadius.full),
                      ),
                      child: Text(chip,
                          style:
                              CnText.labelSm.copyWith(color: CnColors.primary)),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
