import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_endpoints.dart';
import '../../core/api/api_exception.dart';
import '../../core/models/order_model.dart';
import '../../core/providers/orders_provider.dart';
import '../../core/utils/order_display.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_result_panel.dart';
import '../../ui/widgets/cn_banner.dart';
import '../../ui/widgets/cn_button.dart';
import 'widgets/order_kit.dart';

/// "Order delivered - rate" (Stitch flow 6): thank the person, ask for stars
/// and an optional comment, and show how much food they rescued.
///
/// The server keeps one rating (1-5), up to four highlights and a comment of
/// up to 500 characters per order.
/// What a customer can highlight (the ids the server accepts, with the words shown).
/// "Fast Delivery" only makes sense for a delivery order.
class ReviewTag {
  const ReviewTag(this.id, this.label, {this.deliveryOnly = false});

  final String id;
  final String label;
  final bool deliveryOnly;
}

const List<ReviewTag> kReviewTags = [
  ReviewTag('fresh_delicious', 'Fresh & Delicious'),
  ReviewTag('fast_delivery', 'Fast Delivery', deliveryOnly: true),
  ReviewTag('great_packaging', 'Great Packaging'),
  ReviewTag('great_value', 'Great Value'),
];

class ReviewScreen extends ConsumerStatefulWidget {
  const ReviewScreen({
    super.key,
    required this.orderId,
    this.initialRating = 0,
    this.clock = DateTime.now,
  });

  final String orderId;

  /// Stars already chosen on the history card, if any.
  final int initialRating;
  final DateTime Function() clock;

