import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/providers/vendor_provider.dart';
import '../../../core/utils/vendor_dashboard.dart' show groupedNumber;
import '../../../core/utils/vendor_payouts.dart';
import '../../../ui/cn_tokens.dart';
import '../../../ui/widgets/cn_button.dart';
import '../../profile/account_kit.dart';
import '../verification/verification_kit.dart' show myShopProvider;
import '../widgets/vendor_kit.dart';
import 'payout_sheets.dart';

/// Stitch flow 9C: Payouts. What the shop has earned, what it can take out, how
/// it gets paid, and every payout request so far.
class VendorPayoutsScreen extends ConsumerStatefulWidget {
  const VendorPayoutsScreen({super.key, this.clock = DateTime.now});

  final DateTime Function() clock;

  @override
  ConsumerState<VendorPayoutsScreen> createState() => _VendorPayoutsScreenState();
}

class _VendorPayoutsScreenState extends ConsumerState<VendorPayoutsScreen> {
  bool _statementBusy = false;

  Future<void> _refresh() async {
    ref.invalidate(vendorPayoutsProvider);
    ref.invalidate(myShopProvider);
    await ref.read(vendorPayoutsProvider.future);
  }

  void _say(String text, {bool error = false}) {
    final m = ScaffoldMessenger.of(context);
    m.hideCurrentSnackBar();
    m.showSnackBar(SnackBar(
      content: Text(text),
      behavior: SnackBarBehavior.floating,
      backgroundColor: error ? CnColors.error : CnColors.primaryContainer,
    ));
  }

