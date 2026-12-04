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
import '../../core/providers/listings_provider.dart'
    show listingDetailProvider, notifyMeProvider;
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
/// is sold out or over): a full-width photo gallery with back / share / save
/// on top, then the price and savings, the key facts (pickup window, distance,
/// stock, how it is collected), the shop, the product details, how pickup
/// works, the impact and similar deals. A sticky bar holds the quantity, the
/// total, "Add to cart" and "Buy now".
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
  Widget build(BuildContext context) => Column(
        children: [
          _PlainTopBar(),
          const Expanded(
            child: Center(
                child: CircularProgressIndicator(color: CnColors.primary)),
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
          _PlainTopBar(),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(CnSpace.margin),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Symbols.cloud_off,
                      size: 48, color: CnColors.outline),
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

/// A round control sitting on a photo.
class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.fill = false,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool fill;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Color(0x33000000),
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ],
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
  }
}

void _goBack(BuildContext context) {
  context.canPop() ? context.pop() : context.go('/home');
}

/// The back button alone, on the loading and error pages (no photo yet).
class _PlainTopBar extends StatelessWidget {
  @override
  Widget build(BuildContext context) => SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
          child: Align(
            alignment: Alignment.centerLeft,
            child: _RoundButton(
              icon: Symbols.arrow_back,
              label: 'Go back',
              onTap: () => _goBack(context),
            ),
          ),
        ),
      );
}

/// Back on the left, share and save on the right, floating on the photo.
class _PhotoControls extends StatelessWidget {
  const _PhotoControls({
    required this.favourite,
    required this.onShare,
    required this.onFavourite,
  });

  final bool favourite;
  final VoidCallback onShare;
  final VoidCallback onFavourite;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _RoundButton(
              icon: Symbols.arrow_back,
              label: 'Go back',
              onTap: () => _goBack(context),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _RoundButton(
                  icon: Symbols.share,
                  label: 'Share this deal',
                  onTap: onShare,
                ),
                const SizedBox(width: 10),
                _RoundButton(
                  icon: Symbols.favorite,
                  label: favourite
                      ? 'Remove from favourites'
                      : 'Save to favourites',
                  onTap: onFavourite,
                  fill: favourite,
                  color: favourite ? CnColors.tertiaryContainer : null,
                ),
              ],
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
      (l.status != null &&
          const ['expired', 'inactive', 'deleted'].contains(l.status)) ||
      (l.endsAt != null && !l.endsAt!.isAfter(widget.now));

  void _share() {
    Share.share(
      '${l.title} from ${l.businessName} on ChopNow: surplus food at '
      '${formatRwf(l.offerPrice)}. ${AppLinks.website}',
    );
  }

  /// Puts [_qty] in the cart. False when the person is signed out (they are
  /// asked to log in instead).
  Future<bool> _put() async {
    if (ref.read(authProvider) is! AuthAuthenticated) {
      await showGuestPrompt(context);
      return false;
    }
    HapticFeedback.mediumImpact();
    final cart = ref.read(cartProvider.notifier);
    for (var i = 0; i < _qty; i++) {
      cart.addItem(l);
    }
    return true;
  }

  Future<void> _add() async {
    if (!await _put() || !mounted) return;
    await showAddedToCartSheet(context, listing: l, quantity: _qty);
  }

  Future<void> _buyNow() async {
    if (!await _put() || !mounted) return;
    context.push('/cart');
  }

  void _browseMore() {
    final chip = kCategoryChips.where((c) => c.key == l.category);
    chip.isEmpty
        ? context.go('/browse')
        : context.push('/browse/category', extra: chip.first.label);
  }

