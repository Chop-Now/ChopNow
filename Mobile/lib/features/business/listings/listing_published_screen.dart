import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/models/listing_model.dart';
import '../../../core/utils/vendor_listing.dart';
import '../../../ui/cn_tokens.dart';
import '../../../ui/widgets/cn_button.dart';
import '../../../ui/widgets/cn_image.dart';
import '../verification/verification_kit.dart' show myShopProvider;
import 'listing_form_state.dart';
import 'listings_screen.dart' show startNewListing;

/// Stitch flow 9B: "Your listing is live!" after publishing.
class ListingPublishedScreen extends ConsumerWidget {
  const ListingPublishedScreen({super.key, required this.listing, this.clock = DateTime.now});

  final Map<String, dynamic>? listing;
  final DateTime Function() clock;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = listing;
    if (l == null) {
      // Opened without a listing (for instance after a restart): nothing to show.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) context.go('/business/listings');
      });
      return const Scaffold(backgroundColor: CnColors.surface);
    }
    final shop = ref.watch(myShopProvider).valueOrNull;
    final now = clock();
    final id = '${l['_id'] ?? l['id']}';
    final original = originalPriceOf(l), offer = offerPriceOf(l);
    final off = discountPercent(original, offer);
    final stock = stockOf(l);
    final unit = '${(l['inventory'] is Map ? (l['inventory'] as Map)['unit'] : null) ?? 'item'}';
    final plain = unit == 'item' || unit == 'items';
    final from = opensAt(l), until = closesAt(l);
    final area = shop?.address?.split(',').first.trim();

    String window() {
      if (from == null || until == null) return '';
      return '${_day(from, now)}, ${kigaliClockUpper(from)} – ${kigaliClockUpper(until)}';
    }

    return Scaffold(
      backgroundColor: CnColors.surface,
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Semantics(
                button: true,
                label: 'Close',
                excludeSemantics: true,
                onTap: () => context.go('/business/listings'),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => context.go('/business/listings'),
                  child: const SizedBox(width: 56, height: 56, child: Icon(Symbols.close, size: 26, color: CnColors.primary)),
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(CnSpace.margin, 0, CnSpace.margin, CnSpace.xl),
                children: [
                  Center(
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0.4, end: 1),
                      duration: const Duration(milliseconds: 700),
                      curve: Curves.elasticOut,
                      builder: (context, v, child) => Transform.scale(scale: v, child: child),
                      child: Container(
                        width: 96,
                        height: 96,
                        decoration: const BoxDecoration(color: CnColors.primaryFixed, shape: BoxShape.circle),
                        child: Container(
                          margin: const EdgeInsets.all(14),
                          decoration: const BoxDecoration(color: CnColors.primaryContainer, shape: BoxShape.circle),
                          child: const Icon(Symbols.check, size: 40, color: CnColors.onPrimary, weight: 700),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                          color: CnColors.secondaryFixed, borderRadius: BorderRadius.circular(CnRadius.full)),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Symbols.bolt, size: 16, color: CnColors.onSecondaryContainer),
                          const SizedBox(width: 4),
                          Text('LISTING IS LIVE', style: CnText.labelSm.copyWith(color: CnColors.onSecondaryContainer)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text('Your listing is live!',
                      textAlign: TextAlign.center, style: CnText.displayMd.copyWith(color: CnColors.primary)),
                  const SizedBox(height: 8),
                  Text(
                    area != null && area.isNotEmpty
                        ? 'Customers near $area can now discover and purchase your surplus batch.'
                        : 'Customers in Kigali can now discover and purchase your surplus batch.',
                    textAlign: TextAlign.center,
                    style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
                  ),
                  const SizedBox(height: CnSpace.lg),
                  Container(
                    decoration: BoxDecoration(
                      color: CnColors.surfaceContainerLowest,
                      borderRadius: BorderRadius.circular(CnRadius.lg),
                      boxShadow: CnShadow.md,
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          height: 160,
                          width: double.infinity,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              CnImage(Listing.fromJson(l).firstPhoto),
                              if (off != null)
                                Positioned(
                                  left: 10,
                                  top: 10,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                                    decoration: BoxDecoration(
                                        color: CnColors.secondaryContainer,
                                        borderRadius: BorderRadius.circular(CnRadius.full)),
                                    child: Text('-$off%', style: CnText.labelSm.copyWith(color: CnColors.primaryContainer)),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${categoryLabel('${l['category']}')} • ${listingReference(id)}',
                                  style: CnText.labelMd.copyWith(
                                      color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                              const SizedBox(height: 4),
                              Text('${l['title']}', style: CnText.headlineMd.copyWith(color: CnColors.primary)),
                              Text('$stock ${plain ? 'available' : '$unit available'} today',
                                  style: CnText.labelMd.copyWith(
                                      color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(priceLabel(offer), style: CnText.headlineMd.copyWith(color: CnColors.secondary)),
                                  if (off != null)
                                    Text(priceLabel(original),
                                        style: CnText.labelMd.copyWith(
                                            color: CnColors.outline,
                                            decoration: TextDecoration.lineThrough,
                                            fontWeight: FontWeight.w400)),
                                ],
                              ),
                              if (window().isNotEmpty) ...[
                                const Divider(height: 24),
                                Row(
                                  children: [
                                    const Icon(Symbols.schedule, size: 18, color: CnColors.onSurfaceVariant),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text.rich(TextSpan(children: [
                                        TextSpan(
                                            text: 'Pickup window: ',
                                            style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant)),
                                        TextSpan(
                                            text: window(),
                                            style: CnText.labelMd.copyWith(color: CnColors.onSurface)),
                                      ])),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: CnSpace.md),
                  Row(
                    children: [
                      const Icon(Symbols.check_circle, size: 22, color: CnColors.primaryContainer),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Listing published successfully',
                                style: CnText.titleSm.copyWith(color: CnColors.primary)),
                            Text('Customers can now view and order your surplus items.',
                                style: CnText.labelMd.copyWith(
                                    color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: CnSpace.lg),
                  CnButton.cta(
                    label: 'View listing',
                    trailing: Symbols.arrow_forward,
                    onPressed: () => context.push('/listings/$id'),
                  ),
                  const SizedBox(height: 12),
                  CnButton.outlined(
                    label: 'Add another surplus listing',
                    leading: Symbols.add,
                    onPressed: () {
                      ref.read(listingDraftProvider.notifier).reset();
                      startNewListing(context, ref);
                    },
                  ),
                  const SizedBox(height: 4),
                  Center(
                    child: CnButton.text(label: 'Back to dashboard', onPressed: () => context.go('/business/dashboard')),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _day(DateTime t, DateTime now) {
  final a = t.toUtc().add(const Duration(hours: 2)), b = now.toUtc().add(const Duration(hours: 2));
  if (a.year == b.year && a.month == b.month && a.day == b.day) return 'Today';
  final n = b.add(const Duration(days: 1));
  if (a.year == n.year && a.month == n.month && a.day == n.day) return 'Tomorrow';
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${a.day} ${m[a.month - 1]}';
}
