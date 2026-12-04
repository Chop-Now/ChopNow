import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/models/listing_model.dart';
import '../../core/utils/listing_display.dart';
import '../cn_tokens.dart';
import 'cn_image.dart';

/// The round heart on a card photo.
class CnHeartButton extends StatelessWidget {
  const CnHeartButton({
    super.key,
    required this.active,
    required this.onTap,
    this.size = 34,
  });

  final bool active;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      toggled: active,
      label: active ? 'Remove from favourites' : 'Save to favourites',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(
            child: Container(
              width: size,
              height: size,
              decoration: const BoxDecoration(
                color: CnColors.surfaceContainerLowest,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Symbols.favorite,
                size: 20,
                fill: active ? 1 : 0,
                color: active
                    ? CnColors.tertiaryContainer
                    : CnColors.primaryContainer,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The Moringa "+" square that puts a deal in the cart.
class CnAddButton extends StatelessWidget {
  const CnAddButton({
    super.key,
    required this.onTap,
    this.size = 44,
    this.soldOut = false,
  });

  final VoidCallback onTap;
  final double size;
  final bool soldOut;

  @override
  Widget build(BuildContext context) {
    if (soldOut) {
      return Text(
        'Sold out',
        style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant),
      );
    }
    return Semantics(
      button: true,
      label: 'Add to cart',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Center(
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: CnColors.primaryContainer,
                borderRadius: BorderRadius.circular(CnRadius.md - 2),
              ),
              child: const Icon(
                Symbols.add,
                size: 22,
                weight: 600,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "BAKERY · KIMIHURURA · 0.6 KM": the small mono line above a card title.
String listingMeta(Listing l) => [
      l.categoryLabel,
      l.areaLabel,
      l.distanceLabel,
    ].whereType<String>().join(' · ').toUpperCase();

/// The Anton price with the struck-through old price beside it.
class CnPriceRow extends StatelessWidget {
  const CnPriceRow({super.key, required this.listing, this.size = 24});

  final Listing listing;
  final double size;

  @override
  Widget build(BuildContext context) {
    final hasDiscount = listing.price > listing.offerPrice;
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.end,
      spacing: 8,
      children: [
        Text(
          formatRwf(listing.offerPrice),
          style: CnText.antonCustom(
            size: size,
            line: size * 1.1,
            color: CnColors.primaryContainer,
          ),
        ),
        if (hasDiscount)
          Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: Text(
              formatPlainAmount(listing.price),
              style: CnText.custom(
                size: 14,
                line: 18,
                color: CnColors.onSurfaceVariant,
              ).copyWith(decoration: TextDecoration.lineThrough),
            ),
          ),
      ],
    );
  }
}

/// "-70%" in Pepper (white text, mono), on a photo corner.
class CnDiscountBadge extends StatelessWidget {
  const CnDiscountBadge({super.key, required this.listing});

  final Listing listing;

  @override
  Widget build(BuildContext context) {
    final pct = listing.discountPercent;
    if (pct <= 0) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: CnColors.tertiaryContainer,
        borderRadius: BorderRadius.circular(CnRadius.sm - 2),
      ),
      child: Text(
        '-$pct%',
        style: CnText.monoCustom(
          size: 12,
          line: 14,
          weight: FontWeight.w700,
          tracking: 0.02,
          color: Colors.white,
        ),
      ),
    );
  }
}

/// "Ending soon" card: big photo, a countdown pill and the price.
class CnDealCard extends StatelessWidget {
  const CnDealCard({
    super.key,
    required this.listing,
    required this.favourite,
    required this.onTap,
    required this.onFavourite,
    required this.onAdd,
    required this.now,
    this.width = 232,
  });

  final Listing listing;
  final bool favourite;
  final VoidCallback onTap;
  final VoidCallback onFavourite;
  final VoidCallback onAdd;
  final DateTime now;
  final double width;

  @override
  Widget build(BuildContext context) {
    final ends = listing.endsInLabel(now);
    return SizedBox(
      width: width,
      child: Semantics(
          button: true,
          child: GestureDetector(
            onTap: onTap,
            behavior: HitTestBehavior.opaque,
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: CnColors.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(CnRadius.lg),
                border: Border.all(color: CnColors.outlineVariant),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: 128,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        CnImage(listing.firstPhoto),
                        if (ends != null)
                          Positioned(
                            top: 10,
                            left: 10,
                            child: _EndsPill(label: ends),
                          ),
                        Positioned(
                          top: 0,
                          right: 0,
                          child: CnHeartButton(
                            active: favourite,
                            onTap: onFavourite,
                            size: 32,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          listingMeta(listing),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: CnText.monoCustom(
                            size: 10,
                            line: 14,
                            tracking: 0.12,
                            color: CnColors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          listing.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: CnText.headlineMd
                              .copyWith(color: CnColors.primaryContainer),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(child: CnPriceRow(listing: listing)),
                            if (listing.isSoldOut)
                              CnAddButton(onTap: onAdd, soldOut: true),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          )),
    );
  }
}

class _EndsPill extends StatelessWidget {
  const _EndsPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 5, 12, 5),
      decoration: BoxDecoration(
        color: CnColors.primaryContainer,
        borderRadius: BorderRadius.circular(CnRadius.full),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Symbols.schedule,
            size: 16,
            weight: 500,
            color: CnColors.secondaryContainer,
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: CnText.custom(
              size: 13,
              line: 16,
              weight: FontWeight.w600,
              color: CnColors.secondaryContainer,
            ),
          ),
        ],
      ),
    );
  }
}

/// "Near you" row card: photo with a discount badge, a mono meta line, the
/// title, the pickup window, the price and the add button.
class CnNearbyCard extends StatelessWidget {
  const CnNearbyCard({
    super.key,
    required this.listing,
    required this.onTap,
    required this.onAdd,
    this.now,
    this.favourite = false,
    this.onFavourite,
  });