  @override
  Widget build(BuildContext context) {
    final favourite = ref.watch(favouriteIdsProvider).contains(l.id);
    final unavailable = _unavailable;
    final photos = l.photos;
    final media = MediaQuery.of(context);
    final heroHeight =
        (media.size.width * 0.86).clamp(260.0, 400.0) + media.padding.top;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              SizedBox(
                height: heroHeight,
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
                          : CnImage(l.firstPhoto, iconSize: 56),
                    ),
                    // Keeps the white controls readable on a bright photo.
                    const IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0x66000000), Color(0x00000000)],
                            stops: [0, 0.35],
                          ),
                        ),
                      ),
                    ),
                    if (unavailable)
                      IgnorePointer(
                        child: Container(
                          color: const Color(0xB30B3B2C),
                          alignment: Alignment.center,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Symbols.block,
                                  size: 40, color: CnColors.cream),
                              const SizedBox(height: 6),
                              Text(
                                l.isSoldOut
                                    ? 'SOLD OUT TODAY'
                                    : 'NO LONGER AVAILABLE',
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
                      ),
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: _PhotoControls(
                        favourite: favourite,
                        onShare: _share,
                        onFavourite: () =>
                            toggleListingFavourite(context, ref, l),
                      ),
                    ),
                    if (l.discountPercent > 0 && !unavailable)
                      Positioned(
                        left: 20,
                        bottom: 44,
                        child: CnDiscountBadge(listing: l),
                      ),
                    if (photos.length > 1) ...[
                      Positioned(
                        right: 20,
                        bottom: 40,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0x99000000),
                            borderRadius: BorderRadius.circular(CnRadius.full),
                          ),
                          child: Text(
                            '${_page + 1} / ${photos.length}',
                            style: CnText.monoCustom(
                              size: 11,
                              line: 14,
                              tracking: 0.04,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: 44,
                        left: 0,
                        right: 0,
                        child: IgnorePointer(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              for (var i = 0; i < photos.length; i++)
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 150),
                                  width: i == _page ? 18 : 6,
                                  height: 6,
                                  margin:
                                      const EdgeInsets.symmetric(horizontal: 2),
                                  decoration: BoxDecoration(
                                    color: i == _page
                                        ? CnColors.secondaryContainer
                                        : Colors.white70,
                                    borderRadius:
                                        BorderRadius.circular(CnRadius.full),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Transform.translate(
                offset: const Offset(0, -28),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
                  decoration: const BoxDecoration(
                    color: CnColors.surface,
                    borderRadius: BorderRadius.vertical(
                        top: Radius.circular(CnRadius.xl)),
                  ),
                  child: unavailable
                      ? _Unavailable(listing: l, now: widget.now)
                      : _Details(listing: l, now: widget.now),
                ),
              ),
            ],
          ),
        ),
        if (unavailable)
          _UnavailableBar(onBrowse: _browseMore)
        else
          _BottomBar(
            listing: l,
            quantity: _qty,
            onQuantity: (q) => setState(() => _qty = q),
            onAdd: _add,
            onBuyNow: _buyNow,
          ),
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
            (listing.business!['verification'] as Map)['status'] ==
                'verified') ||
        listing.business?['isVerified'] == true;
    final rating = _rating;
    final count = _count;
    final id = listing.businessId;

    return Semantics(
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap:
              id.isEmpty ? null : () => context.push('/business/$id/profile'),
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
                      if (listing.areaLabel != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Row(
                            children: [
                              const Icon(
                                Symbols.location_on,
                                size: 16,
                                color: CnColors.onSurfaceVariant,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  listing.areaLabel!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: CnText.bodyMd.copyWith(
                                      color: CnColors.onSurfaceVariant),
                                ),
                              ),
                            ],
                          ),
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
        ));
  }
}

// ── Shared building blocks ───────────────────────────────────────────────────

/// "ABOUT THIS RESCUE": an Anton section heading.
class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Semantics(
          header: true,
          child: Text(
            text.toUpperCase(),
            style: CnText.antonCustom(
              size: 24,
              line: 28,
              color: CnColors.primaryContainer,
            ),
          ),
        ),
      );
}

/// A white hairline card.
class _Card extends StatelessWidget {
  const _Card({required this.child, this.padding = const EdgeInsets.all(16)});

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(
          color: CnColors.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(CnRadius.lg),
          border: Border.all(color: CnColors.outlineVariant),
        ),
        child: child,
      );
}

/// One key fact: an icon, a mono label and the value.
class _FactTile extends StatelessWidget {
  const _FactTile(
      {required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: CnColors.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(CnRadius.lg),
          border: Border.all(color: CnColors.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 22, color: CnColors.primaryContainer),
            const SizedBox(height: 8),
            Text(
              label.toUpperCase(),
              style: CnText.monoCustom(
                size: 10,
                line: 14,
                tracking: 0.14,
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
      );
}

/// Facts laid out two to a row, equal heights.
class _FactGrid extends StatelessWidget {
  const _FactGrid(this.tiles);

  final List<_FactTile> tiles;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < tiles.length; i += 2) {
      final pair = tiles.skip(i).take(2).toList();
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: pair[0]),
              const SizedBox(width: 12),
              Expanded(
                  child: pair.length > 1 ? pair[1] : const SizedBox.shrink()),
            ],
          ),
        ),
      );
      if (i + 2 < tiles.length) rows.add(const SizedBox(height: 12));
    }
    return Column(children: rows);
  }
}

