import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_endpoints.dart';
import '../../core/models/business_model.dart';
import '../../core/models/listing_model.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/utils/app_links.dart';
import '../../core/utils/delivery_spot.dart';
import '../../core/utils/listing_display.dart';
import '../../core/utils/vendor_dashboard.dart' show kigaliTime;
import '../../core/utils/vendor_reviews.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_banner.dart';
import '../../ui/widgets/cn_button.dart';
import '../../ui/widgets/cn_image.dart';
import '../../ui/widgets/cn_listing_cards.dart';
import '../../ui/widgets/cn_logo.dart';
import '../home/discovery_header.dart';
import '../home/listing_actions.dart';

final businessProfileProvider =
    FutureProvider.family<Map<String, dynamic>, String>((ref, id) async {
  final res = await ApiClient.instance.get(AppEndpoints.businessById(id));
  final data = res.data;
  if (data is Map<String, dynamic>) {
    return (data['business'] ?? data['data'] ?? data) as Map<String, dynamic>;
  }
  return data as Map<String, dynamic>;
});

final businessListingsProvider =
    FutureProvider.family<List<dynamic>, String>((ref, id) async {
  final res = await ApiClient.instance.get(AppEndpoints.listingsByBusiness(id));
  final data = res.data;
  if (data is List) return data;
  if (data is Map) return (data['listings'] ?? data['data'] ?? []) as List;
  return [];
});

/// What customers wrote about a shop (newest 50). The server sends only reviews
/// an admin has not hidden, with customers as first name and last initial.
final businessReviewsProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, id) async {
  final res = await ApiClient.instance.get(
      '${AppEndpoints.reviews}/business/$id',
      queryParameters: {'limit': 50});
  final data = res.data;
  final list = data is Map ? data['reviews'] : data;
  return [
    for (final r in (list is List ? list : const []))
      if (r is Map) Map<String, dynamic>.from(r),
  ];
});

/// A shop's page (Stitch: "Vendor Store"): who they are, where, when to pick
/// up, and what is on offer now, with an "About" tab.
class BusinessProfileScreen extends ConsumerStatefulWidget {
  const BusinessProfileScreen({
    super.key,
    required this.businessId,
    this.clock = DateTime.now,
  });

  final String businessId;
  final DateTime Function() clock;

  @override
  ConsumerState<BusinessProfileScreen> createState() =>
      _BusinessProfileScreenState();
}