  @override
  ConsumerState<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends ConsumerState<ReviewScreen> {
  late int _rating = widget.initialRating.clamp(0, 5);
  final _comment = TextEditingController();
  final Set<String> _tags = {};
  bool _busy = false;
  String? _error;

  static const _words = ['Poor', 'Fair', 'Good', 'Great', 'Excellent'];

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  void _leave() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/orders');
    }
  }

  Future<void> _submit() async {
    if (_rating == 0 || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final text = _comment.text.trim();
      await ApiClient.instance.post(AppEndpoints.reviews, data: {
        'order': widget.orderId,
        'rating': _rating,
        if (_tags.isNotEmpty)
          'tags': kReviewTags
              .where((t) => _tags.contains(t.id))
              .map((t) => t.id)
              .toList(),
        if (text.isNotEmpty) 'comment': text,
      });
      HapticFeedback.mediumImpact();
      ref.invalidate(myReviewListProvider);
      ref.invalidate(ordersProvider);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: CnColors.forest,
          margin: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(CnRadius.base),
          ),
          content: Text('Thank you for your review!',
              style: CnText.labelLg.copyWith(color: CnColors.cream)),
        ),
      );
      _leave();
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = ApiException.fromDioError(e).message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(orderDetailProvider(widget.orderId));
    final order = async.valueOrNull;

    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          Expanded(
            child: async.isLoading && order == null
                ? const Center(
                    child: CircularProgressIndicator(color: CnColors.primary),
                  )
                : _form(order),
          ),
        ],
      ),
    );
  }

  Widget _form(Order? order) {
    final delivery = order?.isDelivery ?? false;
    final shop = order?.shopName;
    final at = order?.handedOverAt;
    final kg = order?.rescuedKg;
    final keyboard = MediaQuery.of(context).viewInsets.bottom;

    final title = delivery
        ? 'Order delivered successfully'
        : 'Order picked up successfully';
    final String sub;
    if (shop == null) {
      sub = 'Thanks for rescuing food with ChopNow.';
    } else if (delivery) {
      sub = at == null
          ? 'Your order from $shop has arrived.'
          : 'Your order from $shop arrived at ${clockLabel(at)}.';
    } else {
      sub = at == null
          ? 'You collected your order from $shop.'
          : 'You collected your order from $shop at ${clockLabel(at)}.';
    }

    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CnResultPanel(
            onBack: _leave,
            eyebrow: title,
            headline: 'How was it?',
            subtitle: sub,
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(CnSpace.margin - 4, 20,
                CnSpace.margin - 4, CnSpace.xl + keyboard),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                OrderCard(
                  radius: CnRadius.lg,
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('How was your order?',
                          textAlign: TextAlign.center,
                          style: CnText.headlineMd
                              .copyWith(color: CnColors.primary)),
                      const SizedBox(height: 4),
                      Text('Rate your food quality and rescue experience.',
                          textAlign: TextAlign.center,
                          style: CnText.bodyMd
                              .copyWith(color: CnColors.onSurfaceVariant)),
                      const SizedBox(height: 16),
                      _Stars(
                          rating: _rating,
                          onRate: (r) => setState(() => _rating = r)),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 20,
                        child: Text(
                          _rating == 0
                              ? 'Tap a star to rate'
                              : '${_words[_rating - 1]} ($_rating of 5 stars)',
                          textAlign: TextAlign.center,
                          style:
                              CnText.labelMd.copyWith(color: CnColors.primary),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text('HIGHLIGHT WHAT STOOD OUT',
                          style: CnText.labelSm
                              .copyWith(color: CnColors.onSurfaceVariant)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final t in kReviewTags)
                            if (!t.deliveryOnly || delivery)
                              _TagChip(
                                label: t.label,
                                selected: _tags.contains(t.id),
                                onTap: () => setState(() {
                                  _tags.contains(t.id)
                                      ? _tags.remove(t.id)
                                      : _tags.add(t.id);
                                }),
                              ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Text(
                          'Tell others about the food and the vendor (optional)',
                          style:
                              CnText.labelMd.copyWith(color: CnColors.primary)),
                      const SizedBox(height: 8),
                      _CommentBox(
                        controller: _comment,
                        hint:
                            'Share details about taste, temperature, portion size, and ${delivery ? 'delivery' : 'pickup'}...',
                        onChanged: () => setState(() {}),
                      ),
                    ],
                  ),
                ),
                if (kg != null) ...[
                  const SizedBox(height: 16),
                  OrderCard(
                    color: CnColors.primary,
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: const BoxDecoration(
                            color: CnColors.primaryContainer,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Symbols.eco,
                              size: 22,
                              fill: 1,
                              color: CnColors.secondaryContainer),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('RESCUE IMPACT',
                                  style: CnText.labelSm
                                      .copyWith(color: CnColors.primaryFixed)),
                              Text(
                                'You rescued ${kgLabel(kg)} of food from waste today!',
                                style: CnText.bodySemibold
                                    .copyWith(color: CnColors.onPrimary),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  CnBanner.error(_error!),
                ],
                const SizedBox(height: 24),
                CnButton.filled(
                  label: 'Submit review',
                  height: 56,
                  loading: _busy,
                  shadow: CnShadow.md,
                  onPressed: _rating == 0 || _busy ? null : _submit,
                ),
                const SizedBox(height: 8),
                CnButton.text(
                  label: 'Skip for now',
                  color: CnColors.onSurfaceVariant,
                  onPressed: _busy ? null : _leave,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A few confetti dots around a green check, as drawn in Stitch.

class _Stars extends StatelessWidget {
  const _Stars({required this.rating, required this.onRate});

  final int rating;
  final ValueChanged<int> onRate;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 1; i <= 5; i++)
            Semantics(
              button: true,
              selected: i == rating,
              label: i == 1 ? '1 star' : '$i stars',
              excludeSemantics: true,
              onTap: () => onRate(i),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  HapticFeedback.selectionClick();
                  onRate(i);
                },
                child: SizedBox(
                  width: 48,
                  height: 48,
                  child: Icon(
                    Symbols.star,
                    size: 38,
                    fill: i <= rating ? 1 : 0,
                    color: i <= rating
                        ? CnColors.secondaryContainer
                        : CnColors.outlineVariant,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CommentBox extends StatelessWidget {
  const _CommentBox({
    required this.controller,
    required this.hint,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String hint;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
      decoration: BoxDecoration(
        color: CnColors.surfaceContainer,
        borderRadius: BorderRadius.circular(CnRadius.base),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: controller,
            onChanged: (_) => onChanged(),
            minLines: 3,
            maxLines: 6,
            maxLength: 500,
            textCapitalization: TextCapitalization.sentences,
            keyboardType: TextInputType.multiline,
            style: CnText.bodyMd.copyWith(color: CnColors.onSurface),
            cursorColor: CnColors.primary,
            decoration: InputDecoration(
              isCollapsed: true,
              contentPadding: EdgeInsets.zero,
              counterText: '',
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              disabledBorder: InputBorder.none,
              errorBorder: InputBorder.none,
              focusedErrorBorder: InputBorder.none,
              filled: false,
              hintText: hint,
              hintStyle: CnText.bodyMd.copyWith(
                  color: CnColors.onSurfaceVariant.withValues(alpha: 0.7)),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: Text('${controller.text.characters.length}/500',
                style:
                    CnText.labelSm.copyWith(color: CnColors.onSurfaceVariant)),
          ),
        ],
      ),
    );
  }
}

class _TagChip extends StatelessWidget {
  const _TagChip(
      {required this.label, required this.selected, required this.onTap});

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
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Center(
              widthFactor: 1,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color:
                      selected ? CnColors.primary : CnColors.surfaceContainer,
                  borderRadius: BorderRadius.circular(CnRadius.full),
                ),
                child: Text(
                  label,
                  style: CnText.labelMd.copyWith(
                    color: selected
                        ? CnColors.secondaryContainer
                        : CnColors.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}
