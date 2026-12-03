import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/providers/auth_provider.dart';
import '../../../core/providers/rider_provider.dart';
import '../../../core/providers/vendor_provider.dart' show vendorPayoutsProvider;
import '../../../core/utils/order_helpers.dart' show Json;
import '../../../core/utils/rider_delivery.dart';
import '../../../core/utils/vendor_dashboard.dart' show groupedNumber;
import '../../../core/utils/vendor_payouts.dart';
import '../../../ui/cn_tokens.dart';
import '../../../ui/widgets/cn_button.dart';
import '../../business/payouts/payout_sheets.dart' show showRequestPayoutSheet;
import '../../business/widgets/vendor_kit.dart' show VendorLoadFailed;
import '../../profile/account_kit.dart';
import '../rider_kit.dart';

/// Stitch flow 10B: Earnings. The week by day, what can be paid out, the
/// deliveries behind it and past payouts.
class RiderEarningsScreen extends ConsumerStatefulWidget {
  const RiderEarningsScreen({super.key, this.clock = DateTime.now});

  final DateTime Function() clock;

  @override
  ConsumerState<RiderEarningsScreen> createState() => _RiderEarningsState();
}

class _RiderEarningsState extends ConsumerState<RiderEarningsScreen> {
  int? _picked;

  Future<void> _refresh() async {
    ref.invalidate(riderEarningsProvider);
    ref.invalidate(vendorPayoutsProvider);
    ref.invalidate(riderDeliveriesProvider);
    await ref.read(riderEarningsProvider.future);
  }

  PayoutDestination? _destination() {
    final u = ref.read(currentUserProvider);
    final phone = '${u?.riderDetails?['phone'] ?? u?.phone ?? ''}'.trim();
    if (phone.isEmpty) return null;
    return PayoutDestination(method: 'mobile', title: 'Mobile Money', detail: phone, phone: phone);
  }

