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
    this.size = 36,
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
              decoration: BoxDecoration(
                color: CnColors.surfaceContainerLowest.withValues(alpha: 0.92),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Symbols.favorite,
                size: 20,
                fill: active ? 1 : 0,
                color: active ? CnColors.error : CnColors.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The yellow "+" that puts a deal in the cart.
class CnAddButton extends StatelessWidget {
  const CnAddButton({
    super.key,
    required this.onTap,
    this.size = 36,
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
          width: 44,
          height: 44,
          child: Center(
            child: Container(
              width: size,
              height: size,
              decoration: const BoxDecoration(
                color: CnColors.secondaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Symbols.add,
                size: size > 36 ? 22 : 20,
                weight: 600,
                color: CnColors.onSecondaryContainer,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PriceRow extends StatelessWidget {
  const _PriceRow({required this.listing});

  final Listing listing;

  @override
  Widget build(BuildContext context) {
    final hasDiscount = listing.price > listing.offerPrice;
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.end,
      spacing: 8,
      children: [
        Text(
          formatRwf(listing.offerPrice),
          style: CnText.priceDisplay.copyWith(color: CnColors.primary),
        ),
        if (hasDiscount)
          Text(
            formatRwf(listing.price),
            style: CnText.labelSm.copyWith(
              color: CnColors.onSurfaceVariant.withValues(alpha: 0.75),
              fontWeight: FontWeight.w400,
              decoration: TextDecoration.lineThrough,
            ),
          ),
      ],
    );
  }
}

/// "Ending soon" card: big photo, a countdown badge and the price.
/// 270 wide, as in the design.
class CnDealCard extends StatelessWidget {
  const CnDealCard({
    super.key,
    required this.listing,
    required this.favourite,
    required this.onTap,
    required this.onFavourite,
    required this.onAdd,
    required this.now,
    this.width = 270,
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
    final area = listing.areaLabel;
    return SizedBox(
      width: width,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: CnColors.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(CnRadius.lg),
            boxShadow: CnShadow.sm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 155,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CnImage(listing.firstPhoto),
                    if (ends != null)
                      Positioned(
                        top: 12,
                        left: 12,
                        child: _EndsBadge(label: ends),
                      ),
                    Positioned(
                      top: 4,
                      right: 4,
                      child: CnHeartButton(
                        active: favourite,
                        onTap: onFavourite,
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
                    if (listing.businessName.isNotEmpty)
                      Text(
                        listing.businessName.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CnText.labelSm.copyWith(
                          color: CnColors.secondary,
                          letterSpacing: 0.05 * 11,
                        ),
                      ),
                    Text(
                      listing.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CnText.titleSm.copyWith(
                        color: CnColors.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (area != null) ...[
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          const Icon(
                            Symbols.location_on,
                            size: 14,
                            color: CnColors.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              area,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: CnText.labelSm.copyWith(
                                color: CnColors.onSurfaceVariant,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(child: _PriceRow(listing: listing)),
                        CnAddButton(
                          onTap: onAdd,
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
      ),
    );
  }
}

class _EndsBadge extends StatelessWidget {
  const _EndsBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: CnColors.tertiaryContainer,
        borderRadius: BorderRadius.circular(CnRadius.full),
        boxShadow: CnShadow.sm,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Symbols.alarm, size: 14, color: CnColors.onPrimary),
          const SizedBox(width: 4),
          Text(
            label.toUpperCase(),
            style: CnText.labelSm.copyWith(
              color: CnColors.onPrimary,
              letterSpacing: 0.05 * 11,
            ),
          ),
        ],
      ),
    );
  }
}

/// "Near you" row card: small photo with a category tag, shop and rating,
/// title, where and when, then the price and add button.
class CnNearbyCard extends StatelessWidget {
  const CnNearbyCard({
    super.key,
    required this.listing,
    required this.onTap,
    required this.onAdd,
  });

  final Listing listing;
  final VoidCallback onTap;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final where = listing.whereLabel;
    final pickup = listing.pickupLabel;
    final rating = listing.rating;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: CnColors.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(CnRadius.lg),
          boxShadow: CnShadow.sm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(CnRadius.base),
                  child: SizedBox(
                    width: 96,
                    height: 96,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        CnImage(listing.firstPhoto),
                        Positioned(
                          left: 6,
                          bottom: 6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: CnColors.primary.withValues(alpha: 0.82),
                              borderRadius:
                                  BorderRadius.circular(CnRadius.full),
                            ),
                            child: Text(
                              listing.categoryLabel,
                              style: CnText.labelSm.copyWith(
                                fontSize: 10,
                                color: CnColors.onPrimary,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              listing.businessName.toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: CnText.labelSm.copyWith(
                                color: CnColors.secondary,
                                letterSpacing: 0.05 * 11,
                              ),
                            ),
                          ),
                          if (rating != null && rating > 0) ...[
                            const SizedBox(width: 4),
                            const Icon(
                              Symbols.star,
                              size: 14,
                              fill: 1,
                              color: CnColors.secondary,
                            ),
                            const SizedBox(width: 2),
                            Text(
                              rating.toStringAsFixed(1),
                              style: CnText.labelSm
                                  .copyWith(color: CnColors.secondary),
                            ),
                          ],
                        ],
                      ),
                      Text(
                        listing.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CnText.bodySemibold
                            .copyWith(color: CnColors.onSurface),
                      ),
                      if (where != null)
                        Text(
                          where,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: CnText.labelSm.copyWith(
                            color: CnColors.onSurfaceVariant,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      if (pickup != null) ...[
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: CnColors.surfaceContainer,
                            borderRadius: BorderRadius.circular(CnRadius.full),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Symbols.schedule,
                                size: 13,
                                color: CnColors.primary,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  pickup,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: CnText.labelSm.copyWith(
                                    color: CnColors.primary,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.only(top: 4),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(
                    color: CnColors.surfaceContainerHigh.withValues(alpha: 0.5),
                  ),
                ),
              ),
              child: Row(
                children: [
                  Expanded(child: _PriceRow(listing: listing)),
                  CnAddButton(
                    onTap: onAdd,
                    size: 40,
                    soldOut: listing.isSoldOut,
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

/// Search result tile (two per row): photo with countdown and heart, title,
/// shop and distance, price and add button.
class CnResultCard extends StatelessWidget {
  const CnResultCard({
    super.key,
    required this.listing,
    required this.favourite,
    required this.onTap,
    required this.onFavourite,
    required this.onAdd,
    required this.now,
  });

  final Listing listing;
  final bool favourite;
  final VoidCallback onTap;
  final VoidCallback onFavourite;
  final VoidCallback onAdd;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final ends = listing.endsInLabel(now);
    final km = listing.distanceLabel;
    final hasDiscount = listing.price > listing.offerPrice;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: CnColors.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(CnRadius.lg),
          boxShadow: CnShadow.sm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 4 / 3,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(CnRadius.base),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CnImage(listing.firstPhoto),
                    if (ends != null)
                      Positioned(
                        top: 8,
                        left: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: CnColors.tertiaryContainer,
                            borderRadius: BorderRadius.circular(CnRadius.full),
                            boxShadow: CnShadow.sm,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Symbols.schedule,
                                size: 12,
                                color: CnColors.onPrimary,
                              ),
                              const SizedBox(width: 2),
                              Flexible(
                                child: Text(
                                  ends,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: CnText.labelSm.copyWith(
                                    color: CnColors.onPrimary,
                                    letterSpacing: 0.02 * 11,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    Positioned(
                      top: -4,
                      right: -4,
                      child: CnHeartButton(
                        active: favourite,
                        onTap: onFavourite,
                        size: 32,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        listing.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: CnText.titleSm.copyWith(
                          color: CnColors.onSurface,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              listing.businessName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: CnText.labelSm.copyWith(
                                color: CnColors.onSurfaceVariant,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          if (km != null) ...[
                            Text(
                              ' • ',
                              style: CnText.labelSm.copyWith(
                                color: CnColors.onSurfaceVariant,
                              ),
                            ),
                            Text(
                              km,
                              style: CnText.labelSm.copyWith(
                                color: CnColors.primary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              formatRwf(listing.offerPrice),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: CnText.priceDisplay
                                  .copyWith(color: CnColors.primary),
                            ),
                            if (hasDiscount)
                              Text(
                                formatRwf(listing.price),
                                style: CnText.labelSm.copyWith(
                                  color: CnColors.onSurfaceVariant
                                      .withValues(alpha: 0.7),
                                  fontWeight: FontWeight.w400,
                                  decoration: TextDecoration.lineThrough,
                                ),
                              ),
                          ],
                        ),
                      ),
                      CnAddButton(onTap: onAdd, soldOut: listing.isSoldOut),
                    ],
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
