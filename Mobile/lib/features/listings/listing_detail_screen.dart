import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/models/listing_model.dart';
import '../../core/providers/cart_provider.dart';
import '../../core/api/api_client.dart';
import '../../core/api/api_endpoints.dart';
import '../../core/api/api_exception.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/providers/listings_provider.dart' show listingDetailProvider, notifyMeProvider;
import '../../core/utils/app_links.dart';
import '../../core/utils/listing_display.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_button.dart';
import '../../ui/widgets/cn_guest_sheet.dart';
import '../../ui/widgets/cn_image.dart';
import '../../ui/widgets/cn_listing_cards.dart';
import '../home/discovery_providers.dart';
import '../home/listing_actions.dart';
import 'added_to_cart_sheet.dart';

/// Product page (Stitch: "Product Details", and "Product Unavailable" when it
/// is sold out or over): photos, the shop, price and savings, when and where
/// to pick up, allergens, a quantity stepper and an "Add to cart" bar.
class ListingDetailScreen extends ConsumerWidget {
  final String listingId;
  final DateTime Function() clock;

  const ListingDetailScreen({
    super.key,
    required this.listingId,
    this.clock = DateTime.now,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(listingDetailProvider(listingId));
    return Scaffold(
      backgroundColor: CnColors.surface,
      body: async.when(
        loading: () => const _Loading(),
        error: (_, __) => _Failure(
          onRetry: () => ref.invalidate(listingDetailProvider(listingId)),
        ),
        data: (listing) => _ListingView(listing: listing, now: clock()),
      ),
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) => const Column(
        children: [
          _TopButtons(favourite: null),
          Expanded(
            child: Center(child: CircularProgressIndicator(color: CnColors.primary)),
          ),
        ],
      );
}

class _Failure extends StatelessWidget {
  const _Failure({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          const _TopButtons(favourite: null),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(CnSpace.margin),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Symbols.cloud_off, size: 48, color: CnColors.outline),
                  const SizedBox(height: 12),
                  Text(
                    'We could not load this deal',
                    textAlign: TextAlign.center,
                    style: CnText.headlineMd.copyWith(color: CnColors.primary),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'It may have been removed, or your connection dropped.',
                    textAlign: TextAlign.center,
                    style: CnText.bodyMd.copyWith(
                      color: CnColors.onSurfaceVariant,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                  const SizedBox(height: 20),
                  CnButton.cta(label: 'Try again', onPressed: onRetry),
                ],
              ),
            ),
          ),
        ],
      );
}

/// Back, share and heart floating over the top (and used alone on loading).
class _TopButtons extends StatelessWidget {
  const _TopButtons({
    required this.favourite,
    this.onShare,
    this.onFavourite,
  });

  /// null hides the heart (nothing loaded yet).
  final bool? favourite;
  final VoidCallback? onShare;
  final VoidCallback? onFavourite;

  @override
  Widget build(BuildContext context) {
    Widget circle(IconData icon, String label, VoidCallback? tap,
            {Color color = CnColors.primary, bool fill = false}) =>
        Semantics(
          button: true,
          label: label,
          excludeSemantics: true,
          onTap: tap,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: tap,
            child: SizedBox(
              width: 48,
              height: 48,
              child: Center(
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(
                    color: Color(0xE6FFFFFF),
                    shape: BoxShape.circle,
                    boxShadow: CnShadow.md,
                  ),
                  child: Icon(icon, size: 24, fill: fill ? 1 : 0, color: color),
                ),
              ),
            ),
          ),
        );

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        child: Row(
          children: [
            circle(Symbols.arrow_back, 'Go back', () {
              context.canPop() ? context.pop() : context.go('/home');
            }),
            const Spacer(),
            if (onShare != null) circle(Symbols.share, 'Share this deal', onShare),
            if (favourite != null)
              circle(
                Symbols.favorite,
                favourite! ? 'Remove from favourites' : 'Save to favourites',
                onFavourite,
                color: favourite! ? CnColors.error : CnColors.primary,
                fill: favourite!,
              ),
          ],
        ),
      ),
    );
  }
}

