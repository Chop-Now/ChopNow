import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_endpoints.dart';
import '../../../core/utils/vendor_analytics.dart';
import '../../../core/utils/vendor_dashboard.dart' show groupedNumber;
import '../../../ui/cn_tokens.dart';
import '../../../ui/widgets/cn_top_bar.dart';
import '../widgets/vendor_kit.dart' show VendorLoadFailed;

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
    final async = ref.watch(vendorSalesProvider(_range));

    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          CnTopBar(
            caption: 'Analytics',
            onBack: () => context.canPop() ? context.pop() : context.go('/business/more'),
          ),
          Expanded(
            child: RefreshIndicator(
              color: CnColors.primaryContainer,
              onRefresh: _refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(CnSpace.margin, CnSpace.md, CnSpace.margin, CnSpace.xl),
                children: [
                  Semantics(
                    header: true,
                    child: Text('ANALYTICS', style: CnText.antonCustom(size: 62, line: 64, color: CnColors.primary)),
                  ),
                  const SizedBox(height: 12),
                  _RangePicker(
                    value: _range,
                    onChanged: (r) {
                      HapticFeedback.selectionClick();
                      setState(() => _range = r);
                    },
                  ),
                  const SizedBox(height: 14),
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
        decoration: BoxDecoration(
          color: CnColors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(CnRadius.xl),
          border: Border.all(color: CnColors.outlineVariant),
        ),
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
                        borderRadius: BorderRadius.circular(CnRadius.lg),
                      ),
                      child: Text(r.label,
                          style: CnText.bodySemibold.copyWith(color: r == value ? CnColors.onPrimary : CnColors.primary)),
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
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _Stat(
                    value: compactRwf(series.totalSales).toUpperCase(),
                    label: 'Total Sales',
                    caption: 'Sales (RWF)',
                    spoken: '${groupedNumber(series.totalSales)} RWF',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _Stat(
                    value: groupedNumber(series.completedOrders),
                    label: 'Completed Orders',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _Stat(
                    value: groupedNumber(series.mealsRescued),
                    label: 'Meals Rescued',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _Chart(series: series, range: range),
        ],
      );
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, this.spoken, this.caption});

  final String value;
  final String label;

  /// What is printed under the figure when it differs from [label] (for
  /// instance to show the unit). A screen reader still hears [label].
  final String? caption;

  /// The exact figure for a screen reader when [value] is shortened.
  final String? spoken;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        label: '$label: ${spoken ?? value}',
        excludeSemantics: true,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          decoration: BoxDecoration(
            color: CnColors.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(CnRadius.lg),
            border: Border.all(color: CnColors.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(value, maxLines: 1, style: CnText.antonCustom(size: 36, line: 40, color: CnColors.primary)),
              ),
              Text(caption ?? label, style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
            ],
          ),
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
    // Only one bar is the best one, even when several tie.
    final peakAt = peak > 0 ? s.buckets.indexWhere((b) => b.sales == peak) : -1;
    // Twelve bars need a smaller label.
    final tight = s.buckets.length > 8;
    final hint = !s.hasSales
        ? 'No completed orders in ${widget.range.phrase} yet. They appear here once customers collect their food.'
        : picked == null
            ? 'Tap a bar for the details. Sales exclude delivery fees.'
            : '${picked.label}: ${bucketSummary(picked)}';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: CnColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(CnRadius.xl),
        border: Border.all(color: CnColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text('PERFORMANCE OVERVIEW', style: CnText.antonCustom(size: 28, line: 32, color: CnColors.primary)),
          ),
          const SizedBox(height: 6),
          Text('Sales over time (RWF)', style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
          const SizedBox(height: 18),
          SizedBox(
            height: 230,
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
                          padding: EdgeInsets.symmetric(horizontal: tight ? 2 : 4),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Flexible(
                                child: TweenAnimationBuilder<double>(
                                  key: ValueKey('${widget.range.key}-$i-${b.sales}'),
                                  tween: Tween(begin: 0, end: peak == 0 ? 0 : (b.sales / peak).toDouble()),
                                  duration: Duration(milliseconds: 500 + 60 * i),
                                  curve: Curves.easeOutCubic,
                                  builder: (context, v, _) => Align(
                                    alignment: Alignment.bottomCenter,
                                    child: FractionallySizedBox(
                                      heightFactor: v.clamp(0.02, 1.0),
                                      widthFactor: 1,
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          color: (picked != null ? _picked == i : (i == peakAt))
                                              ? CnColors.sunnyYellow
                                              : CnColors.primaryContainer,
                                          borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(b.label,
                                  maxLines: 1,
                                  style: CnText.bodyMd.copyWith(
                                      fontSize: tight ? 10 : null, color: CnColors.onSurfaceVariant)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: CnColors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(CnRadius.lg),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Symbols.help, size: 24, color: CnColors.primaryContainer),
                const SizedBox(width: 14),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: Text(hint,
                        key: ValueKey(hint),
                        style: CnText.bodyLg.copyWith(color: CnColors.primary)),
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
