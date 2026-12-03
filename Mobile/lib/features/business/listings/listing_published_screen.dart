import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/models/listing_model.dart';
import '../../../core/utils/vendor_dashboard.dart' show groupedNumber;
import '../../../core/utils/vendor_listing.dart';
import '../../../ui/cn_tokens.dart';
import '../../../ui/widgets/cn_button.dart';
import '../../../ui/widgets/cn_header_panel.dart';
import '../../../ui/widgets/cn_image.dart';
import '../../../ui/widgets/cn_logo.dart';
import '../../../ui/widgets/cn_rings.dart';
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
    final from = opensAt(l), until = closesAt(l);
    final area = shop?.address?.split(',').first.trim();
    final meta = [
      categoryLabel('${l['category']}'),
      if (area != null && area.isNotEmpty) area,
    ].join(' · ').toUpperCase();
    final pickup = (from == null || until == null)
        ? null
        : 'Pickup ${_day(from, now).toLowerCase()}, ${kigaliClockUpper(from)} – ${kigaliClockUpper(until)}';
    final top = MediaQuery.of(context).padding.top;

    return Scaffold(
      backgroundColor: Colors.white,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: CnHeaderPanel.overlay(CnHeaderTone.yellow),
        child: Column(
          children: [
            Stack(
              children: [
                const Positioned.fill(
                  child: ColoredBox(
                    color: CnColors.secondaryContainer,
                    child: CnRings(
                      centerX: 0.8,
                      centerY: 0.2,
                      color: CnColors.primaryContainer,
                      rings: [(105, 0.2)],
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(22, top + (top > 0 ? 12 : 24), 22, 28),
                  child: SizedBox(
                    width: double.infinity,
                    child: Column(
                      children: [
                        const CnLogoLockup(
                          fontSize: 23,
                          markColor: CnColors.primaryContainer,
                          textColor: CnColors.primaryContainer,
                        ),
                        const SizedBox(height: 22),
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0.4, end: 1),
                          duration: const Duration(milliseconds: 700),
                          curve: Curves.elasticOut,
                          builder: (context, v, child) => Transform.scale(scale: v, child: child),
                          child: Container(
                            width: 86,
                            height: 86,
                            decoration: const BoxDecoration(
                                color: CnColors.primaryContainer, shape: BoxShape.circle),
                            child: const Icon(Symbols.check,
                                size: 44, color: CnColors.secondaryContainer, weight: 700),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text('LISTING IS LIVE',
                            style: CnText.monoCustom(
                                size: 11, line: 16, tracking: 0.24, color: CnColors.primaryContainer)),
                        const SizedBox(height: 6),
                        Semantics(
                          header: true,
                          child: Text('YOUR LISTING\nIS LIVE!',
                              textAlign: TextAlign.center,
                              style: CnText.antonCustom(
                                  size: 50, line: 48, color: CnColors.primaryContainer)),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(CnSpace.margin, CnSpace.md, CnSpace.margin, CnSpace.md),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: CnColors.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(CnRadius.lg),
                    border: Border.all(color: CnColors.outlineVariant),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(CnRadius.md),
                        child: SizedBox(
                          width: 96,
                          height: 100,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              CnImage(Listing.fromJson(l).firstPhoto),
                              if (off != null)
                                Positioned(
                                  left: 6,
                                  top: 6,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                    decoration: BoxDecoration(
                                        color: CnColors.tertiaryContainer,
                                        borderRadius: BorderRadius.circular(CnRadius.sm)),
                                    child: Text('-$off%',
                                        style: CnText.monoCustom(
                                            size: 10,
                                            line: 12,
                                            weight: FontWeight.w700,
                                            tracking: 0.1,
                                            color: Colors.white)),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(meta,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: CnText.monoCustom(
                                    size: 10, line: 14, tracking: 0.12, color: CnColors.onSurfaceVariant)),
                            const SizedBox(height: 4),
                            Text('${l['title']}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: CnText.headlineMd.copyWith(color: CnColors.primaryContainer)),
                            if (pickup != null) ...[
                              const SizedBox(height: 2),
                              Text(pickup,
                                  style: CnText.labelMd.copyWith(
                                      color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                            ],
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 8,
                              crossAxisAlignment: WrapCrossAlignment.end,
                              children: [
                                Text('RWF ${groupedNumber(offer)}',
                                    style: CnText.antonCustom(size: 22, line: 26, color: CnColors.primary)),
                                if (off != null)
                                  Text(groupedNumber(original),
                                      style: CnText.labelMd.copyWith(
                                          color: CnColors.outline,
                                          decoration: TextDecoration.lineThrough,
                                          fontWeight: FontWeight.w400)),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(CnSpace.margin, 0, CnSpace.margin, CnSpace.sm),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CnButton.dark(
                      label: 'View listing',
                      onPressed: () => context.push('/listings/$id'),
                    ),
                    const SizedBox(height: 10),
                    CnButton.filled(
                      label: 'Add another surplus listing',
                      background: CnColors.surfaceContainerLow,
                      foreground: CnColors.primary,
                      border: CnColors.outlineVariant,
                      shadow: const [],
                      onPressed: () {
                        ref.read(listingDraftProvider.notifier).reset();
                        startNewListing(context, ref);
                      },
                    ),
                    const SizedBox(height: 2),
                    CnInlineLink(
                      label: 'Back to dashboard',
                      style: CnText.bodySemibold.copyWith(decoration: TextDecoration.underline),
                      onTap: () => context.go('/business/dashboard'),
                    ),
                  ],
                ),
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