class _ListingView extends ConsumerStatefulWidget {
  const _ListingView({required this.listing, required this.now});

  final Listing listing;
  final DateTime now;

  @override
  ConsumerState<_ListingView> createState() => _ListingViewState();
}

class _ListingViewState extends ConsumerState<_ListingView> {
  int _qty = 1;
  final _pages = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Listing get l => widget.listing;

  bool get _unavailable =>
      l.isSoldOut ||
      (l.status != null && const ['expired', 'inactive', 'deleted'].contains(l.status)) ||
      (l.endsAt != null && !l.endsAt!.isAfter(widget.now));

  void _share() {
    Share.share(
      '${l.title} from ${l.businessName} on ChopNow: surplus food at '
      '${formatRwf(l.offerPrice)}. ${AppLinks.website}',
    );
  }

  Future<void> _add() async {
    if (ref.read(authProvider) is! AuthAuthenticated) {
      await showGuestPrompt(context);
      return;
    }
    HapticFeedback.mediumImpact();
    final cart = ref.read(cartProvider.notifier);
    for (var i = 0; i < _qty; i++) {
      cart.addItem(l);
    }
    if (!mounted) return;
    await showAddedToCartSheet(context, listing: l, quantity: _qty);
  }

  @override
  Widget build(BuildContext context) {
    final favourite = ref.watch(favouriteIdsProvider).contains(l.id);
    final unavailable = _unavailable;
    final photos = l.photos;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              SizedBox(
                height: 320,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (photos.length > 1)
                      PageView.builder(
                        controller: _pages,
                        itemCount: photos.length,
                        onPageChanged: (i) => setState(() => _page = i),
                        itemBuilder: (_, i) => CnImage(photos[i]),
                      )
                    else
                      CnImage(l.firstPhoto),
                    if (unavailable) const ColoredBox(color: Color(0x8000281C)),
                    if (unavailable)
                      Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Symbols.block, size: 40, color: CnColors.cream),
                            const SizedBox(height: 4),
                            Text(
                              l.isSoldOut ? 'SOLD OUT TODAY' : 'NO LONGER AVAILABLE',
                              style: CnText.titleSm.copyWith(
                                color: CnColors.cream,
                                letterSpacing: 0.05 * 16,
                              ),
                            ),
                          ],
                        ),
                      ),
                    _TopButtons(
                      favourite: favourite,
                      onShare: _share,
                      onFavourite: () => toggleListingFavourite(context, ref, l),
                    ),
                    if (photos.length > 1)
                      Positioned(
                        bottom: 44,
                        left: 0,
                        right: 0,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (var i = 0; i < photos.length; i++)
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 150),
                                width: i == _page ? 18 : 6,
                                height: 6,
                                margin: const EdgeInsets.symmetric(horizontal: 2),
                                decoration: BoxDecoration(
                                  color: i == _page ? CnColors.secondaryContainer : Colors.white70,
                                  borderRadius: BorderRadius.circular(CnRadius.full),
                                ),
                              ),
                          ],
                        ),
                      ),
                    Positioned(
                      left: CnSpace.margin,
                      bottom: 44,
                      child: _CategoryTag(label: l.categoryLabel),
                    ),
                  ],
                ),
              ),
              Transform.translate(
                offset: const Offset(0, -32),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(CnSpace.margin, 24, CnSpace.margin, 16),
                  decoration: const BoxDecoration(
                    color: CnColors.surface,
                    borderRadius: BorderRadius.vertical(top: Radius.circular(CnRadius.xl)),
                    boxShadow: CnShadow.sm,
                  ),
                  child: unavailable ? _Unavailable(listing: l, now: widget.now) : _Details(
                    listing: l,
                    now: widget.now,
                    quantity: _qty,
                    onQuantity: (q) => setState(() => _qty = q),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (!unavailable)
          _BottomBar(listing: l, quantity: _qty, onAdd: _add),
      ],
    );
  }
}