class _BusinessProfileScreenState extends ConsumerState<BusinessProfileScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final bizAsync = ref.watch(businessProfileProvider(widget.businessId));
    final listingsAsync =
        ref.watch(businessListingsProvider(widget.businessId));
    final now = widget.clock();

    return Scaffold(
      backgroundColor: CnColors.surface,
      body: bizAsync.when(
        loading: () => const Column(
          children: [
            DiscoveryHeader(title: '', back: true, showSearch: true),
            Expanded(
              child: Center(
                child: CircularProgressIndicator(color: CnColors.primary),
              ),
            ),
          ],
        ),
        error: (_, __) => Column(
          children: [
            const DiscoveryHeader(title: '', back: true, showSearch: true),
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
                      'We could not load this shop',
                      textAlign: TextAlign.center,
                      style:
                          CnText.headlineMd.copyWith(color: CnColors.primary),
                    ),
                    const SizedBox(height: 20),
                    CnButton.cta(
                      label: 'Try again',
                      onPressed: () => ref.invalidate(
                          businessProfileProvider(widget.businessId)),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        data: (raw) {
          final biz = Business.fromJson(raw);
          final listings = (listingsAsync.valueOrNull ?? const [])
              .map((e) => Listing.fromJson(e as Map<String, dynamic>))
              .where((l) =>
                  !l.isSoldOut && (l.endsAt == null || l.endsAt!.isAfter(now)))
              .toList();
          return Column(
            children: [
              Expanded(
                child: RefreshIndicator(
                  color: CnColors.primary,
                  onRefresh: () async {
                    ref.invalidate(businessProfileProvider(widget.businessId));
                    ref.invalidate(businessListingsProvider(widget.businessId));
                  },
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.zero,
                    children: [
                      _Hero(biz: biz, raw: raw, listings: listings, now: now),
                      if (!biz.acceptingOrders) ...[
                        const SizedBox(height: CnSpace.md),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: CnSpace.margin - 4),
                          child: CnBanner.info(
                              '${biz.name} is not taking new orders right now. '
                              'You can still look around and come back later.'),
                        ),
                      ],
                      const SizedBox(height: CnSpace.md),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: CnSpace.margin - 4),
                        child: _Tabs(
                          index: _tab,
                          count: listings.length,
                          reviews: biz.reviewCount ?? 0,
                          onChanged: (i) => setState(() => _tab = i),
                        ),
                      ),
                      const SizedBox(height: CnSpace.md),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                            CnSpace.margin - 4, 0, CnSpace.margin - 4, 32),
                        child: switch (_tab) {
                          0 => _Offers(
                              loading: listingsAsync.isLoading,
                              listings: listings,
                              now: now,
                            ),
                          1 => _Reviews(
                              businessId: widget.businessId,
                              now: now,
                            ),
                          _ => _About(biz: biz, raw: raw),
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ── Hero and shop card ────────────────────────────────────────────────────────
class _Hero extends StatelessWidget {
  const _Hero({
    required this.biz,
    required this.raw,
    required this.listings,
    required this.now,
  });

  final Business biz;
  final Map<String, dynamic> raw;
  final List<Listing> listings;
  final DateTime now;

  List<double>? get _coords {
    final c =
        raw['location'] is Map ? (raw['location'] as Map)['coordinates'] : null;
    if (c is List && c.length >= 2) {
      final list = c.map((e) => (e as num).toDouble()).toList();
      return shopLocationProblem(list) == null ? list : null;
    }
    return null;
  }

  String? get _nearest {
    final ds = listings.map((l) => l.distance).whereType<double>().toList();
    if (ds.isEmpty) return null;
    ds.sort();
    final d = ds.first;
    return d < 1
        ? '${(d * 1000).round()} m away'
        : '${d.toStringAsFixed(1)} km away';
  }

  void _directions() {
    final c = _coords;
    AppLinks.openDirections(
      lat: c?[1],
      lng: c?[0],
      label: '${biz.address ?? biz.name}, Kigali',
    );
  }

  @override
  Widget build(BuildContext context) {
    final cover =
        biz.coverImage ?? (biz.photos.isNotEmpty ? biz.photos.first : null);
    final verified = biz.verificationStatus == 'verified';
    final starts = listings
        .map((l) => l.availableFrom)
        .whereType<DateTime>()
        .toList()
      ..sort();
    final ends = listings.map((l) => l.endsAt).whereType<DateTime>().toList()
      ..sort();
    final window = ends.isEmpty
        ? null
        : Listing(
            id: '',
            title: '',
            description: '',
            price: 0,
            offerPrice: 0,
            quantity: 1,
            photos: const [],
            availableFrom: starts.isEmpty ? null : starts.first,
            availableUntil: ends.last,
          ).pickupLabel?.replaceFirst('Pickup ', '');
    // "until Wed 30 Dec" starts a sentence here.
    final windowText =
        window == null ? null : window[0].toUpperCase() + window.substring(1);
    // "Today's" only when the window closes today (Kigali time).
    final closesToday = ends.isNotEmpty &&
        kigaliTime(ends.last).day == kigaliTime(now).day &&
        ends.last.difference(now).inHours < 24;
    final endsIn = ends.isEmpty
        ? null
        : Listing(
            id: '',
            title: '',
            description: '',
            price: 0,
            offerPrice: 0,
            quantity: 1,
            photos: const [],
            availableUntil: ends.first,
          ).endsInLabel(now);
    final typeLabel = switch (biz.type) {
      'bakery' => 'Bakery & Breads',
      'farmer' => 'Farm produce',
      'supermarket' => 'Supermarket',
      'restaurant' => 'Restaurant',
      'cafe' => 'Cafe',
      _ => 'Local shop',
    };

    final insetTop = MediaQuery.of(context).padding.top;
    final canPop = Navigator.of(context).canPop();

    return Stack(
      children: [
        SizedBox(
          height: 236 + insetTop,
          width: double.infinity,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(
                color: CnColors.forest,
                child: CnImage(cover, icon: Symbols.storefront, iconSize: 48),
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x66000000), Color(0x00000000)],
                    stops: [0, 0.45],
                  ),
                ),
              ),
            ],
          ),
        ),
        // Back, logo and share sit on the photo.
        Positioned(
          top: insetTop + (insetTop > 0 ? 6 : 14),
          left: 20,
          right: 20,
          child: SizedBox(
            height: 44,
            child: Row(
              children: [
                Semantics(
                  button: true,
                  label: 'Go back',
                  excludeSemantics: true,
                  onTap: () => canPop
                      ? Navigator.of(context).maybePop()
                      : context.go('/browse'),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => canPop ? context.pop() : context.go('/browse'),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Symbols.chevron_left,
                        size: 26,
                        color: CnColors.primaryContainer,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Center(
                    child: Container(
                      height: 44,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        color: CnColors.forest,
                        borderRadius: BorderRadius.circular(CnRadius.full),
                      ),
                      child: const Center(
                        widthFactor: 1,
                        child: CnLogoLockup(
                          fontSize: 20,
                          textColor: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
                Semantics(
                  button: true,
                  label: 'Share ${biz.name}',
                  excludeSemantics: true,
                  onTap: _share,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _share,
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Symbols.share,
                        size: 22,
                        color: CnColors.primaryContainer,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.only(top: 168 + insetTop),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: CnSpace.margin - 4),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: CnColors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(CnRadius.lg),
              border: Border.all(color: CnColors.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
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
                        _initials(biz.name),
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
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: CnColors.secondaryContainer,
                              borderRadius:
                                  BorderRadius.circular(CnRadius.full),
                            ),
                            child: Text(
                              verified ? typeLabel : 'Local shop',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: CnText.custom(
                                size: 13,
                                line: 16,
                                weight: FontWeight.w600,
                                color: CnColors.primaryContainer,
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            biz.name.toUpperCase(),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: CnText.antonCustom(
                              size: 26,
                              line: 26,
                              color: CnColors.primaryContainer,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 14,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (biz.rating != null && biz.rating! > 0)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Symbols.star,
                            size: 18,
                            fill: 1,
                            color: CnColors.secondaryContainer,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            biz.rating!.toStringAsFixed(1),
                            style: CnText.bodySemibold
                                .copyWith(color: CnColors.primaryContainer),
                          ),
                          if (biz.reviewCount != null && biz.reviewCount! > 0)
                            Text(
                              ' (${biz.reviewCount} reviews)',
                              style: CnText.bodyMd.copyWith(
                                color: CnColors.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    if (_nearest != null)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Symbols.near_me,
                            size: 16,
                            color: CnColors.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _nearest!,
                            style: CnText.bodyMd.copyWith(
                              color: CnColors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
                if (biz.address != null && biz.address!.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Icon(
                        Symbols.location_on,
                        size: 20,
                        color: CnColors.tertiaryContainer,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          biz.address!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: CnText.bodyMd.copyWith(
                            color: CnColors.onSurfaceVariant,
                          ),
                        ),
                      ),
                      CnInlineLink(
                        label: 'Get Directions',
                        style: CnText.labelMd.copyWith(
                          fontWeight: FontWeight.w700,
                          decoration: TextDecoration.underline,
                        ),
                        onTap: _directions,
                      ),
                    ],
                  ),
                ],
                if (window != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: CnColors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(CnRadius.md),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Symbols.schedule,
                          size: 24,
                          color: CnColors.primaryContainer,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                closesToday
                                    ? "TODAY'S PICKUP WINDOW"
                                    : 'PICKUP WINDOW',
                                style: CnText.monoCustom(
                                  size: 10,
                                  line: 14,
                                  tracking: 0.14,
                                  color: CnColors.onSurfaceVariant,
                                ),
                              ),
                              Text(
                                windowText!,
                                style: CnText.titleSm.copyWith(
                                  color: CnColors.primaryContainer,
                                ),
                              ),
                              if (endsIn != null) ...[
                                const SizedBox(height: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: CnColors.tertiaryContainer,
                                    borderRadius:
                                        BorderRadius.circular(CnRadius.full),
                                  ),
                                  child: Text(
                                    endsIn,
                                    style: CnText.labelMd.copyWith(
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// First letters of the first two words ("Kimihurura Bakehouse" -> "KB").
  static String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    final letters = parts.take(2).map((p) => p[0]).join();
    return letters.isEmpty ? '?' : letters.toUpperCase();
  }

  void _share() {
    Share.share(
      '${biz.name} is rescuing surplus food on ChopNow. ${AppLinks.website}',
    );
  }
}

// ── Tabs, offers, about ───────────────────────────────────────────────────────
class _Tabs extends StatelessWidget {
  const _Tabs({
    required this.index,
    required this.count,
    required this.reviews,
    required this.onChanged,
  });

  final int index;
  final int count;
  final int reviews;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget tab(int i, String label) {
      final on = i == index;
      return Semantics(
        button: true,
        selected: on,
        label: label,
        excludeSemantics: true,
        onTap: () => onChanged(i),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onChanged(i),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text(
                  label,
                  style: CnText.titleSm.copyWith(
                    color: on ? CnColors.primary : CnColors.onSurfaceVariant,
                    fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  height: 3,
                  width: on ? 40 : 0,
                  decoration: BoxDecoration(
                    color: CnColors.primary,
                    borderRadius: BorderRadius.circular(CnRadius.full),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // Three tabs can be wider than a small phone at a large text size: scroll
    // sideways rather than clip.
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          tab(0, 'Offers ($count)'),
          const SizedBox(width: 24),
          tab(1, reviews > 0 ? 'Reviews ($reviews)' : 'Reviews'),
          const SizedBox(width: 24),
          tab(2, 'About'),
        ],
      ),
    );
  }
}

class _Offers extends ConsumerWidget {
  const _Offers(
      {required this.loading, required this.listings, required this.now});

  final bool loading;
  final List<Listing> listings;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (loading && listings.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child:
            Center(child: CircularProgressIndicator(color: CnColors.primary)),
      );
    }
    if (listings.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Column(
          children: [
            const Icon(Symbols.shopping_basket,
                size: 48, color: CnColors.outline),
            const SizedBox(height: 12),
            Text('NOTHING ON OFFER RIGHT NOW',
                textAlign: TextAlign.center,
                style: CnText.antonCustom(
                    size: 24, line: 26, color: CnColors.primaryContainer)),
            const SizedBox(height: 4),
            Text(
              'This shop posts new surplus food most days. Check back soon.',
              textAlign: TextAlign.center,
              style: CnText.bodyMd.copyWith(
                  color: CnColors.onSurfaceVariant,
                  fontWeight: FontWeight.w400),
            ),
          ],
        ),
      );
    }
    return Column(
      children: [
        for (final l in listings) ...[
          CnNearbyCard(
            listing: l,
            now: now,
            onTap: () => context.push('/listings/${l.id}'),
            onAdd: () => addListingToCart(context, ref, l),
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}

class _Reviews extends ConsumerWidget {
  const _Reviews({required this.businessId, required this.now});

  final String businessId;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(businessReviewsProvider(businessId));
    return async.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(24),
        child:
            Center(child: CircularProgressIndicator(color: CnColors.primary)),
      ),
      error: (_, __) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Column(
          children: [
            const Icon(Symbols.cloud_off, size: 40, color: CnColors.outline),
            const SizedBox(height: 10),
            Text("We couldn't load the reviews",
                textAlign: TextAlign.center,
                style: CnText.titleSm.copyWith(color: CnColors.primary)),
            const SizedBox(height: 14),
            CnButton.cta(
              label: 'Try again',
              onPressed: () =>
                  ref.invalidate(businessReviewsProvider(businessId)),
            ),
          ],
        ),
      ),
      data: (reviews) {
        if (reviews.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Column(
              children: [
                const Icon(Symbols.reviews, size: 48, color: CnColors.outline),
                const SizedBox(height: 12),
                Text('NO REVIEWS YET',
                    textAlign: TextAlign.center,
                    style: CnText.antonCustom(
                        size: 24, line: 26, color: CnColors.primaryContainer)),
                const SizedBox(height: 4),
                Text(
                  'Customers can review an order once they have collected it.',
                  textAlign: TextAlign.center,
                  style: CnText.bodyMd.copyWith(
                      color: CnColors.onSurfaceVariant,
                      fontWeight: FontWeight.w400),
                ),
              ],
            ),
          );
        }
        final summary = summarize(reviews, total: reviews.length);
        final shown = shownReviews(reviews, onlyComments: false);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _ReviewSummaryCard(summary: summary),
            const SizedBox(height: 16),
            for (final r in shown) ...[
              _ReviewCard(review: r, now: now),
              const SizedBox(height: 12),
            ],
          ],
        );
      },
    );
  }
}

class _Stars extends StatelessWidget {
  const _Stars(this.rating);

  final double rating;
  static const double size = 16;

  @override
  Widget build(BuildContext context) {
    final s = starsFor(rating);
    return Semantics(
      label:
          '${rating.toStringAsFixed(rating == rating.roundToDouble() ? 0 : 1)} out of 5 stars',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < s.full; i++)
            const Icon(Symbols.star,
                size: size, fill: 1, color: CnColors.secondaryContainer),
          if (s.half)
            const Icon(Symbols.star_half,
                size: size, fill: 1, color: CnColors.secondaryContainer),
          for (var i = 0; i < s.empty; i++)
            const Icon(Symbols.star,
                size: size, color: CnColors.outlineVariant),
        ],
      ),
    );
  }
}

class _ReviewSummaryCard extends StatelessWidget {
  const _ReviewSummaryCard({required this.summary});

  final ReviewSummary summary;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: CnColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(CnRadius.lg),
        border: Border.all(color: CnColors.outlineVariant),
      ),
      child: Row(
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(summary.average.toStringAsFixed(1),
                  style: CnText.antonCustom(
                      size: 40, line: 42, color: CnColors.primaryContainer)),
              const SizedBox(height: 4),
              _Stars(summary.average),
              const SizedBox(height: 4),
              Text(
                summary.count == 1 ? '1 review' : '${summary.count} reviews',
                style:
                    CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              children: [
                for (var n = 5; n >= 1; n--)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 14,
                          child: Text('$n',
                              style: CnText.labelMd
                                  .copyWith(color: CnColors.onSurfaceVariant)),
                        ),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(CnRadius.full),
                            child: LinearProgressIndicator(
                              value: (summary.percent[n] ?? 0) / 100,
                              minHeight: 6,
                              backgroundColor: CnColors.surfaceContainerLow,
                              color: CnColors.secondaryContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.review, required this.now});

  final Map<String, dynamic> review;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final comment = commentOf(review);
    final reply = replyOf(review);
    final when = reviewWhen(DateTime.tryParse('${review['createdAt']}'), now);
    final tags = [
      for (final t
          in (review['tags'] is List ? review['tags'] as List : const []))
        if (reviewTagLabel('$t') != null) reviewTagLabel('$t')!,
    ];
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: CnColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(CnRadius.lg),
        border: Border.all(color: CnColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(reviewerLabel(review),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CnText.bodySemibold
                            .copyWith(color: CnColors.primaryContainer)),
                    if (when.isNotEmpty)
                      Text(when,
                          style: CnText.labelMd
                              .copyWith(color: CnColors.onSurfaceVariant)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _Stars(ratingOf(review).toDouble()),
            ],
          ),
          if (comment.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(comment,
                style: CnText.bodyMd.copyWith(
                    color: CnColors.onSurface,
                    fontWeight: FontWeight.w400,
                    height: 1.5)),
          ],
          if (tags.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final t in tags)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: CnColors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(CnRadius.full),
                    ),
                    child: Text(t,
                        style: CnText.labelMd
                            .copyWith(color: CnColors.primaryContainer)),
                  ),
              ],
            ),
          ],
          if (reply != null) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: CnColors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(CnRadius.md),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('REPLY FROM THE SHOP',
                      style: CnText.monoCustom(
                          size: 10,
                          line: 14,
                          tracking: 0.14,
                          color: CnColors.onSurfaceVariant)),
                  const SizedBox(height: 4),
                  Text(reply,
                      style: CnText.bodyMd.copyWith(
                          color: CnColors.onSurface,
                          fontWeight: FontWeight.w400,
                          height: 1.5)),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _About extends StatelessWidget {
  const _About({required this.biz, required this.raw});

  final Business biz;
  final Map<String, dynamic> raw;

  @override
  Widget build(BuildContext context) {
    Widget row(IconData icon, String label, String value,
        {VoidCallback? onTap, String? action}) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                  color: CnColors.primary.withValues(alpha: 0.1),
                  shape: BoxShape.circle),
              child: Icon(icon, size: 20, color: CnColors.primary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: CnText.labelSm.copyWith(
                          color: CnColors.onSurfaceVariant,
                          fontWeight: FontWeight.w500)),
                  Text(value,
                      style: CnText.bodySemibold
                          .copyWith(color: CnColors.onSurface)),
                ],
              ),
            ),
            if (onTap != null && action != null)
              CnInlineLink(label: action, style: CnText.labelMd, onTap: onTap),
          ],
        ),
      );
    }

    final phone = biz.phone;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if ((biz.description ?? '').trim().isNotEmpty) ...[
          Text(
            biz.description!,
            style: CnText.bodyMd.copyWith(
                color: CnColors.onSurface,
                fontWeight: FontWeight.w400,
                height: 1.6),
          ),
          const SizedBox(height: 20),
        ],
        if (biz.address != null && biz.address!.isNotEmpty)
          row(Symbols.location_on, 'Address', biz.address!),
        if (phone != null && phone.isNotEmpty)
          row(
            Symbols.call,
            'Phone',
            phone,
            action: 'Call',
            onTap: () => AppLinks.open('tel:${phone.replaceAll(' ', '')}'),
          ),
        if ((biz.description ?? '').trim().isEmpty &&
            (biz.address == null || biz.address!.isEmpty) &&
            (phone == null || phone.isEmpty))
          Text(
            'This shop has not added more details yet.',
            style: CnText.bodyMd.copyWith(
                color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400),
          ),
      ],
    );
  }
}
