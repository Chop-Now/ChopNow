import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_endpoints.dart';
import '../../../core/utils/vendor_analytics.dart';
import '../../../core/utils/vendor_dashboard.dart' show groupedNumber;
import '../../../ui/cn_tokens.dart';
import '../../profile/account_kit.dart';
import '../verification/verification_kit.dart' show myShopProvider;
import '../widgets/vendor_kit.dart';

/// The shop's sales for a range, from the server.
final vendorSalesProvider = FutureProvider.family<SalesSeries, SalesRange>((ref, range) async {
  final res = await ApiClient.instance.get(AppEndpoints.businessSalesSeries, queryParameters: {'range': range.key});
  return SalesSeries.fromJson(res.data);
});

/// Stitch flow 9C: Analytics. Total sales, completed orders, meals rescued and
/// a bar chart of sales over the week, month or year.
class VendorAnalyticsScreen extends ConsumerStatefulWidget {
  const VendorAnalyticsScreen({super.key, this.initial = SalesRange.month});

  final SalesRange initial;

  @override
  ConsumerState<VendorAnalyticsScreen> createState() => _VendorAnalyticsScreenState();
}

class _VendorAnalyticsScreenState extends ConsumerState<VendorAnalyticsScreen> {
  late SalesRange _range = widget.initial;

  Future<void> _refresh() async {
    ref.invalidate(vendorSalesProvider(_range));
    await ref.read(vendorSalesProvider(_range).future);
  }

  @override
  Widget build(BuildContext context) {
    final shop = ref.watch(myShopProvider).valueOrNull;
    final async = ref.watch(vendorSalesProvider(_range));
    final area = shop?.address?.split(',').first.trim();

    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          const AccountTopBar(title: 'Analytics', fallback: '/business/more'),
          Expanded(
            child: RefreshIndicator(
              color: CnColors.primaryContainer,
              onRefresh: _refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(CnSpace.margin, CnSpace.md, CnSpace.margin, CnSpace.xl),
                children: [
                  AccountCard(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: const BoxDecoration(color: CnColors.primaryFixed, shape: BoxShape.circle),
                          child: const Icon(Symbols.storefront, size: 22, color: CnColors.primaryContainer),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(shop?.name ?? 'Your shop',
                                  maxLines: 2, overflow: TextOverflow.ellipsis, style: CnText.titleSm.copyWith(color: CnColors.primary)),
                              Row(
                                children: [
                                  const Icon(Symbols.location_on, size: 14, color: CnColors.onSurfaceVariant),
                                  const SizedBox(width: 2),
                                  Flexible(
                                    child: Text(
                                      [if (area != null && area.isNotEmpty) area, 'Kigali'].join(' • '),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                          decoration:
                              BoxDecoration(color: CnColors.primaryFixed, borderRadius: BorderRadius.circular(CnRadius.full)),
                          child: Text('Live Shop', style: CnText.labelSm.copyWith(color: CnColors.onPrimaryFixedVariant)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: CnSpace.md),
                  _RangePicker(
                    value: _range,
                    onChanged: (r) {
                      HapticFeedback.selectionClick();
                      setState(() => _range = r);
                    },
                  ),
                  const SizedBox(height: CnSpace.md),
                  async.when(
                    loading: () => const Padding(
                      padding: EdgeInsets.symmetric(vertical: 80),
                      child: Center(child: CircularProgressIndicator(color: CnColors.primaryContainer)),
                    ),
                    error: (_, __) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: SizedBox(
                        height: 320,
                        child: VendorLoadFailed(what: 'your analytics', onRetry: () => ref.invalidate(vendorSalesProvider(_range))),
                      ),
                    ),
                    data: (s) => _Content(series: s, range: _range),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RangePicker extends StatelessWidget {
  const _RangePicker({required this.value, required this.onChanged});

  final SalesRange value;
  final ValueChanged<SalesRange> onChanged;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: CnColors.surfaceContainer, borderRadius: BorderRadius.circular(CnRadius.full)),
        child: Row(
          children: [
            for (final r in SalesRange.values)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: r == value,
                  label: r.label,
                  excludeSemantics: true,
                  onTap: () => onChanged(r),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onChanged(r),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOut,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: r == value ? CnColors.forest : Colors.transparent,
                        borderRadius: BorderRadius.circular(CnRadius.full),
                      ),
                      child: Text(r.label,
                          style: CnText.labelLg.copyWith(color: r == value ? CnColors.onPrimary : CnColors.primary)),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
}

class _Content extends StatelessWidget {
  const _Content({required this.series, required this.range});

  final SalesSeries series;
  final SalesRange range;

  @override
  Widget build(BuildContext context) {
    final best = series.best;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AccountCard(
          color: CnColors.forest,
          radius: CnRadius.lg,
          padding: const EdgeInsets.all(CnSpace.md),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(color: CnColors.sunnyYellow, shape: BoxShape.circle),
                child: const Icon(Symbols.payments, size: 22, color: CnColors.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Total Sales', style: CnText.labelMd.copyWith(color: CnColors.onPrimaryContainer)),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Flexible(
                          child: TweenAnimationBuilder<double>(
                            key: ValueKey('${range.key}-${series.totalSales}'),
                            tween: Tween(begin: 0, end: series.totalSales.toDouble()),
                            duration: const Duration(milliseconds: 700),
                            curve: Curves.easeOutCubic,
                            builder: (context, v, _) => Text(groupedNumber(v),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: CnText.displayMd.copyWith(color: CnColors.onPrimary)),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text('RWF', style: CnText.labelLg.copyWith(color: CnColors.onPrimaryContainer)),
                        ),
                      ],
                    ),
                  ],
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
                child: _Stat(
                  icon: Symbols.receipt_long,
                  label: 'Completed Orders',
                  value: groupedNumber(series.completedOrders),
                  unit: series.completedOrders == 1 ? 'order' : 'orders',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _Stat(
                  icon: Symbols.eco,
                  label: 'Meals Rescued',
                  value: groupedNumber(series.mealsRescued),
                  unit: series.mealsRescued == 1 ? 'meal' : 'meals',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: CnSpace.lg),
        Text('Performance Overview', style: CnText.headlineMd.copyWith(color: CnColors.primary)),
        Text('Sales volume over time', style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
        const SizedBox(height: 10),
        _Chart(series: series, range: range),
        const SizedBox(height: 12),
        if (series.hasSales)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: CnColors.secondaryFixed.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(CnRadius.base),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Symbols.insights, size: 22, color: CnColors.primaryContainer),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    [
                      if (best != null) 'Your best ${range.unit} was ${best.label}, with ${groupedNumber(best.sales)} RWF.',
                      if (series.averageOrder != null) 'An order brings in about ${groupedNumber(series.averageOrder!)} RWF.',
                    ].join(' '),
                    style: CnText.bodyMd.copyWith(color: CnColors.onSurface),
                  ),
                ),
              ],
            ),
          )
        else
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: CnColors.surfaceContainerLow, borderRadius: BorderRadius.circular(CnRadius.base)),
            child: Row(
              children: [
                const Icon(Symbols.hourglass_empty, size: 22, color: CnColors.outline),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('No completed orders in ${range.phrase} yet. They appear here once customers collect their food.',
                      style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
                ),
              ],
            ),
          ),
        const SizedBox(height: 8),
        Text('Sales are what you receive for completed orders, not including delivery fees.',
            style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.label, required this.value, required this.unit});

  final IconData icon;
  final String label;
  final String value;
  final String unit;

  @override
  Widget build(BuildContext context) => AccountCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 22, color: CnColors.primaryContainer),
            const SizedBox(height: 8),
            Text(label, style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant)),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Flexible(
                  child: Text(value,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: CnText.displayMd.copyWith(color: CnColors.primary)),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(unit,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant)),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
}

/// Bars for each period. Tap a bar to read its exact amount.
class _Chart extends StatefulWidget {
  const _Chart({required this.series, required this.range});

