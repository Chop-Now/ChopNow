import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/models/listing_model.dart';
import '../../core/providers/cart_provider.dart';
import '../../core/utils/listing_display.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_button.dart';
import '../../ui/widgets/cn_image.dart';
import '../../ui/widgets/cn_sheet.dart';

/// "Added to your cart!" (Stitch): what was added, the pickup note for that
/// shop, and the two ways on. Uses the local navigator (see Mobile/CLAUDE.md).
Future<void> showAddedToCartSheet(
  BuildContext context, {
  required Listing listing,
  required int quantity,
}) {
  return showCnSheet<void>(
    context,
    title: 'Added to your cart!',
    showClose: false,
    leading: Container(
      width: 48,
      height: 48,
      decoration: const BoxDecoration(
        color: CnColors.secondaryContainer,
        shape: BoxShape.circle,
      ),
      child: const Icon(Symbols.check, size: 28, weight: 700, color: CnColors.primaryContainer),
    ),
    builder: (_) => _AddedSheet(listing: listing, quantity: quantity),
  );
}

class _AddedSheet extends ConsumerWidget {
  const _AddedSheet({required this.listing, required this.quantity});

  final Listing listing;
  final int quantity;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(cartProvider);
    final count = items.fold<int>(0, (s, i) => s + i.quantity);
    final total = ref.watch(cartTotalProvider);
    final window = listing.pickupLabel?.replaceFirst('Pickup ', '');
    final area = listing.areaLabel;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          count == 1 ? '1 item in your cart' : '$count items in your cart',
          style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(CnRadius.base),
            border: Border.all(color: CnColors.hairline),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(CnRadius.md),
                child: SizedBox(width: 64, height: 64, child: CnImage(listing.firstPhoto)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      listing.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CnText.titleSm.copyWith(color: CnColors.primaryContainer),
                    ),
                    Text(
                      listing.businessName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
                    ),
                    Text(
                      'Qty: $quantity • ${formatRwf(listing.offerPrice * quantity)}',
                      style: CnText.bodySemibold.copyWith(color: CnColors.primaryContainer),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (window != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: CnColors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(CnRadius.base),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Symbols.schedule, size: 22, color: CnColors.primaryContainer),
                const SizedBox(width: 12),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      style: CnText.bodyMd.copyWith(color: CnColors.primaryContainer),
                      children: [
                        TextSpan(text: 'Pickup note: ', style: CnText.bodySemibold.copyWith(color: CnColors.primaryContainer)),
                        const TextSpan(text: 'Orders from '),
                        TextSpan(text: listing.businessName),
                        // Delivery is chosen in the cart, so food that offers it need not be collected.
                        TextSpan(
                            text: (listing.offersDelivery ? ' can be picked up ' : ' must be picked up ') +
                                (window.startsWith('until ') ? '' : 'between ')),
                        TextSpan(text: window),
                        TextSpan(text: area == null ? '' : ' in $area'),
                        TextSpan(text: listing.offersDelivery ? ', or you can have it delivered.' : '.'),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        CnButton.dark(
          label: 'View cart ($count ${count == 1 ? 'item' : 'items'} • ${formatRwf(total)})',
          onPressed: () {
            final router = GoRouter.of(context);
            Navigator.of(context).pop();
            router.push('/cart');
          },
        ),
        const SizedBox(height: 12),
        Center(
          child: CnInlineLink(
            label: 'Keep browsing surplus food',
            style: CnText.bodySemibold.copyWith(
              color: CnColors.primaryContainer,
              decoration: TextDecoration.underline,
            ),
            onTap: () => Navigator.of(context).pop(),
          ),
        ),
      ],
    );
  }
}