class _CategoryTag extends StatelessWidget {
  const _CategoryTag({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: CnColors.primary.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(CnRadius.full),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Symbols.restaurant, size: 14, color: CnColors.secondaryContainer),
            const SizedBox(width: 6),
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

/// The shop line: initial, name (verified tick), area, rating.
class _ShopRow extends StatelessWidget {
  const _ShopRow({required this.listing});

  final Listing listing;

  double? get _rating {
    final r = listing.business?['rating'];
    if (r is Map) return (r['average'] as num?)?.toDouble();
    if (r is num) return r.toDouble();
    return listing.rating;
  }

  int? get _count {
    final r = listing.business?['rating'];
    if (r is Map) return (r['count'] as num?)?.toInt();
    return listing.reviewCount;
  }

  @override
  Widget build(BuildContext context) {
    final name = listing.businessName;
    final verified = (listing.business?['verification'] is Map &&
            (listing.business!['verification'] as Map)['status'] == 'verified') ||
        listing.business?['isVerified'] == true;
    final rating = _rating;
    final count = _count;
    final where = listing.areaLabel;
    final id = listing.businessId;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: id.isEmpty ? null : () => context.push('/business/$id/profile'),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: CnColors.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Text(
              name.isEmpty ? '?' : name[0].toUpperCase(),
              style: CnText.titleSm.copyWith(color: CnColors.secondaryContainer),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CnText.labelLg.copyWith(color: CnColors.primary),
                      ),
                    ),
                    if (verified) ...[
                      const SizedBox(width: 4),
                      const Icon(Symbols.verified, size: 16, fill: 1, color: CnColors.primaryContainer),
                    ],
                  ],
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
              ],
            ),
          ),
          if (rating != null && rating > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: CnColors.surfaceContainer,
                borderRadius: BorderRadius.circular(CnRadius.full),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Symbols.star, size: 16, fill: 1, color: CnColors.secondary),
                  const SizedBox(width: 4),
                  Text(rating.toStringAsFixed(1), style: CnText.labelSm.copyWith(color: CnColors.onSurface)),
                  if (count != null && count > 0)
                    Text(' ($count)', style: CnText.labelSm.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Details extends StatelessWidget {
  const _Details({
    required this.listing,
    required this.now,
    required this.quantity,
    required this.onQuantity,
  });

  final Listing listing;
  final DateTime now;
  final int quantity;
  final ValueChanged<int> onQuantity;

  @override
  Widget build(BuildContext context) {
    final l = listing;
    final ends = l.endsInLabel(now);
    final until = l.endsAt?.toLocal();
    String t(DateTime d) {
      final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
      final m = d.minute.toString().padLeft(2, '0');
      return '$h:$m ${d.hour < 12 ? 'am' : 'pm'}';
    }

    final hasDiscount = l.price > l.offerPrice;
    final window = l.pickupLabel?.replaceFirst('Pickup ', '');
    final km = l.distanceLabel;
    final allergens = l.allergens ?? const [];
    final co2 = l.co2Saved;

    Widget tile(IconData icon, String label, String value) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: CnColors.surfaceContainer,
              borderRadius: BorderRadius.circular(CnRadius.base),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 22, color: CnColors.primary),
                const SizedBox(height: 6),
                Text(label, style: CnText.labelSm.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w500)),
                Text(value, style: CnText.labelMd.copyWith(color: CnColors.onSurface)),
              ],
            ),
          ),
        );

    final tiles = <Widget>[
      if (window != null) tile(Symbols.shopping_bag, 'Pickup Window', window),
      tile(Symbols.near_me, 'Distance', km == null ? 'Location is off' : '$km away'),
      if (co2 != null && co2 > 0) tile(Symbols.eco, 'Impact', '$co2 kg CO2e'),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _ShopRow(listing: l),
        const SizedBox(height: 20),
        Text(l.title, style: CnText.displayMd.copyWith(color: CnColors.primary)),
        if (until != null) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: CnColors.tertiaryContainer.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(CnRadius.full),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Symbols.schedule, size: 18, color: CnColors.tertiary),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    ends == null
                        ? 'Available until ${t(until)}'
                        : 'Available until ${t(until)} • $ends',
                    style: CnText.labelMd.copyWith(color: CnColors.tertiary),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 4,
          children: [
            Text(formatRwf(l.offerPrice), style: CnText.displayMd.copyWith(color: CnColors.primary)),
            if (hasDiscount)
              Text(
                formatRwf(l.price),
                style: CnText.bodyLg.copyWith(
                  color: CnColors.onSurfaceVariant.withValues(alpha: 0.7),
                  decoration: TextDecoration.lineThrough,
                ),
              ),
            if (l.discountPercent > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                decoration: BoxDecoration(
                  color: CnColors.tertiary,
                  borderRadius: BorderRadius.circular(CnRadius.full),
                ),
                child: Text('-${l.discountPercent}% OFF', style: CnText.labelSm.copyWith(color: CnColors.onPrimary)),
              ),
          ],
        ),
        const SizedBox(height: 20),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < tiles.length; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                tiles[i],
              ],
            ],
          ),
        ),
        if (l.quantity > 0 && l.quantity <= 5) ...[
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: CnColors.surfaceContainer,
                borderRadius: BorderRadius.circular(CnRadius.full),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Symbols.local_fire_department, size: 18, color: CnColors.tertiary),
                  const SizedBox(width: 6),
                  Text('Only ${l.quantity} left', style: CnText.labelMd.copyWith(color: CnColors.tertiary)),
                ],
              ),
            ),
          ),
        ],
        if (l.description.trim().isNotEmpty) ...[
          const SizedBox(height: 20),
          Text('About this rescue', style: CnText.headlineMd.copyWith(color: CnColors.primary)),
          const SizedBox(height: 8),
          Text(
            l.description,
            style: CnText.bodyMd.copyWith(color: CnColors.onSurface, fontWeight: FontWeight.w400, height: 1.6),
          ),
        ],
        if (l.dietary.isNotEmpty) ...[
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final d in l.dietary)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: CnColors.surfaceContainer,
                    borderRadius: BorderRadius.circular(CnRadius.full),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Symbols.check_circle, size: 18, fill: 1, color: CnColors.primary),
                      const SizedBox(width: 4),
                      Text(dietaryLabel(d), style: CnText.labelMd.copyWith(color: CnColors.primary)),
                    ],
                  ),
                ),
            ],
          ),
        ],
        if (l.ingredients != null) ...[
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(CnSpace.md),
            decoration: BoxDecoration(
              color: CnColors.surfaceContainer,
              borderRadius: BorderRadius.circular(CnRadius.base),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Symbols.grocery, size: 20, color: CnColors.primary),
                    const SizedBox(width: 6),
                    Text('Ingredients', style: CnText.headlineMd.copyWith(color: CnColors.primary)),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  l.ingredients!,
                  style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400),
                ),
              ],
            ),
          ),
        ],
        if (allergens.isNotEmpty) ...[
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(CnSpace.md),
            decoration: BoxDecoration(
              color: CnColors.errorContainer,
              borderRadius: BorderRadius.circular(CnRadius.base),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Symbols.warning, size: 24, fill: 1, color: CnColors.onErrorContainer),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Allergen Notice', style: CnText.labelLg.copyWith(color: CnColors.onErrorContainer)),
                      Text(
                        'Contains ${allergens.join(', ')}. Ask the shop if you are unsure.',
                        style: CnText.bodyMd.copyWith(color: CnColors.onErrorContainer, fontWeight: FontWeight.w400),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),
        _QuantityBox(
          quantity: quantity,
          max: l.maxPerCart,
          limit: l.limitPerCustomer,
          onChanged: onQuantity,
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _QuantityBox extends StatelessWidget {
  const _QuantityBox({
    required this.quantity,
    required this.max,
    required this.onChanged,
    this.limit,
  });

  final int quantity;
  final int max;

  /// The limit per customer the shop set, if any.
  final int? limit;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget step(IconData icon, String label, bool enabled, VoidCallback tap) => Semantics(
          button: true,
          enabled: enabled,
          label: label,
          excludeSemantics: true,
          onTap: enabled ? tap : null,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: enabled ? tap : null,
            child: SizedBox(
              width: 44,
              height: 44,
              child: Center(
                child: Opacity(
                  opacity: enabled ? 1 : 0.4,
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(
                      color: CnColors.surfaceContainer,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, size: 20, color: CnColors.primary),
                  ),
                ),
              ),
            ),
          ),
        );

    return Container(
      padding: const EdgeInsets.all(CnSpace.md),
      decoration: BoxDecoration(
        color: CnColors.surfaceContainer,
        borderRadius: BorderRadius.circular(CnRadius.base),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Rescue Quantity', style: CnText.labelLg.copyWith(color: CnColors.primary)),
                Text(
                  limit != null && max == limit
                      ? 'Limit $limit per customer'
                      : (max == 1 ? 'Only 1 available' : '$max available'),
                  style: CnText.labelSm.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              color: CnColors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(CnRadius.full),
              boxShadow: CnShadow.sm,
            ),
            child: Row(
              children: [
                step(Symbols.remove, 'Decrease quantity', quantity > 1, () => onChanged(quantity - 1)),
                SizedBox(
                  width: 28,
                  child: Text(
                    '$quantity',
                    textAlign: TextAlign.center,
                    style: CnText.priceDisplay.copyWith(color: CnColors.primary),
                  ),
                ),
                step(Symbols.add, 'Increase quantity', quantity < max, () => onChanged(quantity + 1)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.listing, required this.quantity, required this.onAdd});

  final Listing listing;
  final int quantity;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final total = listing.offerPrice * quantity;
    final saved = (listing.price - listing.offerPrice) * quantity;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: CnColors.surface.withValues(alpha: 0.97),
        boxShadow: const [
          BoxShadow(color: Color(0x1A161410), offset: Offset(0, -8), blurRadius: 24),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(CnSpace.margin, 12, CnSpace.margin, 12),
          child: Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Total Price', style: CnText.labelSm.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w500)),
                  Text(formatRwf(total), style: CnText.priceDisplay.copyWith(color: CnColors.primary)),
                  if (saved > 0)
                    Text('Save ${formatRwf(saved)}', style: CnText.labelSm.copyWith(color: CnColors.secondary)),
                ],
              ),
              const SizedBox(width: 16),
              Expanded(
                child: CnButton.cta(
                  label: 'Add to cart',
                  leading: Symbols.shopping_bag,
                  shadow: CnShadow.md,
                  onPressed: onAdd,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Sold out / over ───────────────────────────────────────────────────────────
class _Unavailable extends ConsumerWidget {
  const _Unavailable({required this.listing, required this.now});

  final Listing listing;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = listing;
    final key = l.category;
    final similar = (ref.watch(listingsProvider).valueOrNull ?? const [])
        .map((e) => Listing.fromJson(e as Map<String, dynamic>))
        .where((o) => o.id != l.id && !o.isSoldOut && (key == null || o.category == key))
        .take(2)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: CnColors.surfaceContainer,
            borderRadius: BorderRadius.circular(CnRadius.full),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Symbols.storefront, size: 18, color: CnColors.onSurfaceVariant),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  l.businessName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(l.title, style: CnText.displayMd.copyWith(color: CnColors.primary)),
        const SizedBox(height: 8),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          children: [
            Text(
              formatRwf(l.offerPrice),
              style: CnText.priceDisplay.copyWith(
                color: CnColors.onSurfaceVariant,
                decoration: TextDecoration.lineThrough,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              decoration: BoxDecoration(
                color: CnColors.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(CnRadius.full),
              ),
              child: Text('All Rescued', style: CnText.labelSm.copyWith(color: CnColors.onSurfaceVariant)),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(CnSpace.md),
          decoration: BoxDecoration(
            color: CnColors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(CnRadius.base),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Symbols.notifications_active, size: 24, color: CnColors.secondary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'This surplus item is no longer available',
                      style: CnText.labelLg.copyWith(color: CnColors.primary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l.isSoldOut
                          ? 'This item is sold out for today.'
                          : 'The pickup window for this item has ended.',
                      style: CnText.bodyMd.copyWith(
                        color: CnColors.onSurfaceVariant,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (l.isSoldOut && !(l.endsAt != null && l.endsAt!.isBefore(now))) ...[
          const SizedBox(height: 12),
          _NotifyMeButton(listingId: l.id),
        ],
        if (similar.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text('Similar surplus ${l.categoryLabel.toLowerCase()} items nearby',
              style: CnText.headlineMd.copyWith(color: CnColors.primary)),
          Text(
            'Fresh in Kigali, ready for rescue today',
            style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400),
          ),
          const SizedBox(height: 12),
          for (final o in similar) ...[
            CnNearbyCard(
              listing: o,
              onTap: () => context.push('/listings/${o.id}'),
              onAdd: () => addListingToCart(context, ref, o),
            ),
            const SizedBox(height: 12),
          ],
        ],
        const SizedBox(height: 8),
        CnButton.outlined(
          label: 'Browse more ${l.categoryLabel.toLowerCase()} items',
          leading: Symbols.bakery_dining,
          onPressed: () {
            final chip = kCategoryChips.where((c) => c.key == l.category);
            chip.isEmpty
                ? context.go('/browse')
                : context.push('/browse/category', extra: chip.first.label);
          },
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}

/// A short label for a dietary tag.
String dietaryLabel(String tag) => switch (tag) {
      'vegetarian' => 'Vegetarian',
      'vegan' => 'Vegan',
      'halal' => 'Halal',
      'gluten-free' => 'Gluten-free',
      _ => tag,
    };

/// "Notify me when this is available again": asks the server to tell the
/// person once, when the deal is back. Tap again to stop waiting.
class _NotifyMeButton extends ConsumerStatefulWidget {
  const _NotifyMeButton({required this.listingId});

  final String listingId;

  @override
  ConsumerState<_NotifyMeButton> createState() => _NotifyMeButtonState();
}

class _NotifyMeButtonState extends ConsumerState<_NotifyMeButton> {
  bool _busy = false;
  String? _error;

  Future<void> _toggle(bool waiting) async {
    if (ref.read(authProvider) is! AuthAuthenticated) {
      showGuestPrompt(context, title: 'Log in to get notified');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (waiting) {
        await ApiClient.instance.delete(AppEndpoints.notifyMe(widget.listingId));
      } else {
        await ApiClient.instance.post(AppEndpoints.notifyMe(widget.listingId));
      }
      HapticFeedback.selectionClick();
      ref.invalidate(notifyMeProvider(widget.listingId));
      await ref.read(notifyMeProvider(widget.listingId).future);
    } catch (e) {
      if (mounted) setState(() => _error = ApiException.fromDioError(e).message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final waiting = ref.watch(notifyMeProvider(widget.listingId)).valueOrNull ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CnButton.filled(
          label: waiting ? 'We will notify you' : 'Notify me when this is available again',
          height: 52,
          background: CnColors.surfaceContainerLowest,
          foreground: CnColors.tertiaryContainer,
          shadow: CnShadow.sm,
          leading: waiting ? Symbols.check_circle : Symbols.add_alert,
          loading: _busy,
          onPressed: _busy ? null : () => _toggle(waiting),
        ),
        if (waiting)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Tap again to stop waiting.',
              textAlign: TextAlign.center,
              style: CnText.labelSm.copyWith(
                  color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w500),
            ),
          ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(_error!,
                textAlign: TextAlign.center,
                style: CnText.labelMd.copyWith(color: CnColors.error)),
          ),
      ],
    );
  }
}
