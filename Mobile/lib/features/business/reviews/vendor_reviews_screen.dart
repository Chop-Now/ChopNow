import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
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
import '../../../ui/widgets/cn_top_bar.dart';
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
          CnTopBar(
            caption: 'Customer reviews',
            onBack: () => context.canPop() ? context.pop() : context.go('/business/more'),
          ),
          Expanded(
            child: async.when(
              loading: () => const Center(child: CircularProgressIndicator(color: CnColors.primaryContainer)),
              error: (_, __) => VendorLoadFailed(what: 'your reviews', onRetry: () => ref.invalidate(vendorReviewsProvider)),
              data: (data) {
                final summary = summarize(data.reviews, total: data.total);
                final shown = shownReviews(data.reviews, onlyComments: false);
                return RefreshIndicator(
                  color: CnColors.primaryContainer,
                  onRefresh: _refresh,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(CnSpace.margin, CnSpace.md, CnSpace.margin, CnSpace.xl),
                    children: [
                      _SummaryCard(summary: summary),
                      const SizedBox(height: 12),
                      if (data.reviews.isEmpty)
                        const _Empty()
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

/// Yellow stars with a Moringa outline; unrated ones are outlined only.
class _Stars extends StatelessWidget {
  const _Stars({required this.rating});

  final int rating;

  @override
  Widget build(BuildContext context) => Semantics(
        label: '$rating out of 5 stars',
        excludeSemantics: true,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 1; i <= 5; i++)
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: i <= rating
                    ? const Stack(
                        alignment: Alignment.center,
                        children: [
                          Icon(Symbols.star, size: 24, fill: 1, color: CnColors.primaryContainer),
                          Icon(Symbols.star, size: 19, fill: 1, color: CnColors.sunnyYellow),
                        ],
                      )
                    : const Icon(Symbols.star, size: 24, color: CnColors.primaryContainer),
              ),
          ],
        ),
      );
}

/// White hairline card used by every block on this screen (design I18).
class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: CnColors.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(CnRadius.xl),
          border: Border.all(color: CnColors.outlineVariant),
        ),
        child: child,
      );
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.summary});

  final ReviewSummary summary;

  @override
  Widget build(BuildContext context) => _Card(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(summary.count == 0 ? '–' : summary.average.toStringAsFixed(1),
                    style: CnText.antonCustom(size: 72, line: 72, color: CnColors.primary)),
                Text('${summary.count} ${summary.count == 1 ? 'review' : 'reviews'}',
                    style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
              ],
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                children: [
                  for (var i = 5; i >= 1; i--)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          SizedBox(
                              width: 22,
                              child: Text('$i', style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant))),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(CnRadius.full),
                              child: TweenAnimationBuilder<double>(
                                tween: Tween(begin: 0, end: _fraction(summary.percent[i] ?? 0)),
                                duration: const Duration(milliseconds: 600),
                                curve: Curves.easeOutCubic,
                                builder: (context, v, _) => LinearProgressIndicator(
                                  value: v,
                                  minHeight: 12,
                                  backgroundColor: CnColors.surfaceContainerLow,
                                  valueColor: const AlwaysStoppedAnimation(CnColors.primaryContainer),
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
          ],
        ),
      );

  /// A star level with any reviews always shows at least a dot.
  static double _fraction(num percent) => percent <= 0 ? 0 : (percent / 100).clamp(0.04, 1).toDouble();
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
    final order = reviewOrderLabel(r)?.replaceFirst('Order ', '');
    final tags = [
      for (final t in (r['tags'] is List ? r['tags'] as List : const []))
        if (reviewTagLabel('$t') != null) reviewTagLabel('$t')!,
    ];
    final meta = [reviewerName(r), if (order != null) order, if (when.isNotEmpty) when].join(' · ');

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Stars(rating: ratingOf(r)),
          if (hasComment(r)) ...[
            const SizedBox(height: 16),
            Text(commentOf(r), style: CnText.bodyLg.copyWith(color: CnColors.primary)),
          ],
          if (tags.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final t in tags)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                        color: CnColors.surfaceContainerLow, borderRadius: BorderRadius.circular(CnRadius.full)),
                    child: Text(t, style: CnText.bodySemibold.copyWith(color: CnColors.primary)),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Text(meta, style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
          if (reply != null && !_open) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: CnColors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(CnRadius.lg),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('YOUR REPLY',
                      style: CnText.monoCustom(size: 11, line: 16, tracking: 0.24, color: CnColors.onSurfaceVariant)),
                  const SizedBox(height: 4),
                  Text(reply, style: CnText.bodyLg.copyWith(color: CnColors.primary)),
                  const SizedBox(height: 4),
                  _ReplyLink(label: 'Edit reply', onTap: _openReply),
                ],
              ),
            ),
          ] else if (!_open)
            _ReplyLink(label: 'Reply', onTap: _openReply)
          else ...[
            const SizedBox(height: 10),
            Text('Reply', style: CnText.titleSm.copyWith(color: CnColors.primary)),
            const SizedBox(height: 10),
            Container(
              decoration: BoxDecoration(
                color: CnColors.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(CnRadius.lg),
                border: Border.all(
                    color: _problem != null ? CnColors.error : CnColors.outlineVariant,
                    width: _problem != null ? 1.5 : 1.2),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: TextField(
                controller: _reply,
                minLines: 3,
                maxLines: 6,
                maxLength: kMaxReply,
                enabled: !_busy,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) => setState(() => _problem = null),
                style: CnText.bodyLg.copyWith(color: CnColors.primary),
                decoration: InputDecoration(
                  // The box has its own padding; the theme's would stack on it.
                  contentPadding: EdgeInsets.zero,
                  isCollapsed: true,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  hintText: replyHint(r),
                  hintStyle: CnText.bodyLg.copyWith(color: CnColors.outline),
                  counterStyle: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant),
                ),
              ),
            ),
            if (_problem != null) ...[
              const SizedBox(height: 10),
              CnBanner.error(_problem!),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: CnButton.dark(
                    label: 'Send Reply',
                    trailing: null,
                    loading: _busy,
                    onPressed: _busy ? null : _send,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: CnButton.filled(
                    label: 'Cancel',
                    background: CnColors.surfaceContainerLow,
                    foreground: CnColors.primary,
                    border: CnColors.outlineVariant,
                    shadow: const [],
                    onPressed: _busy ? null : () => setState(() => _open = false),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  void _openReply() => setState(() {
        _open = true;
        _reply.text = replyOf(widget.review) ?? '';
        _problem = null;
      });
}

class _ReplyLink extends StatelessWidget {
  const _ReplyLink({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(label,
                  style: CnText.titleSm
                      .copyWith(color: CnColors.primary, decoration: TextDecoration.underline)),
            ),
          ),
        ),
      );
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
