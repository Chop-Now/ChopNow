import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_endpoints.dart';
import '../../../core/utils/order_display.dart' show dayLabel;
import '../../../core/utils/vendor_reports.dart';
import '../../../ui/cn_tokens.dart';
import '../../../ui/widgets/cn_top_bar.dart';
import '../widgets/vendor_kit.dart';

/// Every complaint customers filed against the signed-in shop, newest first,
/// open ones on top.
final vendorReportsProvider = FutureProvider<List<VendorReport>>((ref) async {
  final res = await ApiClient.instance.get(AppEndpoints.disputesBusiness);
  final d = res.data;
  final list = d is Map && d['disputes'] is List
      ? d['disputes'] as List
      : (d is List ? d : const []);
  return sortedReports([
    for (final e in list)
      if (e is Map) Map<String, dynamic>.from(e),
  ]);
});

/// "Customer reports": what each customer reported, who and which order, how
/// ChopNow settled it, and exactly what (if anything) it cost the shop.
class VendorReportsScreen extends ConsumerStatefulWidget {
  const VendorReportsScreen({super.key, this.clock = DateTime.now});

  final DateTime Function() clock;

  @override
  ConsumerState<VendorReportsScreen> createState() =>
      _VendorReportsScreenState();
}

class _VendorReportsScreenState extends ConsumerState<VendorReportsScreen> {
  Future<void> _refresh() async {
    ref.invalidate(vendorReportsProvider);
    await ref.read(vendorReportsProvider.future);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(vendorReportsProvider);
    final now = widget.clock();
    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          CnTopBar(
            caption: 'Customer reports',
            onBack: () =>
                context.canPop() ? context.pop() : context.go('/business/more'),
          ),
          Expanded(
            child: async.when(
              loading: () => const Center(
                  child: CircularProgressIndicator(
                      color: CnColors.primaryContainer)),
              error: (_, __) => VendorLoadFailed(
                  what: 'your customer reports',
                  onRetry: () => ref.invalidate(vendorReportsProvider)),
              data: (reports) => RefreshIndicator(
                color: CnColors.primaryContainer,
                onRefresh: _refresh,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(
                      CnSpace.margin, CnSpace.md, CnSpace.margin, CnSpace.xl),
                  children: [
                    Text(
                      'When a customer reports a problem you see it here, with the order and the customer, and you also get an email. Nothing is taken from you until the ChopNow team has decided.',
                      style: CnText.bodyMd
                          .copyWith(color: CnColors.onSurfaceVariant),
                    ),
                    const SizedBox(height: 16),
                    if (reports.isEmpty)
                      const _Empty()
                    else
                      for (final r in reports)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _ReportCard(
                              key: ValueKey(r.id), report: r, now: now),
                        ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: CnColors.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(CnRadius.xl),
          border: Border.all(color: CnColors.outlineVariant),
        ),
        child: Column(
          children: [
            const Icon(Symbols.check_circle,
                size: 36, color: CnColors.primaryContainer),
            const SizedBox(height: 8),
            Text('No customer reports',
                style: CnText.titleSm.copyWith(color: CnColors.onSurface)),
            const SizedBox(height: 4),
            Text('Nobody has reported a problem with your shop.',
                textAlign: TextAlign.center,
                style:
                    CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
          ],
        ),
      );
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({super.key, required this.report, required this.now});

  final VendorReport report;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final r = report;
    final taken =
        r.outcome == ReportOutcome.refundVendor && r.vendorDeduction > 0;
    final when = r.createdAt == null ? '' : dayLabel(r.createdAt!, now);
    return Semantics(
      container: true,
      label:
          'Report about order ${r.orderNumber} from ${r.customer}. ${r.decision}. ${r.shopCost}',
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: CnColors.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(CnRadius.xl),
          border: Border.all(
              color: taken ? CnColors.error : CnColors.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    r.orderNumber.isEmpty ? 'Order' : 'Order #${r.orderNumber}',
                    style: CnText.titleSm.copyWith(color: CnColors.onSurface),
                  ),
                ),
                const SizedBox(width: 8),
                _StatusPill(resolved: r.resolved),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              [
                r.customer,
                if (when.isNotEmpty) when,
                if (r.reference.isNotEmpty) r.reference,
              ].join(' · '),
              style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            Text(r.title,
                style: CnText.bodySemibold.copyWith(color: CnColors.onSurface)),
            if (r.description.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text('“${r.description}”',
                  style:
                      CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
            ],
            if (r.photos > 0) ...[
              const SizedBox(height: 4),
              Text('${r.photos} ${r.photos == 1 ? 'photo' : 'photos'} attached',
                  style: CnText.labelMd
                      .copyWith(color: CnColors.onSurfaceVariant)),
            ],
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: taken
                    ? CnColors.errorContainer
                    : CnColors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(CnRadius.lg),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(r.decision,
                      style: CnText.bodySemibold
                          .copyWith(color: CnColors.onSurface)),
                  const SizedBox(height: 4),
                  Text(r.shopCost,
                      style: CnText.bodyMd.copyWith(
                          color: taken ? CnColors.error : CnColors.onSurface,
                          fontWeight:
                              taken ? FontWeight.w700 : FontWeight.w400)),
                  if (r.comment.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text('Reason from ChopNow',
                        style: CnText.labelSm
                            .copyWith(color: CnColors.onSurfaceVariant)),
                    const SizedBox(height: 2),
                    Text(r.comment,
                        style:
                            CnText.bodyMd.copyWith(color: CnColors.onSurface)),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.resolved});

  final bool resolved;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: resolved ? CnColors.primaryFixed : CnColors.sunnyYellow,
          borderRadius: BorderRadius.circular(CnRadius.full),
        ),
        child: Text(resolved ? 'Resolved' : 'Under review',
            style: CnText.labelMd.copyWith(color: CnColors.forest)),
      );
}
