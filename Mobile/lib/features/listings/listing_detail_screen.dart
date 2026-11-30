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
import '../../ui/widgets/cn_logo.dart';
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
/// The controls on the product photo: back, logo pill, share and heart.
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
            {Color background = Colors.white, bool fill = false, Color? color}) =>
        Semantics(
          button: true,
          label: label,
          excludeSemantics: true,
          onTap: tap,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: tap,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: background,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 22,
                fill: fill ? 1 : 0,
                color: color ?? CnColors.primaryContainer,
              ),
            ),
          ),
        );

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
        child: SizedBox(
          height: 44,
          child: Row(
            children: [
              circle(Symbols.chevron_left, 'Go back', () {
                context.canPop() ? context.pop() : context.go('/home');
              }),
              Expanded(
                child: Center(
                  child: Container(
                    height: 44,
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: CnColors.forest,
                      borderRadius: BorderRadius.circular(CnRadius.full),
                    ),
                    child: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: CnLogoLockup(fontSize: 20, textColor: Colors.white),
                    ),
                  ),
                ),
              ),
              if (onShare != null)
                circle(Symbols.share, 'Share this deal', onShare),
              if (favourite != null) ...[
                const SizedBox(width: 8),
                circle(
                  Symbols.favorite,
                  favourite! ? 'Remove from favourites' : 'Save to favourites',
                  onFavourite,
                  background: CnColors.secondaryContainer,
                  fill: favourite!,
                ),
              ],
            ],
          ),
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
    final insetTop = MediaQuery.of(context).padding.top;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              SizedBox(
                height: 296 + insetTop,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(
                      color: CnColors.forest,
                      child: photos.length > 1
                          ? PageView.builder(
                              controller: _pages,
                              itemCount: photos.length,
                              onPageChanged: (i) => setState(() => _page = i),
                              itemBuilder: (_, i) => CnImage(photos[i]),
                            )
                          : CnImage(l.firstPhoto),
                    ),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0x59000000), Color(0x00000000)],
                          stops: [0, 0.4],
                        ),
                      ),
                    ),
                    if (unavailable) const ColoredBox(color: Color(0x990B3B2C)),
                    if (unavailable)
                      Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Symbols.block, size: 40, color: CnColors.cream),
                            const SizedBox(height: 4),
                            Text(
                              l.isSoldOut ? 'SOLD OUT TODAY' : 'NO LONGER AVAILABLE',
                              style: CnText.monoCustom(
                                size: 13,
                                line: 18,
                                tracking: 0.2,
                                color: CnColors.cream,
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
                    if (l.discountPercent > 0 && !unavailable)
                      Positioned(
                        left: 20,
                        bottom: 36,
                        child: CnDiscountBadge(listing: l),
                      ),
                  ],
                ),
              ),
              Transform.translate(
                offset: const Offset(0, -28),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
                  decoration: const BoxDecoration(
                    color: CnColors.surfaceContainerLowest,
                    borderRadius: BorderRadius.vertical(top: Radius.circular(CnRadius.xl)),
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

/// The shop card: initials, name (verified tick), rating, chevron.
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

  static String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    final letters = parts.take(2).map((p) => p[0]).join();
    return letters.isEmpty ? '?' : letters.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final name = listing.businessName;
    final verified = (listing.business?['verification'] is Map &&
            (listing.business!['verification'] as Map)['status'] == 'verified') ||
        listing.business?['isVerified'] == true;
    final rating = _rating;
    final count = _count;
    final id = listing.businessId;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: id.isEmpty ? null : () => context.push('/business/$id/profile'),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: CnColors.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(CnRadius.lg),
          border: Border.all(color: CnColors.outlineVariant),
        ),
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: CnColors.secondaryContainer,
                shape: BoxShape.circle,
              ),
              child: Text(
                _initials(name),
                style: CnText.antonCustom(
                  size: 22,
                  line: 24,
                  color: CnColors.primaryContainer,
                ),
              ),
            ),
            const SizedBox(width: 14),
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
                          style: CnText.headlineMd
                              .copyWith(color: CnColors.primaryContainer),
                        ),
                      ),
                      if (verified) ...[
                        const SizedBox(width: 4),
                        const Icon(
                          Symbols.verified,
                          size: 18,
                          fill: 1,
                          color: CnColors.primaryContainer,
                        ),
                      ],
                    ],
                  ),
                  if (rating != null && rating > 0)
                    Row(
                      children: [
                        const Icon(
                          Symbols.star,
                          size: 16,
                          fill: 1,
                          color: CnColors.secondaryContainer,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          rating.toStringAsFixed(1),
                          style: CnText.bodyMd
                              .copyWith(color: CnColors.primaryContainer),
                        ),
                        if (count != null && count > 0)
                          Text(
                            ' ($count)',
                            style: CnText.bodyMd
                                .copyWith(color: CnColors.onSurfaceVariant),
                          ),
                      ],
                    ),
                ],
              ),
            ),
            const Icon(
              Symbols.chevron_right,
              size: 24,
              color: CnColors.primaryContainer,
            ),
          ],
        ),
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
    final hasDiscount = l.price > l.offerPrice;
    final sentence = l.pickupSentence(now)?.replaceFirst('Pickup ', '').replaceFirst(',', '');
    final window = sentence == null
        ? null
        : sentence[0].toUpperCase() + sentence.substring(1);
    final km = l.distanceLabel;
    final allergens = l.allergens ?? const [];
    final co2 = l.co2Saved;

    Widget tile(IconData icon, String label, String value) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: CnColors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(CnRadius.lg),
              border: Border.all(color: CnColors.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 24, color: CnColors.primaryContainer),
                const SizedBox(height: 8),
                Text(
                  label.toUpperCase(),
                  style: CnText.monoCustom(
                    size: 10,
                    line: 14,
                    tracking: 0.16,
                    color: CnColors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: CnText.titleSm.copyWith(color: CnColors.primaryContainer),
                ),
              ],
            ),
          ),
        );

    Widget pill(String text, {Color? fill, bool outlined = false, IconData? icon}) =>
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: outlined ? CnColors.surfaceContainerLowest : fill,
            borderRadius: BorderRadius.circular(CnRadius.full),
            border: outlined ? Border.all(color: CnColors.outlineVariant) : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 16, color: CnColors.primaryContainer),
                const SizedBox(width: 4),
              ],
              Text(
                text,
                style: CnText.custom(
                  size: 14,
                  line: 18,
                  weight: FontWeight.w600,
                  color: CnColors.primaryContainer,
                ),
              ),
            ],
          ),
        );

    final tiles = <Widget>[
      if (window != null) tile(Symbols.schedule, 'Pickup window', window),
      tile(Symbols.location_on, 'Distance', km ?? 'Location is off'),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            pill(l.categoryLabel == 'Bakery' ? 'Bakery & Breads' : l.categoryLabel,
                fill: CnColors.surfaceContainerLow),
            if (l.quantity > 0 && l.quantity <= 5)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: CnColors.tertiaryContainer,
                  borderRadius: BorderRadius.circular(CnRadius.full),
                ),
                child: Text(
                  'Only ${l.quantity} left',
                  style: CnText.custom(
                    size: 14,
                    line: 18,
                    weight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          l.title.toUpperCase(),
          style: CnText.antonCustom(
            size: 38,
            line: 36,
            color: CnColors.primaryContainer,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: 12,
          runSpacing: 4,
          children: [
            Text(
              formatRwf(l.offerPrice),
              style: CnText.antonCustom(
                size: 36,
                line: 38,
                color: CnColors.primaryContainer,
              ),
            ),
            if (hasDiscount)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  formatRwf(l.price),
                  style: CnText.custom(
                    size: 15,
                    line: 20,
                    color: CnColors.onSurfaceVariant,
                  ).copyWith(decoration: TextDecoration.lineThrough),
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        _ShopRow(listing: l),
        const SizedBox(height: 14),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < tiles.length; i++) ...[
                if (i > 0) const SizedBox(width: 12),
                tiles[i],
              ],
            ],
          ),
        ),
        if (l.description.trim().isNotEmpty) ...[
          const SizedBox(height: 20),
          Text(
            'ABOUT THIS RESCUE',
            style: CnText.antonCustom(
              size: 26,
              line: 28,
              color: CnColors.primaryContainer,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            l.description,
            style: CnText.bodyLg.copyWith(color: CnColors.onSurfaceVariant),
          ),
        ],
        if (l.ingredients != null) ...[
          const SizedBox(height: 18),
          Text(
            'INGREDIENTS',
            style: CnText.antonCustom(
              size: 26,
              line: 28,
              color: CnColors.primaryContainer,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            l.ingredients!,
            style: CnText.bodyLg.copyWith(color: CnColors.onSurfaceVariant),
          ),
        ],
        if (allergens.isNotEmpty) ...[
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: CnColors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(CnRadius.md),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Symbols.help,
                  size: 24,
                  weight: 500,
                  color: CnColors.primaryContainer,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Allergen notice: contains ${allergens.join(', ')}. '
                    'Ask the shop if you are unsure.',
                    style: CnText.bodyLg
                        .copyWith(color: CnColors.primaryContainer),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final d in l.dietary) pill(dietaryLabel(d), outlined: true),
            if (l.limitPerCustomer != null && l.limitPerCustomer! <= l.quantity)
              pill('Limit ${l.limitPerCustomer} per customer',
                  fill: CnColors.surfaceContainerLow),
            if (co2 != null && co2 > 0)
              pill('Saves $co2 kg CO2e', fill: CnColors.secondaryContainer),
          ],
        ),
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
              width: 48,
              height: 48,
              child: Opacity(
                opacity: enabled ? 1 : 0.35,
                child: Icon(icon, size: 24, color: CnColors.primaryContainer),
              ),
            ),
          ),
        );

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Rescue Quantity',
                style: CnText.headlineMd.copyWith(color: CnColors.primaryContainer),
              ),
              Text(
                limit != null && max == limit
                    ? 'Limit $limit per customer'
                    : (max == 1 ? 'Only 1 available' : '$max available'),
                style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
              ),
            ],
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: CnColors.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(CnRadius.base),
            border: Border.all(color: CnColors.outlineVariant),
          ),
          child: Row(
            children: [
              step(Symbols.remove, 'Decrease quantity', quantity > 1, () => onChanged(quantity - 1)),
              SizedBox(
                width: 36,
                child: Text(
                  '$quantity',
                  textAlign: TextAlign.center,
                  style: CnText.antonCustom(
                    size: 30,
                    line: 34,
                    color: CnColors.primaryContainer,
                  ),
                ),
              ),
              step(Symbols.add, 'Increase quantity', quantity < max, () => onChanged(quantity + 1)),
            ],
          ),
        ),
      ],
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
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: CnColors.surfaceContainerLowest,
        border: Border(top: BorderSide(color: CnColors.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'TOTAL PRICE',
                    style: CnText.monoCustom(
                      size: 10,
                      line: 14,
                      tracking: 0.2,
                      color: CnColors.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    formatRwf(total),
                    style: CnText.antonCustom(
                      size: 28,
                      line: 30,
                      color: CnColors.primaryContainer,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 16),
              Expanded(
                child: CnButton.cta(
                  label: 'Add to cart',
                  trailing: Symbols.arrow_forward,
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
