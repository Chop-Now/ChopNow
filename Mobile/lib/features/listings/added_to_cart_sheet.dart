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

/// "Added to your cart!" (Stitch): what was added, the pickup note for that
/// shop, and the two ways on. Uses the local navigator (see Mobile/CLAUDE.md).
Future<void> showAddedToCartSheet(
  BuildContext context, {
  required Listing listing,
  required int quantity,
}) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: false,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0xA600281C),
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

    return SafeArea(
      top: false,
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 448),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(CnSpace.margin, 16, CnSpace.margin, 24),
            decoration: const BoxDecoration(
              color: CnColors.surfaceContainerLow,
              borderRadius: BorderRadius.vertical(top: Radius.circular(CnRadius.xl)),
              boxShadow: [
                BoxShadow(color: Color(0x3800281C), offset: Offset(0, -8), blurRadius: 36),
              ],
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 48,
                      height: 6,
                      decoration: BoxDecoration(
                        color: CnColors.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(CnRadius.full),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: const BoxDecoration(
                          color: CnColors.primary,
                          shape: BoxShape.circle,
                          boxShadow: CnShadow.sm,
                        ),
                        child: const Icon(Symbols.check, size: 28, weight: 700, color: CnColors.secondaryFixed),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Added to your cart!', style: CnText.headlineLg.copyWith(color: CnColors.primary)),
                            Text(
                              count == 1 ? '1 item in your cart' : '$count items in your cart',
                              style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: CnColors.surfaceContainerLowest,
                      borderRadius: BorderRadius.circular(CnRadius.base),
                      boxShadow: CnShadow.sm,
                    ),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(CnRadius.base),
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
                                style: CnText.labelLg.copyWith(color: CnColors.onSurface),
                              ),
                              Text(
                                listing.businessName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400),
                              ),
                              Text(
                                'Qty: $quantity • ${formatRwf(listing.offerPrice * quantity)}',
                                style: CnText.bodySemibold.copyWith(color: CnColors.primary),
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
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: CnColors.surfaceContainer,
                        borderRadius: BorderRadius.circular(CnRadius.base),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Symbols.schedule, size: 20, color: CnColors.primary),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text.rich(
                              TextSpan(
                                style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400),
                                children: [
                                  TextSpan(text: 'Pickup note: ', style: CnText.bodySemibold.copyWith(color: CnColors.primary)),
                                  const TextSpan(text: 'Orders from '),
                                  TextSpan(text: listing.businessName, style: const TextStyle(color: CnColors.onSurface)),
                                  const TextSpan(text: ' must be picked up between '),
                                  TextSpan(text: window, style: const TextStyle(color: CnColors.primary)),
                                  TextSpan(text: area == null ? '.' : ' in $area.'),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  CnButton.cta(
                    label: 'View cart ($count ${count == 1 ? 'item' : 'items'} • ${formatRwf(total)})',
                    trailing: Symbols.arrow_forward,
                    onPressed: () {
                      final router = GoRouter.of(context);
                      Navigator.of(context).pop();
                      router.push('/cart');
                    },
                  ),
                  const SizedBox(height: 10),
                  CnButton.text(
                    label: 'Keep browsing surplus food',
                    height: 56,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
