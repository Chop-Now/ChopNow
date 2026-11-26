import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_endpoints.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/providers/business_provider.dart';
import '../../../core/providers/vendor_provider.dart';
import '../../../core/utils/vendor_reviews.dart';
import '../../../ui/cn_tokens.dart';
import '../../../ui/widgets/cn_banner.dart';
import '../../../ui/widgets/cn_button.dart';
import '../../profile/account_kit.dart';
import '../widgets/vendor_kit.dart';

/// The shop's reviews and how many there are in all.
final vendorReviewsProvider = FutureProvider<({List<Json> reviews, int total})>((ref) async {
  final shops = await ref.watch(myBusinessesProvider.future);
  if (shops.isEmpty) return (reviews: <Json>[], total: 0);
  final res = await ApiClient.instance.get(
    '${AppEndpoints.reviews}/business/${shops.first.id}',
    queryParameters: {'limit': 200},
  );
  final d = res.data;
  final list = d is Map && d['reviews'] is List ? d['reviews'] as List : (d is List ? d : const []);
  return (
    reviews: [for (final e in list) if (e is Map) Map<String, dynamic>.from(e)],
    total: d is Map && d['total'] is num ? (d['total'] as num).toInt() : list.length,
  );
});

/// Stitch flow 9C: Customer Reviews, with a public reply to each.
class VendorReviewsScreen extends ConsumerStatefulWidget {
  const VendorReviewsScreen({super.key, this.clock = DateTime.now});

  final DateTime Function() clock;

  @override
  ConsumerState<VendorReviewsScreen> createState() => _VendorReviewsScreenState();
}

class _VendorReviewsScreenState extends ConsumerState<VendorReviewsScreen> {
  bool _onlyComments = false;

  Future<void> _refresh() async {
    ref.invalidate(vendorReviewsProvider);
    await ref.read(vendorReviewsProvider.future);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(vendorReviewsProvider);
    final now = widget.clock();
    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          const AccountTopBar(title: 'Customer Reviews', fallback: '/business/more'),
          Expanded(
            child: async.when(
              loading: () => const Center(child: CircularProgressIndicator(color: CnColors.primaryContainer)),
              error: (_, __) => VendorLoadFailed(what: 'your reviews', onRetry: () => ref.invalidate(vendorReviewsProvider)),
              data: (data) {
                final summary = summarize(data.reviews, total: data.total);
                final shown = shownReviews(data.reviews, onlyComments: _onlyComments);
                return RefreshIndicator(
                  color: CnColors.primaryContainer,
                  onRefresh: _refresh,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(CnSpace.margin, CnSpace.md, CnSpace.margin, CnSpace.xl),
                    children: [
                      _SummaryCard(summary: summary),
                      const SizedBox(height: CnSpace.sm),
                      SizedBox(
                        height: 48,
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: _Chip(
                                  label: 'All (${summary.count})',
                                  selected: !_onlyComments,
                                  onTap: () => setState(() => _onlyComments = false),
                                ),
                              ),
                              _Chip(
                                label: 'With comments (${summary.withComments})',
                                selected: _onlyComments,
                                onTap: () => setState(() => _onlyComments = true),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: CnSpace.sm),
                      if (data.reviews.isEmpty)
                        const _Empty()
                      else if (shown.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 32),
                          child: Text('No reviews with comments yet.',
                              textAlign: TextAlign.center, style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
                        )
                      else
                        for (final r in shown)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: _ReviewCard(key: ValueKey('${r['_id']}'), review: r, now: now),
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

class _Stars extends StatelessWidget {
  const _Stars({required this.average, this.size = 20});

  final double average;
  final double size;

  @override
  Widget build(BuildContext context) {
    final s = starsFor(average);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < s.full; i++) Icon(Symbols.star, size: size, fill: 1, color: CnColors.sunnyYellow),
        if (s.half) Icon(Symbols.star_half, size: size, fill: 1, color: CnColors.sunnyYellow),
        for (var i = 0; i < s.empty; i++) Icon(Symbols.star, size: size, color: CnColors.outlineVariant),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.summary});

  final ReviewSummary summary;

  @override
  Widget build(BuildContext context) => AccountCard(
        padding: const EdgeInsets.all(CnSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(summary.count == 0 ? '–' : summary.average.toStringAsFixed(1),
                    style: CnText.displayLg.copyWith(color: CnColors.primary)),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _Stars(average: summary.average),
                        const SizedBox(height: 2),
                        Text('${summary.count} verified ${summary.count == 1 ? 'review' : 'reviews'}',
                            style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: CnSpace.md),
            for (var i = 5; i >= 1; i--)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    SizedBox(width: 14, child: Text('$i', style: CnText.labelMd.copyWith(color: CnColors.onSurface))),
                    const Icon(Symbols.star, size: 14, fill: 1, color: CnColors.sunnyYellow),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(CnRadius.full),
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: (summary.percent[i] ?? 0) / 100),
                          duration: const Duration(milliseconds: 600),
                          curve: Curves.easeOutCubic,
                          builder: (context, v, _) => LinearProgressIndicator(
                            value: v,
                            minHeight: 8,
                            backgroundColor: CnColors.surfaceContainer,
                            valueColor: const AlwaysStoppedAnimation(CnColors.primaryContainer),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 40,
                      child: Text('${summary.percent[i] ?? 0}%',
                          textAlign: TextAlign.right, style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant)),
                    ),
                  ],
                ),
              ),
          ],
        ),
      );
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: selected ? CnColors.forest : CnColors.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(CnRadius.full),
                  border: Border.all(color: selected ? CnColors.forest : CnColors.outlineVariant),
                ),
                child: Text(label, style: CnText.labelMd.copyWith(color: selected ? CnColors.onPrimary : CnColors.primary)),
              ),
            ),
          ),
        ),
      );
}