  final SalesSeries series;
  final SalesRange range;

  @override
  State<_Chart> createState() => _ChartState();
}

class _ChartState extends State<_Chart> {
  int? _picked;

  @override
  void didUpdateWidget(covariant _Chart old) {
    super.didUpdateWidget(old);
    if (old.range != widget.range) _picked = null;
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.series;
    final peak = s.peak;
    final picked = _picked != null && _picked! < s.buckets.length ? s.buckets[_picked!] : null;
    // Twelve bars need a smaller label.
    final tight = s.buckets.length > 8;
    return AccountCard(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Symbols.bar_chart, size: 20, color: CnColors.primaryContainer),
              const SizedBox(width: 6),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: Text(
                    picked == null ? 'Tap a bar for the details' : '${picked.label}: ${bucketSummary(picked)}',
                    key: ValueKey(picked?.label),
                    style: CnText.labelMd.copyWith(color: picked == null ? CnColors.onSurfaceVariant : CnColors.primary),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 190,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final (i, b) in s.buckets.indexed)
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: _picked == i,
                      label: '${b.label}, ${bucketSummary(b)}',
                      excludeSemantics: true,
                      onTap: () => setState(() => _picked = i),
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _picked = _picked == i ? null : i);
                        },
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: tight ? 2 : 6),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Text(compactRwf(b.sales),
                                  maxLines: 1,
                                  style: CnText.labelSm.copyWith(
                                      fontSize: tight ? 9 : null,
                                      color: _picked == i ? CnColors.primary : CnColors.onSurfaceVariant,
                                      fontWeight: FontWeight.w500)),
                              const SizedBox(height: 4),
                              TweenAnimationBuilder<double>(
                                key: ValueKey('${widget.range.key}-$i-${b.sales}'),
                                tween: Tween(begin: 0, end: peak == 0 ? 0 : (b.sales / peak).toDouble()),
                                duration: Duration(milliseconds: 500 + 60 * i),
                                curve: Curves.easeOutCubic,
                                builder: (context, v, _) => Container(
                                  height: 4 + 110 * v,
                                  decoration: BoxDecoration(
                                    color: _picked == i
                                        ? CnColors.sunnyYellow
                                        : (b.sales == peak && peak > 0 ? CnColors.primaryContainer : CnColors.primaryFixedDim),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(b.label,
                                  maxLines: 1,
                                  style: CnText.labelSm.copyWith(
                                      fontSize: tight ? 9 : null, color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w500)),
                            ],
                          ),
                        ),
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
