import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/providers/vendor_provider.dart';
import '../../../core/utils/vendor_dashboard.dart' show groupedNumber;
import '../../../core/utils/vendor_payouts.dart';
import '../../../ui/cn_tokens.dart';
import '../../../ui/widgets/cn_button.dart';
import '../verification/verification_kit.dart' show myShopProvider;
import '../widgets/vendor_kit.dart' show VendorLoadFailed, VendorTopBar;
import 'payout_sheets.dart';

/// Stitch flow 9C: Payouts. What the shop has earned, what it can take out, how
/// it gets paid, and every payout request so far.
class VendorPayoutsScreen extends ConsumerStatefulWidget {
  const VendorPayoutsScreen({super.key, this.clock = DateTime.now});

  final DateTime Function() clock;

  @override
  ConsumerState<VendorPayoutsScreen> createState() =>
      _VendorPayoutsScreenState();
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
      if (mounted) {
        _say("We couldn't prepare your statement. Please try again.",
            error: true);
      }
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
          const VendorTopBar(title: 'Payouts', bell: false),
          Expanded(
            child: async.when(
              loading: () => const Center(
                  child: CircularProgressIndicator(
                      color: CnColors.primaryContainer)),
              error: (_, __) => VendorLoadFailed(
                  what: 'your payouts',
                  onRetry: () => ref.invalidate(vendorPayoutsProvider)),
              data: (s) {
                final dest = destinationOf(shop?.payoutInfo);
                final problem = payoutProblem(s, s.available, now,
                    hasDestination: dest != null);
                // Only the rule that stops a request matters on the button; a
                // too-small balance is explained by the sheet.
                return RefreshIndicator(
                  color: CnColors.primaryContainer,
                  onRefresh: _refresh,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(
                        CnSpace.margin, CnSpace.md, CnSpace.margin, CnSpace.xl),
                    children: [
                      _BalanceCard(
                        summary: s,
                        now: now,
                        problem: problem,
                        onRequest: (dest == null || shop == null)
                            ? null
                            : () async {
                                final ok = await showRequestPayoutSheet(context,
                                    summary: s,
                                    destination: dest,
                                    clock: widget.clock);
                                if (ok == true && mounted) {
                                  _say(
                                      'Payout requested. We will let you know when it is paid.');
                                }
                              },
                      ),
                      const SizedBox(height: 12),
                      _Rules(summary: s),
                      const SizedBox(height: 12),
                      _DestinationCard(
                        destination: dest,
                        onChange: shop == null
                            ? null
                            : () async {
                                final ok =
                                    await showPayoutMethodSheet(context, shop);
                                if (ok == true && mounted) {
                                  _say('Payout details updated');
                                }
                              },
                      ),
                      const SizedBox(height: 12),
                      _HistoryCard(payouts: s.payouts),
                      const SizedBox(height: 12),
                      CnButton.filled(
                        label: 'Download statement',
                        background: CnColors.surfaceContainerLow,
                        foreground: CnColors.primary,
                        border: CnColors.outlineVariant,
                        shadow: const [],
                        loading: _statementBusy,
                        onPressed: _statementBusy ? null : _statement,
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

class _BalanceCard extends StatelessWidget {
  const _BalanceCard(
      {required this.summary,
      required this.now,
      required this.problem,
      required this.onRequest});

  final PayoutSummary summary;
  final DateTime now;
  final String? problem;
  final VoidCallback? onRequest;

  @override
  Widget build(BuildContext context) {
    final s = summary;
    final can = onRequest != null &&
        s.available > 0 &&
        (s.nextRequestAt == null || !s.nextRequestAt!.isAfter(now));
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: CnColors.secondaryContainer,
        borderRadius: BorderRadius.circular(CnRadius.xl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('AVAILABLE FOR PAYOUT',
              style: CnText.monoCustom(
                  size: 11,
                  line: 16,
                  tracking: 0.24,
                  color: CnColors.primaryContainer)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text('RWF ${groupedNumber(s.available)}',
                maxLines: 1,
                style: CnText.antonCustom(
                    size: 56, line: 60, color: CnColors.primaryContainer)),
          ),
          if (s.pending > 0 || s.held > 0) ...[
            const SizedBox(height: 4),
            Wrap(
              spacing: 14,
              runSpacing: 2,
              children: [
                Text('Pending: ${rwf(s.pending)}',
                    style: CnText.labelMd.copyWith(
                        color: CnColors.primaryContainer,
                        fontWeight: FontWeight.w400)),
                if (s.held > 0)
                  Text('On hold: ${rwf(s.held)}',
                      style: CnText.labelMd.copyWith(
                          color: CnColors.primaryContainer,
                          fontWeight: FontWeight.w400)),
              ],
            ),
          ],
          const SizedBox(height: 14),
          if (can)
            CnButton.dark(label: 'Request payout', onPressed: onRequest)
          else
            // A faded dark button turns olive on yellow; a quiet outline reads as "not yet".
            Semantics(
              button: true,
              enabled: false,
              label: 'Request payout',
              excludeSemantics: true,
              child: Container(
                height: 54,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(CnRadius.full),
                  border: Border.all(
                      color: CnColors.primaryContainer.withValues(alpha: 0.35),
                      width: 1.5),
                ),
                child: Text('Request payout',
                    style: CnText.labelLg.copyWith(
                        color:
                            CnColors.primaryContainer.withValues(alpha: 0.6))),
              ),
            ),
          if (!can && problem != null) ...[
            const SizedBox(height: 10),
            Text(problem!,
                style: CnText.labelMd.copyWith(
                    color: CnColors.primaryContainer,
                    fontWeight: FontWeight.w400)),
          ],
        ],
      ),
    );
  }
}

/// White hairline card shared by the payout sections (design I17).
class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: CnColors.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(CnRadius.xl),
          border: Border.all(color: CnColors.outlineVariant),
        ),
        child: child,
      );
}

Widget _mono(String text) => Text(text,
    style: CnText.monoCustom(
        size: 11, line: 16, tracking: 0.24, color: CnColors.onSurfaceVariant));

class _Rules extends StatelessWidget {
  const _Rules({required this.summary});