  final Listing listing;
  final VoidCallback onTap;
  final VoidCallback onAdd;
  final DateTime? now;

  /// When [onFavourite] is set (the Favourites list) a small heart sits on the
  /// photo so a saved deal can be removed from where it is listed.
  final bool favourite;
  final VoidCallback? onFavourite;

  @override
  Widget build(BuildContext context) {
    final pickup = listing.pickupSentence(now ?? DateTime.now());
    return Semantics(
        button: true,
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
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
                        CnImage(listing.firstPhoto),
                        Positioned(
                          left: 6,
                          top: 6,
                          child: CnDiscountBadge(listing: listing),
                        ),
                        if (onFavourite != null)
                          Positioned(
                            right: -6,
                            bottom: -6,
                            child: CnHeartButton(
                              active: favourite,
                              onTap: onFavourite!,
                              size: 28,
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
                      Text(
                        listingMeta(listing),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: CnText.monoCustom(
                          size: 10,
                          line: 14,
                          tracking: 0.12,
                          color: CnColors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        listing.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CnText.headlineMd
                            .copyWith(color: CnColors.primaryContainer),
                      ),
                      if (pickup != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          pickup,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: CnText.custom(
                            size: 15,
                            line: 20,
                            color: CnColors.onSurfaceVariant,
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(child: CnPriceRow(listing: listing)),
                          CnAddButton(
                            onTap: onAdd,
                            size: 38,
                            soldOut: listing.isSoldOut,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ));
  }
}

/// The grid tile (two per row): photo with the discount, countdown and heart,
/// then the meta line, title, price and the add button. Needs a bounded height
/// (use [CnResultCard.bodyHeight] with a grid's `mainAxisExtent`).
class CnResultCard extends StatelessWidget {
  const CnResultCard({
    super.key,
    required this.listing,
    required this.onTap,
    required this.onAdd,
    required this.now,
    this.favourite = false,
    this.onFavourite,
  });

  final Listing listing;
  final bool favourite;
  final VoidCallback onTap;
  final VoidCallback? onFavourite;
  final VoidCallback onAdd;
  final DateTime now;

  /// Height of the text part under the photo, for a given text scale.
  static double bodyHeight(double textScale) => 124 * textScale.clamp(1.0, 1.4);

  @override
  Widget build(BuildContext context) {
    final ends = listing.endsInLabel(now);
    final hasDiscount = listing.price > listing.offerPrice;
    return Semantics(
        button: true,
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: CnColors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(CnRadius.lg),
              border: Border.all(color: CnColors.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AspectRatio(
                  aspectRatio: 4 / 3,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CnImage(listing.firstPhoto),
                      Positioned(
                        left: 8,
                        top: 8,
                        child: CnDiscountBadge(listing: listing),
                      ),
                      if (ends != null)
                        Positioned(
                          left: 8,
                          bottom: 8,
                          child: _EndsPill(label: ends),
                        ),
                      if (onFavourite != null)
                        Positioned(
                          top: 0,
                          right: 0,
                          child: CnHeartButton(
                            active: favourite,
                            onTap: onFavourite!,
                            size: 30,
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          listingMeta(listing),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: CnText.monoCustom(
                            size: 10,
                            line: 14,
                            tracking: 0.12,
                            color: CnColors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          listing.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: CnText.titleSm.copyWith(
                            color: CnColors.primaryContainer,
                            height: 1.25,
                          ),
                        ),
                        const Spacer(),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      formatRwf(listing.offerPrice),
                                      style: CnText.antonCustom(
                                        size: 22,
                                        line: 24,
                                        color: CnColors.primaryContainer,
                                      ),
                                    ),
                                  ),
                                  if (hasDiscount)
                                    Text(
                                      formatPlainAmount(listing.price),
                                      maxLines: 1,
                                      style: CnText.custom(
                                        size: 13,
                                        line: 16,
                                        color: CnColors.onSurfaceVariant,
                                      ).copyWith(
                                          decoration:
                                              TextDecoration.lineThrough),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                            CnAddButton(
                              onTap: onAdd,
                              size: 40,
                              soldOut: listing.isSoldOut,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ));
  }
}