/// "Wed 30 Sep, 10:36 to 11:36pm" for a listing, or null with no window.
String? _windowText(Listing l, DateTime now) {
  final sentence = l.pickupSentence(now)?.replaceFirst('Pickup ', '');
  if (sentence == null) return null;
  return sentence[0].toUpperCase() + sentence.substring(1);
}

/// The "Product details" card: only rows the shop filled in.
class _ProductDetails extends StatelessWidget {
  const _ProductDetails({required this.listing, required this.now});

  final Listing listing;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l = listing;
    final nutrition = <String>[
      // A shop that leaves these at 0 has not filled them in; "0 kcal" would
      // read as a claim, so only real (positive) values are shown.
      if (l.calories != null && l.calories! > 0) '${l.calories} kcal',
      if (l.protein != null && l.protein! > 0) '${_trim(l.protein!)} g protein',
      if (l.carbs != null && l.carbs! > 0) '${_trim(l.carbs!)} g carbs',
      if (l.fats != null && l.fats! > 0) '${_trim(l.fats!)} g fat',
    ];
    final rows = <Widget>[
      _DetailRow(
          label: 'Category',
          value: l.categoryLabel == 'Bakery'
              ? 'Bakery & Breads'
              : l.categoryLabel),
      if (l.dietary.isNotEmpty)
        _DetailRow(
            label: 'Dietary', value: l.dietary.map(dietaryLabel).join(', ')),
      if (l.ingredients != null)
        _DetailRow(label: 'Ingredients', value: l.ingredients!),
      if (l.allergens != null && l.allergens!.isNotEmpty)
        _DetailRow(label: 'Contains', value: l.allergens!.join(', ')),
      if (nutrition.isNotEmpty)
        _DetailRow(label: 'Nutrition', value: nutrition.join(' · ')),
      if (l.limitPerCustomer != null && l.limitPerCustomer! <= l.quantity)
        _DetailRow(label: 'Limit', value: '${l.limitPerCustomer} per customer'),
    ];
    return _Card(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0)
              const Divider(
                  height: 1, thickness: 1, color: CnColors.outlineVariant),
            rows[i],
          ],
        ],
      ),
    );
  }

  static String _trim(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 112,
              child: Text(
                label,
                style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
              ),
            ),
            Expanded(
              child: Text(
                value,
                style: CnText.bodySemibold
                    .copyWith(color: CnColors.primaryContainer),
              ),
            ),
          ],
        ),
      );
}

/// The three steps from reserving to eating.
class _HowItWorks extends StatelessWidget {
  const _HowItWorks({required this.delivery});

  final bool delivery;