  final PayoutSummary summary;

  @override
  Widget build(BuildContext context) {
    final s = summary;
    final parts = <String>[
      if (s.minimum > 0) 'Minimum payout ${rwf(s.minimum)}',
      if (s.intervalDays > 0)
        'one request every ${s.intervalDays} day${s.intervalDays == 1 ? '' : 's'}',
      if (s.holdDays > 0)
        'money is held ${s.holdDays} day${s.holdDays == 1 ? '' : 's'} after an order completes',
    ];
    final next = s.releases.isEmpty ? null : s.releases.first;
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _mono('RULES'),
          const SizedBox(height: 10),
          Text(
            parts.isEmpty
                ? 'Request a payout whenever you have money available.'
                : '${parts.join(' · ')}.',
            style: CnText.bodyMd.copyWith(color: CnColors.primary),
          ),
          if (next != null) ...[
            const SizedBox(height: 8),
            Text(
                'Next release: ${rwf(next.amount)} on ${payoutDate(next.availableAt)}.',
                style: CnText.bodyMd.copyWith(color: CnColors.primary)),
          ],
          const SizedBox(height: 8),
          Text('ChopNow never holds your money longer than the hold period.',
              style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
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
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: _mono('DEFAULT PAYOUT DESTINATION')),
              if (d != null) ...[
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  decoration: BoxDecoration(
                      color: CnColors.secondaryContainer,
                      borderRadius: BorderRadius.circular(CnRadius.full)),
                  child: Text('Active',
                      style: CnText.labelMd.copyWith(
                          color: CnColors.primaryContainer,
                          fontWeight: FontWeight.w700)),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: const BoxDecoration(
                    color: CnColors.surfaceContainerLow,
                    shape: BoxShape.circle),
                child: Icon(
                    d?.method == 'bank'
                        ? Symbols.account_balance
                        : Symbols.call,
                    size: 24,
                    color: CnColors.primaryContainer),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(d?.title ?? 'Not set up yet',
                        style:
                            CnText.titleSm.copyWith(color: CnColors.primary)),
                    if (d != null)
                      Text(d.detail,
                          style: CnText.bodyMd
                              .copyWith(color: CnColors.onSurfaceVariant)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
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
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(d == null ? 'Add payout method' : 'Change method',
                      style: CnText.bodySemibold.copyWith(
                          color: CnColors.primary,
                          decoration: TextDecoration.underline)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.payouts});

  final List<Map<String, dynamic>> payouts;

  @override
  Widget build(BuildContext context) => _Card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text('DISBURSEMENT HISTORY',
                  style: CnText.antonCustom(
                      size: 26, line: 30, color: CnColors.primary)),
            ),
            const SizedBox(height: 8),
            if (payouts.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                    'No payouts yet. Once you request one it will show here.',
                    style: CnText.bodyMd
                        .copyWith(color: CnColors.onSurfaceVariant)),
              )
            else
              for (var i = 0; i < payouts.length; i++) ...[
                if (i > 0)
                  const Divider(
                      height: 1, thickness: 1, color: CnColors.outlineVariant),
                _PayoutRow(payout: payouts[i]),
              ],
          ],
        ),
      );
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
    final (bg, fg, border) = switch (tone) {
      PayoutTone.paid => (
          CnColors.secondaryContainer,
          CnColors.primaryContainer,
          null
        ),
      PayoutTone.trouble => (
          CnColors.errorContainer,
          CnColors.onErrorContainer,
          null
        ),
      PayoutTone.waiting => (
          Colors.transparent,
          CnColors.primary,
          CnColors.outlineVariant
        ),
    };
    final reason = '${payout['failureReason'] ?? ''}'.trim();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(payoutTitle(payout),
                    style: CnText.titleSm.copyWith(color: CnColors.primary)),
                if (when != null)
                  Text(payoutDate(when),
                      style: CnText.bodyMd
                          .copyWith(color: CnColors.onSurfaceVariant)),
                if (tone == PayoutTone.trouble && reason.isNotEmpty)
                  Text(reason,
                      style: CnText.labelMd.copyWith(
                          color: CnColors.error, fontWeight: FontWeight.w400)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(rwf(amount),
                  style: CnText.titleSm.copyWith(color: CnColors.primary)),
              const SizedBox(height: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(CnRadius.full),
                  border: border == null ? null : Border.all(color: border),
                ),
                child: Text(payoutStatusWord(status),
                    style: CnText.labelMd
                        .copyWith(color: fg, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