class _ReviewCard extends ConsumerStatefulWidget {
  const _ReviewCard({super.key, required this.review, required this.now});

  final Json review;
  final DateTime now;

  @override
  ConsumerState<_ReviewCard> createState() => _ReviewCardState();
}

class _ReviewCardState extends ConsumerState<_ReviewCard> {
  final _reply = TextEditingController();
  bool _open = false;
  bool _busy = false;
  String? _problem;

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final p = replyProblem(_reply.text);
    if (p != null) {
      setState(() => _problem = p);
      return;
    }
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      await ApiClient.instance.post(
        '${AppEndpoints.reviews}/${widget.review['_id']}/response',
        data: {'comment': _reply.text.trim()},
      );
      HapticFeedback.mediumImpact();
      ref.invalidate(vendorReviewsProvider);
      if (mounted) setState(() => _open = false);
    } on DioException catch (e) {
      if (mounted) setState(() => _problem = ApiException.fromDioError(e).message);
    } catch (_) {
      if (mounted) setState(() => _problem = "We couldn't send your reply. Please try again.");
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.review;
    final reply = replyOf(r);
    final when = reviewWhen(DateTime.tryParse('${r['createdAt']}'), widget.now);
    final order = reviewOrderLabel(r);

    return AccountCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: const BoxDecoration(color: CnColors.forest, shape: BoxShape.circle),
                child: Text(reviewerInitial(r), style: CnText.titleSm.copyWith(color: CnColors.onPrimary)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(reviewerName(r), maxLines: 1, overflow: TextOverflow.ellipsis, style: CnText.titleSm.copyWith(color: CnColors.primary)),
                    Text(when, style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                  ],
                ),
              ),
              _Stars(average: ratingOf(r).toDouble(), size: 16),
            ],
          ),
          if (hasComment(r)) ...[
            const SizedBox(height: 10),
            Text(commentOf(r), style: CnText.bodyMd.copyWith(color: CnColors.onSurface)),
          ],
          if (order != null) ...[
            const SizedBox(height: 8),
            Text(order, style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
          ],
          if (reply != null && !_open) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: CnColors.primaryFixed.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(CnRadius.base),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Symbols.reply, size: 16, color: CnColors.primaryContainer),
                      const SizedBox(width: 6),
                      Text('Your reply', style: CnText.labelMd.copyWith(color: CnColors.primaryContainer)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(reply, style: CnText.bodyMd.copyWith(color: CnColors.onSurface)),
                ],
              ),
            ),
          ],
          if (!_open)
            Align(
              alignment: Alignment.centerLeft,
              child: CnButton.text(
                label: reply == null ? 'Reply' : 'Edit reply',
                leading: Symbols.reply,
                expand: false,
                onPressed: () => setState(() {
                  _open = true;
                  _reply.text = reply ?? '';
                  _problem = null;
                }),
              ),
            )
          else ...[
            const SizedBox(height: 10),
            Container(
              decoration: BoxDecoration(
                color: CnColors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(CnRadius.base),
                border: _problem != null ? Border.all(color: CnColors.orange, width: 2) : null,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: TextField(
                controller: _reply,
                minLines: 2,
                maxLines: 5,
                maxLength: kMaxReply,
                enabled: !_busy,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) => setState(() => _problem = null),
                style: CnText.bodyMd.copyWith(color: CnColors.onSurface),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  hintText: replyHint(r),
                  hintStyle: CnText.bodyMd.copyWith(color: CnColors.outline),
                ),
              ),
            ),
            if (_problem != null) ...[
              const SizedBox(height: 8),
              CnBanner.error(_problem!),
            ],
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                CnButton.text(label: 'Cancel', expand: false, onPressed: _busy ? null : () => setState(() => _open = false)),
                CnButton.filled(label: 'Send Reply', expand: false, height: 44, loading: _busy, onPressed: _busy ? null : _send),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Column(
          children: [
            const Icon(Symbols.rate_review, size: 48, color: CnColors.outline),
            const SizedBox(height: 12),
            Text('No reviews yet', style: CnText.headlineMd.copyWith(color: CnColors.primary)),
            const SizedBox(height: 6),
            Text('When a customer rates an order, their review shows here and you can reply.',
                textAlign: TextAlign.center, style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
          ],
        ),
      );
}