  Future<void> _request(PayoutSummary s) async {
    final dest = _destination();
    if (dest == null) return;
    final ok = await showRequestPayoutSheet(context, summary: s, destination: dest, clock: widget.clock);
    if (ok == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Payout requested. We will let you know when it is paid.'),
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = widget.clock();
    ref.watch(currentUserProvider);
    final earnings = ref.watch(riderEarningsProvider);
    final payouts = ref.watch(vendorPayoutsProvider);
    final mine = ref.watch(riderDeliveriesProvider).valueOrNull ?? const <Json>[];
    final done = [for (final d in mine) if (statusOfDelivery(d) == 'delivered') d].take(10).toList();

    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          const RiderTopBar(title: 'Earnings'),
          Expanded(
            child: earnings.when(
              loading: () => const Center(child: CircularProgressIndicator(color: CnColors.primaryContainer)),
              error: (_, __) => VendorLoadFailed(what: 'your earnings', onRetry: () => ref.invalidate(riderEarningsProvider)),
              data: (e) {
                final bars = weekBars(e.daily, now);
                final peak = bars.fold<num>(0, (a, b) => b.amount > a ? b.amount : a);
                final summary = payouts.valueOrNull;
                final dest = _destination();
                final problem = summary == null ? null : payoutProblem(summary, summary.available, now, hasDestination: dest != null);
                final can = summary != null && dest != null && summary.available > 0 && (summary.nextRequestAt == null || !summary.nextRequestAt!.isAfter(now));
                return RefreshIndicator(
                  color: CnColors.primaryContainer,
                  onRefresh: _refresh,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(CnSpace.margin, CnSpace.md, CnSpace.margin, CnSpace.xl),
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text('WEEKLY EARNINGS', style: CnText.displayMd.copyWith(color: CnColors.primary))),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(color: CnColors.surfaceContainer, borderRadius: BorderRadius.circular(CnRadius.full)),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              const Icon(Symbols.calendar_today, size: 14, color: CnColors.onSurfaceVariant),
                              const SizedBox(width: 4),
                              Text(weekRangeLabel(now), style: CnText.labelSm.copyWith(color: CnColors.onSurfaceVariant)),
                            ]),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      AccountCard(
                        color: CnColors.forest,
                        radius: CnRadius.lg,
                        padding: const EdgeInsets.all(CnSpace.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              const Icon(Symbols.account_balance_wallet, size: 18, color: CnColors.sunnyYellow),
                              const SizedBox(width: 8),
                              Text('Available for Payout', style: CnText.labelMd.copyWith(color: CnColors.sunnyYellow)),
                            ]),
                            const SizedBox(height: 6),
                            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                              Flexible(child: Text(groupedNumber(summary?.available ?? 0), maxLines: 1, overflow: TextOverflow.ellipsis, style: CnText.displayLg.copyWith(color: CnColors.onPrimary))),
                              const SizedBox(width: 8),
                              Padding(padding: const EdgeInsets.only(bottom: 6), child: Text('RWF', style: CnText.labelLg.copyWith(color: CnColors.onPrimaryContainer))),
                            ]),
                            const SizedBox(height: 6),
                            Text('This week ${rwf(e.week)} • Today ${rwf(e.today)}', style: CnText.labelMd.copyWith(color: CnColors.onPrimaryContainer, fontWeight: FontWeight.w400)),
                          ],
                        ),
                      ),
                      const SizedBox(height: CnSpace.md),
                      Text('Daily Breakdown', style: CnText.headlineMd.copyWith(color: CnColors.primary)),
                      const SizedBox(height: 8),
                      AccountCard(
                        padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_picked == null ? 'Tap a bar for the amount' : '${rwf(bars[_picked!].amount)} on ${const ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'][_picked!]}',
                                style: CnText.labelMd.copyWith(color: _picked == null ? CnColors.onSurfaceVariant : CnColors.primary)),
                            const SizedBox(height: 10),
                            SizedBox(
                              height: 150,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  for (final (i, b) in bars.indexed)
                                    Expanded(
                                      child: Semantics(
                                        button: true,
                                        label: '${b.letter}, ${rwf(b.amount)}',
                                        excludeSemantics: true,
                                        onTap: () => setState(() => _picked = i),
                                        child: GestureDetector(
                                          behavior: HitTestBehavior.opaque,
                                          onTap: () {
                                            HapticFeedback.selectionClick();
                                            setState(() => _picked = _picked == i ? null : i);
                                          },
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(horizontal: 4),
                                            child: Column(
                                              mainAxisAlignment: MainAxisAlignment.end,
                                              children: [
                                                Text(compactMoney(b.amount), maxLines: 1, style: CnText.labelSm.copyWith(fontSize: 10, color: CnColors.onSurfaceVariant)),
                                                const SizedBox(height: 4),
                                                TweenAnimationBuilder<double>(
                                                  key: ValueKey('$i-${b.amount}'),
                                                  tween: Tween(begin: 0, end: peak == 0 ? 0 : (b.amount / peak).toDouble()),
                                                  duration: Duration(milliseconds: 450 + 50 * i),
                                                  curve: Curves.easeOutCubic,
                                                  builder: (context, v, _) => Container(
                                                    height: 4 + 90 * v,
                                                    decoration: BoxDecoration(
                                                      color: _picked == i ? CnColors.sunnyYellow : (b.today ? CnColors.primaryContainer : CnColors.primaryFixedDim),
                                                      borderRadius: BorderRadius.circular(8),
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(height: 6),
                                                Text(b.letter, style: CnText.labelSm.copyWith(color: b.today ? CnColors.primary : CnColors.onSurfaceVariant)),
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
                      ),
                      const SizedBox(height: CnSpace.md),
                      AccountCard(
                        padding: const EdgeInsets.all(CnSpace.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              const Icon(Symbols.bolt, size: 20, color: CnColors.primaryContainer),
                              const SizedBox(width: 8),
                              Text('Request payout', style: CnText.titleSm.copyWith(color: CnColors.primary)),
                            ]),
                            const SizedBox(height: 8),
                            Row(children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: const BoxDecoration(color: CnColors.primaryFixed, shape: BoxShape.circle),
                                child: const Icon(Symbols.smartphone, size: 20, color: CnColors.primaryContainer),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text('Mobile Money', style: CnText.bodySemibold.copyWith(color: CnColors.primary)),
                                  Text(dest?.detail ?? 'Add a phone number to your profile first', style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                                ]),
                              ),
                            ]),
                            const SizedBox(height: 10),
                            CnButton.cta(label: 'Request payout', trailing: Symbols.arrow_forward, onPressed: can ? () => _request(summary) : null),
                            if (!can && problem != null) ...[
                              const SizedBox(height: 8),
                              Text(problem, style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: CnSpace.md),
                      Text('Completed deliveries', style: CnText.headlineMd.copyWith(color: CnColors.primary)),
                      const SizedBox(height: 8),
                      if (done.isEmpty)
                        AccountCard(color: CnColors.surfaceContainerLow, child: Text('Completed deliveries appear here.', style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)))
                      else
                        for (final d in done)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: AccountCard(
                              padding: const EdgeInsets.all(14),
                              child: Row(children: [
                                const Icon(Symbols.shopping_bag, size: 22, color: CnColors.primaryContainer),
                                const SizedBox(width: 12),
                                Expanded(child: Text(routeLabel(d), maxLines: 2, overflow: TextOverflow.ellipsis, style: CnText.bodySemibold.copyWith(color: CnColors.primary))),
                                const SizedBox(width: 8),
                                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                                  Text('+${groupedNumber(feeOf(d))} RWF', style: CnText.bodySemibold.copyWith(color: CnColors.primary)),
                                  Text('Paid', style: CnText.labelSm.copyWith(color: CnColors.primaryContainer)),
                                ]),
                              ]),
                            ),
                          ),
                      const SizedBox(height: CnSpace.md),
                      Text('Payout history', style: CnText.headlineMd.copyWith(color: CnColors.primary)),
                      const SizedBox(height: 8),
                      if (summary == null || summary.payouts.isEmpty)
                        AccountCard(color: CnColors.surfaceContainerLow, child: Text('No payouts yet. Once you request one it will show here.', style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)))
                      else
                        for (final p in summary.payouts)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: AccountCard(
                              padding: const EdgeInsets.all(14),
                              child: Row(children: [
                                Icon(Symbols.sync_alt, size: 22, color: payoutTone('${p['status']}') == PayoutTone.trouble ? CnColors.error : CnColors.primaryContainer),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(payoutTitle(p), style: CnText.bodySemibold.copyWith(color: CnColors.primary)),
                                    Text(payoutWhen(p) == null ? '' : payoutDate(payoutWhen(p)!), style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                                  ]),
                                ),
                                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                                  Text(rwf(p['amount'] is num ? p['amount'] as num : 0), style: CnText.bodySemibold.copyWith(color: CnColors.primary)),
                                  Text(payoutStatusWord('${p['status']}'), style: CnText.labelSm.copyWith(color: payoutTone('${p['status']}') == PayoutTone.trouble ? CnColors.error : CnColors.primaryContainer)),
                                ]),
                              ]),
                            ),
                          ),
                      const SizedBox(height: CnSpace.md),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          const Icon(Symbols.support_agent, size: 20, color: CnColors.onSurfaceVariant),
                          const SizedBox(width: 8),
                          Text('Payout query? ', style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
                          CnButton.text(label: 'Contact', expand: false, onPressed: () => context.push('/contact')),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