  Future<void> _statement() async {
    setState(() => _statementBusy = true);
    try {
      final entries = await fetchLedger();
      final shop = ref.read(myShopProvider).valueOrNull;
      if (entries.isEmpty) {
        _say('Nothing to put in a statement yet.');
        return;
      }
      await ref.read(statementSharerProvider)(
        statementCsv(entries, shopName: shop?.name ?? ''),
        'ChopNow payout statement',
      );
    } catch (_) {
      if (mounted) _say("We couldn't prepare your statement. Please try again.", error: true);
    } finally {
      if (mounted) setState(() => _statementBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(vendorPayoutsProvider);
    final shop = ref.watch(myShopProvider).valueOrNull;
    final now = widget.clock();
    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          const VendorTopBar(
            title: 'Payouts',
            subtitle: 'Manage your surplus food revenue and MoMo disbursements',
          ),
          Expanded(
            child: async.when(
              loading: () => const Center(child: CircularProgressIndicator(color: CnColors.primaryContainer)),
              error: (_, __) => VendorLoadFailed(what: 'your payouts', onRetry: () => ref.invalidate(vendorPayoutsProvider)),
              data: (s) {
                final dest = destinationOf(shop?.payoutInfo);
                final problem = payoutProblem(s, s.available, now, hasDestination: dest != null);
                // Only the rule that stops a request matters on the button; a
                // too-small balance is explained by the sheet.
                return RefreshIndicator(
                  color: CnColors.primaryContainer,
                  onRefresh: _refresh,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(CnSpace.margin, CnSpace.md, CnSpace.margin, CnSpace.xl),
                    children: [
                      _BalanceCard(
                        summary: s,
                        now: now,
                        problem: problem,
                        onRequest: (dest == null || shop == null)
                            ? null
                            : () async {
                                final ok = await showRequestPayoutSheet(context, summary: s, destination: dest, clock: widget.clock);
                                if (ok == true && mounted) _say('Payout requested. We will let you know when it is paid.');
                              },
                      ),
                      const SizedBox(height: CnSpace.md),
                      _Rules(summary: s),
                      const SizedBox(height: CnSpace.md),
                      _DestinationCard(
                        destination: dest,
                        onChange: shop == null
                            ? null
                            : () async {
                                final ok = await showPayoutMethodSheet(context, shop);
                                if (ok == true && mounted) _say('Payout details updated');
                              },
                      ),
                      const SizedBox(height: CnSpace.lg),
                      Row(
                        children: [
                          Flexible(
                            child: Text('Disbursement History', style: CnText.headlineMd.copyWith(color: CnColors.primary)),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration:
                                BoxDecoration(color: CnColors.surfaceContainer, borderRadius: BorderRadius.circular(CnRadius.full)),
                            child: Text('${s.payouts.length}', style: CnText.labelSm.copyWith(color: CnColors.onSurfaceVariant)),
                          ),
                        ],
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: CnButton.text(
                          label: 'Download statement',
                          leading: Symbols.download,
                          expand: false,
                          onPressed: _statementBusy ? null : _statement,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (s.payouts.isEmpty)
                        AccountCard(
                          color: CnColors.surfaceContainerLow,
                          child: Row(
                            children: [
                              const Icon(Symbols.receipt_long, size: 28, color: CnColors.outline),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text('No payouts yet. Once you request one it will show here.',
                                    style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
                              ),
                            ],
                          ),
                        )
                      else
                        for (final p in s.payouts)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _PayoutRow(payout: p),
                          ),
                      const SizedBox(height: CnSpace.md),
                      const VendorFooterCard(text: 'Your earnings are paid to you. ChopNow never holds your money longer than the hold period.'),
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

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({required this.summary, required this.now, required this.problem, required this.onRequest});

  final PayoutSummary summary;
  final DateTime now;
  final String? problem;
  final VoidCallback? onRequest;

  @override
  Widget build(BuildContext context) {
    final s = summary;
    final can = onRequest != null && s.available > 0 && (s.nextRequestAt == null || !s.nextRequestAt!.isAfter(now));
    return AccountCard(
      color: CnColors.forest,
      radius: CnRadius.lg,
      padding: const EdgeInsets.all(CnSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('AVAILABLE FOR PAYOUT', style: CnText.labelSm.copyWith(color: CnColors.sunnyYellow)),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(
                child: Text(groupedNumber(s.available),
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
          const SizedBox(height: 6),
          Wrap(
            spacing: 14,
            runSpacing: 4,
            children: [
              Text('Pending: ${rwf(s.pending)}', style: CnText.labelMd.copyWith(color: CnColors.onPrimaryContainer)),
              if (s.held > 0) Text('On hold: ${rwf(s.held)}', style: CnText.labelMd.copyWith(color: CnColors.onPrimaryContainer)),
            ],
          ),
          const SizedBox(height: CnSpace.md),
          CnButton.cta(
            label: 'Request payout',
            leading: Symbols.payments,
            onPressed: can ? onRequest : null,
          ),
          if (!can && problem != null) ...[
            const SizedBox(height: 8),
            Text(problem!, style: CnText.labelMd.copyWith(color: CnColors.onPrimaryContainer, fontWeight: FontWeight.w400)),
          ],
        ],
      ),
    );
  }
}

class _Rules extends StatelessWidget {
  const _Rules({required this.summary});

  final PayoutSummary summary;

  @override
  Widget build(BuildContext context) {
    final s = summary;
    final parts = <String>[
      if (s.minimum > 0) 'Minimum payout ${rwf(s.minimum)}',
      if (s.intervalDays > 0) 'one request every ${s.intervalDays} day${s.intervalDays == 1 ? '' : 's'}',
      if (s.holdDays > 0) 'money is held ${s.holdDays} day${s.holdDays == 1 ? '' : 's'} after an order completes',
    ];
    final next = s.releases.isEmpty ? null : s.releases.first;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: CnColors.secondaryFixed.withValues(alpha: 0.5), borderRadius: BorderRadius.circular(CnRadius.base)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Symbols.event_repeat, size: 22, color: CnColors.primaryContainer),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  parts.isEmpty ? 'Request a payout whenever you have money available.' : '${parts.join(', ')}.',
                  style: CnText.labelMd.copyWith(color: CnColors.onSurface, fontWeight: FontWeight.w400),
                ),
                if (next != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('Next release: ${rwf(next.amount)} on ${payoutDate(next.availableAt)}.',
                        style: CnText.labelMd.copyWith(color: CnColors.onSurface, fontWeight: FontWeight.w400)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DestinationCard extends StatelessWidget {
  const _DestinationCard({required this.destination, required this.onChange});

  final PayoutDestination? destination;
  final VoidCallback? onChange;

  @override
  Widget build(BuildContext context) {
    final d = destination;
    return AccountCard(
      padding: const EdgeInsets.all(CnSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(color: CnColors.primaryFixed, shape: BoxShape.circle),
                child: Icon(d?.method == 'bank' ? Symbols.account_balance : Symbols.smartphone,
                    size: 22, color: CnColors.primaryContainer),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Default Payout Destination', style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant)),
                    Text(d?.title ?? 'Not set up yet', style: CnText.titleSm.copyWith(color: CnColors.primary)),
                    if (d != null)
                      Text(d.detail,
                          style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                  ],
                ),
              ),
              if (d != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(color: CnColors.primaryFixed, borderRadius: BorderRadius.circular(CnRadius.full)),
                  child: Text('Active', style: CnText.labelSm.copyWith(color: CnColors.onPrimaryFixedVariant)),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Semantics(
            button: true,
            label: d == null ? 'Add payout method' : 'Change method',
            excludeSemantics: true,
            onTap: onChange,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onChange,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(d == null ? 'Add payout method' : 'Change method',
                          style: CnText.bodySemibold.copyWith(color: CnColors.secondary)),
                    ),
                    const Icon(Symbols.chevron_right, size: 22, color: CnColors.secondary),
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

class _PayoutRow extends StatelessWidget {
  const _PayoutRow({required this.payout});

  final Map<String, dynamic> payout;

  @override
  Widget build(BuildContext context) {
    final status = '${payout['status']}';
    final tone = payoutTone(status);
    final when = payoutWhen(payout);
    final amount = payout['amount'] is num ? payout['amount'] as num : 0;
    final (icon, color, bg) = switch (tone) {
      PayoutTone.paid => (Symbols.check_circle, CnColors.primaryContainer, CnColors.primaryFixed),
      PayoutTone.trouble => (Symbols.error, CnColors.error, CnColors.errorContainer),
      PayoutTone.waiting => (Symbols.schedule, CnColors.secondary, CnColors.secondaryFixed),
    };
    final reason = '${payout['failureReason'] ?? ''}'.trim();
    return AccountCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
            child: Icon(icon, size: 20, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(payoutTitle(payout), style: CnText.bodySemibold.copyWith(color: CnColors.primary)),
                Text(when == null ? '' : payoutDate(when),
                    style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                if (tone == PayoutTone.trouble && reason.isNotEmpty)
                  Text(reason, style: CnText.labelMd.copyWith(color: CnColors.error, fontWeight: FontWeight.w400)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(rwf(amount), style: CnText.bodySemibold.copyWith(color: CnColors.primary)),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(CnRadius.full)),
                child: Text(payoutStatusWord(status), style: CnText.labelSm.copyWith(color: color)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