  @override
  Widget build(BuildContext context) {
    final steps = <(IconData, String, String)>[
      (
        Symbols.shopping_bag,
        'Reserve it',
        'Add it to your cart and pay with MTN MoMo or Airtel Money.'
      ),
      (
        delivery ? Symbols.two_wheeler : Symbols.schedule,
        delivery ? 'Collect or get it delivered' : 'Collect it in the window',
        delivery
            ? 'Pick it up during the pickup window, or choose delivery at checkout.'
            : 'Go to the shop during the pickup window shown above.',
      ),
      (
        Symbols.qr_code_2,
        'Show your code',
        'Give the shop your 6-character pickup code or QR, then enjoy.'
      ),
    ];
    return _Card(
      child: Column(
        children: [
          for (var i = 0; i < steps.length; i++) ...[
            if (i > 0) const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: const BoxDecoration(
                    color: CnColors.secondaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(steps[i].$1,
                      size: 20, color: CnColors.primaryContainer),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        steps[i].$2,
                        style: CnText.titleSm
                            .copyWith(color: CnColors.primaryContainer),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        steps[i].$3,
                        style: CnText.bodyMd
                            .copyWith(color: CnColors.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// "Rescuing this saves about 2 kg CO2e" on a Moringa strip.
class _ImpactStrip extends StatelessWidget {
  const _ImpactStrip({required this.co2});

  final int co2;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: CnColors.forest,
          borderRadius: BorderRadius.circular(CnRadius.lg),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(
                color: CnColors.secondaryContainer,
                shape: BoxShape.circle,
              ),
              child: const Icon(Symbols.eco,
                  size: 24, fill: 1, color: CnColors.forest),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Saves about $co2 kg CO2e',
                    style: CnText.titleSm
                        .copyWith(color: CnColors.inverseOnSurface),
                  ),
                  Text(
                    'Food rescued is food that is not wasted.',
                    style: CnText.bodyMd
                        .copyWith(color: CnColors.onPrimaryContainer),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}

/// Other live deals (same category first) under the product.
class _SimilarDeals extends ConsumerWidget {
  const _SimilarDeals({required this.listing, required this.now, this.title});

  final Listing listing;
  final DateTime now;
  final String? title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = listing;
    final all = (ref.watch(listingsProvider).valueOrNull ?? const [])
        .map((e) => Listing.fromJson(e as Map<String, dynamic>))
        .where((o) =>
            o.id != l.id &&
            !o.isSoldOut &&
            (o.endsAt == null || o.endsAt!.isAfter(now)))
        .toList();
    all.sort((a, b) {
      int score(Listing o) =>
          (o.category == l.category ? 2 : 0) +
          (o.businessId == l.businessId ? 1 : 0);
      return score(b).compareTo(score(a));
    });
    final shown = all.take(3).toList();
    if (shown.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 28),
        _SectionTitle(title ?? 'You may also like'),
        for (final o in shown) ...[
          CnNearbyCard(
            listing: o,
            now: now,
            onTap: () => context.push('/listings/${o.id}'),
            onAdd: () => addListingToCart(context, ref, o),
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}

// ── Available product ────────────────────────────────────────────────────────
class _Details extends StatelessWidget {
  const _Details({required this.listing, required this.now});

  final Listing listing;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l = listing;
    final hasDiscount = l.price > l.offerPrice;
    final window = _windowText(l, now);
    final km = l.distanceLabel;
    final allergens = l.allergens ?? const [];
    final co2 = l.co2Saved;

    Widget pill(String text,
            {required Color fill, Color? textColor, IconData? icon}) =>
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(CnRadius.full),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon,
                    size: 16, color: textColor ?? CnColors.primaryContainer),
                const SizedBox(width: 4),
              ],
              Text(
                text,
                style: CnText.custom(
                  size: 13,
                  line: 18,
                  weight: FontWeight.w600,
                  color: textColor ?? CnColors.primaryContainer,
                ),
              ),
            ],
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            pill(
              l.categoryLabel == 'Bakery' ? 'Bakery & Breads' : l.categoryLabel,
              fill: CnColors.surfaceContainerHigh,
            ),
            if (l.quantity > 0 && l.quantity <= 5)
              pill('Only ${l.quantity} left',
                  fill: CnColors.tertiaryContainer, textColor: Colors.white),
            if (l.offersDelivery)
              pill('Delivery available',
                  fill: CnColors.secondaryFixed, icon: Symbols.two_wheeler),
            for (final d in l.dietary)
              pill(dietaryLabel(d),
                  fill: CnColors.primaryFixed, icon: Symbols.eco),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          l.title.toUpperCase(),
          style: CnText.antonCustom(
            size: 34,
            line: 36,
            color: CnColors.primaryContainer,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: 12,
          runSpacing: 6,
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
            if (hasDiscount)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: pill(
                  'You save ${formatRwf(l.price - l.offerPrice)}',
                  fill: CnColors.tertiaryFixed,
                  textColor: CnColors.tertiary,
                ),
              ),
          ],
        ),
        const SizedBox(height: 18),
        _FactGrid([
          if (window != null)
            _FactTile(
                icon: Symbols.schedule, label: 'Pickup window', value: window),
          _FactTile(
            icon: Symbols.location_on,
            label: 'Distance',
            value: km ?? 'Location is off',
          ),
          _FactTile(
            icon: Symbols.inventory_2,
            label: 'Available',
            value: l.quantity == 1 ? 'Only 1 left' : '${l.quantity} left',
          ),
          _FactTile(
            icon: l.offersDelivery ? Symbols.two_wheeler : Symbols.storefront,
            label: 'Collection',
            value: l.offersDelivery ? 'Pickup or delivery' : 'Pickup in store',
          ),
        ]),
        const SizedBox(height: 14),
        _ShopRow(listing: l),
        if (l.description.trim().isNotEmpty) ...[
          const SizedBox(height: 26),
          const _SectionTitle('About this rescue'),
          Text(
            l.description,
            style: CnText.bodyLg.copyWith(color: CnColors.onSurfaceVariant),
          ),
        ],
        const SizedBox(height: 26),
        const _SectionTitle('Product details'),
        _ProductDetails(listing: l, now: now),
        if (allergens.isNotEmpty) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: CnColors.secondaryFixed,
              borderRadius: BorderRadius.circular(CnRadius.lg),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Symbols.warning,
                  size: 22,
                  fill: 1,
                  color: CnColors.secondary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Allergen notice: contains ${allergens.join(', ')}. '
                    'Ask the shop if you are unsure.',
                    style: CnText.bodyMd.copyWith(
                      color: CnColors.onSecondaryFixed,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 26),
        const _SectionTitle('How it works'),
        _HowItWorks(delivery: l.offersDelivery),
        if (co2 != null && co2 > 0) ...[
          const SizedBox(height: 14),
          _ImpactStrip(co2: co2),
        ],
        _SimilarDeals(listing: l, now: now),
        const SizedBox(height: 12),
      ],
    );
  }
}

// ── Bottom bars ──────────────────────────────────────────────────────────────

/// The sticky bar: quantity and total on top, "Add to cart" and "Buy now" below.
class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.listing,
    required this.quantity,
    required this.onQuantity,
    required this.onAdd,
    required this.onBuyNow,
  });

  final Listing listing;
  final int quantity;
  final ValueChanged<int> onQuantity;
  final VoidCallback onAdd;
  final VoidCallback onBuyNow;

  @override
  Widget build(BuildContext context) {
    final total = listing.offerPrice * quantity;
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: CnColors.surfaceContainerLowest,
        border: Border(top: BorderSide(color: CnColors.outlineVariant)),
        boxShadow: [
          BoxShadow(
              color: Color(0x14000000), blurRadius: 12, offset: Offset(0, -2)),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  _QuantityStepper(
                    quantity: quantity,
                    max: listing.maxPerCart,
                    onChanged: onQuantity,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          quantity > 1 ? 'TOTAL FOR $quantity' : 'TOTAL PRICE',
                          style: CnText.monoCustom(
                            size: 10,
                            line: 14,
                            tracking: 0.2,
                            color: CnColors.onSurfaceVariant,
                          ),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            formatRwf(total),
                            style: CnText.antonCustom(
                              size: 28,
                              line: 30,
                              color: CnColors.primaryContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (listing.limitPerCustomer != null &&
                  listing.maxPerCart == listing.limitPerCustomer)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Limit ${listing.limitPerCustomer} per customer',
                      style: CnText.labelMd.copyWith(
                          color: quantity >= listing.maxPerCart
                              ? CnColors.tertiary
                              : CnColors.onSurfaceVariant),
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              if (listing.shopPaused) ...[
                Semantics(
                  liveRegion: true,
                  child: Text(
                    '${listing.businessName.isEmpty ? 'This shop' : listing.businessName} '
                    'is not taking new orders right now.',
                    textAlign: TextAlign.center,
                    style: CnText.labelMd
                        .copyWith(color: CnColors.tertiary),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Row(
                children: [
                  Expanded(
                    child: CnButton.outlined(
                      label: 'Add to cart',
                      leading: Symbols.add_shopping_cart,
                      height: 52,
                      onPressed: listing.shopPaused ? null : onAdd,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: CnButton.cta(
                      label: 'Buy now',
                      trailing: Symbols.arrow_forward,
                      onPressed: listing.shopPaused ? null : onBuyNow,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuantityStepper extends StatelessWidget {
  const _QuantityStepper({
    required this.quantity,
    required this.max,
    required this.onChanged,
  });

  final int quantity;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget step(Key key, IconData icon, String label, bool enabled,
            VoidCallback tap) =>
        Semantics(
          key: key,
          button: true,
          enabled: enabled,
          label: label,
          excludeSemantics: true,
          onTap: enabled ? tap : null,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: enabled
                ? () {
                    HapticFeedback.selectionClick();
                    tap();
                  }
                : null,
            child: SizedBox(
              width: 48,
              height: 48,
              child: Opacity(
                opacity: enabled ? 1 : 0.35,
                child: Icon(icon, size: 22, color: CnColors.primaryContainer),
              ),
            ),
          ),
        );

    return Container(
      decoration: BoxDecoration(
        color: CnColors.surface,
        borderRadius: BorderRadius.circular(CnRadius.full),
        border: Border.all(color: CnColors.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          step(const Key('qty-minus'), Symbols.remove, 'Decrease quantity',
              quantity > 1, () => onChanged(quantity - 1)),
          Semantics(
            label: 'Quantity $quantity',
            excludeSemantics: true,
            child: SizedBox(
              width: 32,
              child: Text(
                '$quantity',
                textAlign: TextAlign.center,
                style: CnText.antonCustom(
                  size: 26,
                  line: 30,
                  color: CnColors.primaryContainer,
                ),
              ),
            ),
          ),
          step(const Key('qty-plus'), Symbols.add, 'Increase quantity',
              quantity < max, () => onChanged(quantity + 1)),
        ],
      ),
    );
  }
}

/// The bar on a sold-out or ended deal: one clear way onward.
class _UnavailableBar extends StatelessWidget {
  const _UnavailableBar({required this.onBrowse});

  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
          color: CnColors.surfaceContainerLowest,
          border: Border(top: BorderSide(color: CnColors.outlineVariant)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: CnButton.cta(
              label: 'Browse more deals',
              trailing: Symbols.arrow_forward,
              onPressed: onBrowse,
            ),
          ),
        ),
      );
}

// ── Sold out / over ───────────────────────────────────────────────────────────
class _Unavailable extends StatelessWidget {
  const _Unavailable({required this.listing, required this.now});

  final Listing listing;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l = listing;
    final ended = !l.isSoldOut;
    final window = _windowText(l, now);
    final canNotify =
        l.isSoldOut && !(l.endsAt != null && l.endsAt!.isBefore(now));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: CnColors.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(CnRadius.full),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(ended ? Symbols.event_busy : Symbols.block,
                      size: 16, color: CnColors.onSurfaceVariant),
                  const SizedBox(width: 6),
                  Text(
                    ended ? 'Pickup ended' : 'All rescued',
                    style: CnText.labelMd
                        .copyWith(color: CnColors.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          l.title.toUpperCase(),
          style: CnText.antonCustom(
            size: 34,
            line: 36,
            color: CnColors.primaryContainer,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          formatRwf(l.offerPrice),
          style: CnText.antonCustom(
            size: 30,
            line: 32,
            color: CnColors.outline,
          ).copyWith(decoration: TextDecoration.lineThrough),
        ),
        const SizedBox(height: 18),
        _Card(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Symbols.notifications_active,
                  size: 24, color: CnColors.secondary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'This surplus item is no longer available',
                      style: CnText.titleSm
                          .copyWith(color: CnColors.primaryContainer),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l.isSoldOut
                          ? 'This item is sold out for today.'
                          : window == null
                              ? 'The pickup window for this item has ended.'
                              : 'The pickup window for this item has ended ($window).',
                      style: CnText.bodyMd
                          .copyWith(color: CnColors.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (canNotify) ...[
          const SizedBox(height: 12),
          _NotifyMeButton(listingId: l.id),
        ],
        const SizedBox(height: 14),
        _ShopRow(listing: l),
        if (l.description.trim().isNotEmpty) ...[
          const SizedBox(height: 26),
          const _SectionTitle('About this rescue'),
          Text(
            l.description,
            style: CnText.bodyLg.copyWith(color: CnColors.onSurfaceVariant),
          ),
        ],
        _SimilarDeals(
          listing: l,
          now: now,
          title: 'Similar ${l.categoryLabel.toLowerCase()} deals nearby',
        ),
        const SizedBox(height: 12),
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

/// "Notify me when it is back": asks the server to tell the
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
        await ApiClient.instance
            .delete(AppEndpoints.notifyMe(widget.listingId));
      } else {
        await ApiClient.instance.post(AppEndpoints.notifyMe(widget.listingId));
      }
      HapticFeedback.selectionClick();
      ref.invalidate(notifyMeProvider(widget.listingId));
      await ref.read(notifyMeProvider(widget.listingId).future);
    } catch (e) {
      if (mounted) {
        setState(() => _error = ApiException.fromDioError(e).message);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final waiting =
        ref.watch(notifyMeProvider(widget.listingId)).valueOrNull ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CnButton.filled(
          label: waiting ? 'We will notify you' : 'Notify me when it is back',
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
                  color: CnColors.onSurfaceVariant,
                  fontWeight: FontWeight.w500),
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
