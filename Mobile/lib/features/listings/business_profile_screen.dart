import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_endpoints.dart';
import '../../core/models/business_model.dart';
import '../../core/models/listing_model.dart';
import '../../core/utils/app_links.dart';
import '../../core/utils/delivery_spot.dart';
import '../../core/utils/listing_display.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_button.dart';
import '../../ui/widgets/cn_image.dart';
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
    final listingsAsync = ref.watch(businessListingsProvider(widget.businessId));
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
                    const Icon(Symbols.cloud_off, size: 48, color: CnColors.outline),
                    const SizedBox(height: 12),
                    Text(
                      'We could not load this shop',
                      textAlign: TextAlign.center,
                      style: CnText.headlineMd.copyWith(color: CnColors.primary),
                    ),
                    const SizedBox(height: 20),
                    CnButton.cta(
                      label: 'Try again',
                      onPressed: () => ref
                          .invalidate(businessProfileProvider(widget.businessId)),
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
              .where((l) => !l.isSoldOut && (l.endsAt == null || l.endsAt!.isAfter(now)))
              .toList();
          return Column(
            children: [
              DiscoveryHeader(title: biz.name, back: true, showSearch: true),
              Expanded(
                child: RefreshIndicator(
                  color: CnColors.primary,
                  onRefresh: () async {
                    ref.invalidate(businessProfileProvider(widget.businessId));
                    ref.invalidate(businessListingsProvider(widget.businessId));
                  },
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.only(bottom: 32),
                    children: [
                      _Hero(biz: biz, raw: raw, listings: listings, now: now),
                      const SizedBox(height: CnSpace.md),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: CnSpace.margin),
                        child: _Tabs(
                          index: _tab,
                          count: listings.length,
                          onChanged: (i) => setState(() => _tab = i),
                        ),
                      ),
                      const SizedBox(height: CnSpace.md),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: CnSpace.margin),
                        child: _tab == 0
                            ? _Offers(
                                loading: listingsAsync.isLoading,
                                listings: listings,
                                now: now,
                              )
                            : _About(biz: biz, raw: raw),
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
    final c = raw['location'] is Map ? (raw['location'] as Map)['coordinates'] : null;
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
    return d < 1 ? '${(d * 1000).round()} m away' : '${d.toStringAsFixed(1)} km away';
  }

  void _directions() {
    final c = _coords;
    final dest = c != null
        ? '${c[1]},${c[0]}'
        : Uri.encodeComponent('${biz.address ?? biz.name}, Kigali');
    AppLinks.open('https://www.google.com/maps/dir/?api=1&destination=$dest');
  }

  @override
  Widget build(BuildContext context) {
    final cover = biz.coverImage ??
        (biz.photos.isNotEmpty ? biz.photos.first : null);
    final verified = biz.verificationStatus == 'verified';
    final starts = listings.map((l) => l.availableFrom).whereType<DateTime>().toList()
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
    final initial = biz.name.trim().isEmpty ? '?' : biz.name.trim()[0].toUpperCase();

    return Stack(
      children: [
        SizedBox(
          height: 256,
          width: double.infinity,
          child: Stack(
            fit: StackFit.expand,
            children: [
              CnImage(cover, icon: Symbols.storefront, iconSize: 48),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [Color(0x9900281C), Color(0x00000000)],
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 224),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: CnSpace.margin),
            padding: const EdgeInsets.all(CnSpace.lg),
            decoration: BoxDecoration(
              color: CnColors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(CnRadius.lg),
              boxShadow: CnShadow.md,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: CnColors.primary,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        initial,
                        style: CnText.headlineLg.copyWith(
                          color: CnColors.secondaryContainer,
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (verified)
                            Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: const BoxDecoration(
                                    color: CnColors.primaryFixedDim,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    'VERIFIED ${typeLabel.split(' ').first.toUpperCase()}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: CnText.labelSm.copyWith(
                                      color: CnColors.onSurfaceVariant,
                                      letterSpacing: 0.05 * 11,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          Text(
                            biz.name,
                            style: CnText.headlineLg.copyWith(color: CnColors.primary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _Pill(child: Text(typeLabel, style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant))),
                    if (biz.rating != null && biz.rating! > 0)
                      _Pill(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Symbols.star, size: 16, fill: 1, color: CnColors.secondary),
                            const SizedBox(width: 4),
                            Text(biz.rating!.toStringAsFixed(1), style: CnText.bodySemibold.copyWith(color: CnColors.onSurface)),
                            if (biz.reviewCount != null && biz.reviewCount! > 0)
                              Text(' (${biz.reviewCount})', style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                          ],
                        ),
                      ),
                    if (_nearest != null)
                      _Pill(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Symbols.near_me, size: 16, color: CnColors.onSurfaceVariant),
                            const SizedBox(width: 4),
                            Text(_nearest!, style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant)),
                          ],
                        ),
                      ),
                  ],
                ),
                if (biz.address != null && biz.address!.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Icon(Symbols.location_on, size: 20, color: CnColors.tertiaryContainer),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          biz.address!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400),
                        ),
                      ),
                      CnInlineLink(
                        label: 'Get Directions',
                        style: CnText.labelMd,
                        onTap: _directions,
                      ),
                    ],
                  ),
                ],
                if (window != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(CnSpace.md),
                    decoration: BoxDecoration(
                      color: CnColors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(CnRadius.base),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: CnColors.primary.withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Symbols.schedule, size: 20, color: CnColors.primary),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text("Today's Pickup Window", style: CnText.labelSm.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w500)),
                              Text(window, style: CnText.bodySemibold.copyWith(color: CnColors.primary)),
                              if (endsIn != null) ...[
                                const SizedBox(height: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: CnColors.tertiaryContainer,
                                    borderRadius: BorderRadius.circular(CnRadius.full),
                                  ),
                                  child: Text(endsIn, style: CnText.labelSm.copyWith(color: CnColors.tertiaryFixed)),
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
}

class _Pill extends StatelessWidget {
  const _Pill({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: CnColors.surfaceContainer,
          borderRadius: BorderRadius.circular(CnRadius.full),
        ),
        child: child,
      );
}

// ── Tabs, offers, about ───────────────────────────────────────────────────────
class _Tabs extends StatelessWidget {
  const _Tabs({required this.index, required this.count, required this.onChanged});

  final int index;
  final int count;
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

    return Row(
      children: [
        tab(0, 'Available now ($count)'),
        const SizedBox(width: 24),
        tab(1, 'About'),
      ],
    );
  }
}

class _Offers extends ConsumerWidget {
  const _Offers({required this.loading, required this.listings, required this.now});

  final bool loading;
  final List<Listing> listings;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (loading && listings.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator(color: CnColors.primary)),
      );
    }
    if (listings.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Column(
          children: [
            const Icon(Symbols.shopping_basket, size: 48, color: CnColors.outline),
            const SizedBox(height: 12),
            Text('Nothing on offer right now', style: CnText.headlineMd.copyWith(color: CnColors.primary)),
            const SizedBox(height: 4),
            Text(
              'This shop posts new surplus food most days. Check back soon.',
              textAlign: TextAlign.center,
              style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400),
            ),
          ],
        ),
      );
    }
    return Column(
      children: [
        for (final l in listings) ...[
          _OfferRow(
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

class _OfferRow extends StatelessWidget {
  const _OfferRow({required this.listing, required this.now, required this.onTap, required this.onAdd});

  final Listing listing;
  final DateTime now;
  final VoidCallback onTap;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final off = listing.discountPercent;
    final ends = listing.endsInLabel(now);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(CnSpace.md),
        decoration: BoxDecoration(
          color: CnColors.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(CnRadius.lg),
          boxShadow: CnShadow.sm,
        ),
        child: Row(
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
                    if (off > 0)
                      Positioned(
                        top: 6,
                        left: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: CnColors.tertiaryContainer,
                            borderRadius: BorderRadius.circular(CnRadius.full),
                          ),
                          child: Text('-$off%', style: CnText.labelSm.copyWith(color: CnColors.tertiaryFixed, fontSize: 10)),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    children: [
                      if (listing.isLowStock)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: CnColors.tertiary,
                            borderRadius: BorderRadius.circular(CnRadius.full),
                          ),
                          child: Text('${listing.quantity} left', style: CnText.labelSm.copyWith(color: CnColors.onPrimary)),
                        ),
                      if (ends != null)
                        Text(
                          listing.isLowStock ? '• $ends' : ends,
                          style: CnText.labelSm.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w500),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    listing.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: CnText.titleSm.copyWith(color: CnColors.primary),
                  ),
                  if (listing.description.isNotEmpty)
                    Text(
                      listing.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400),
                    ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Wrap(
                          crossAxisAlignment: WrapCrossAlignment.end,
                          spacing: 8,
                          children: [
                            Text(formatRwf(listing.offerPrice), style: CnText.priceDisplay.copyWith(color: CnColors.primary)),
                            if (listing.price > listing.offerPrice)
                              Text(
                                formatRwf(listing.price),
                                style: CnText.labelMd.copyWith(
                                  color: CnColors.onSurfaceVariant.withValues(alpha: 0.7),
                                  fontWeight: FontWeight.w400,
                                  decoration: TextDecoration.lineThrough,
                                ),
                              ),
                          ],
                        ),
                      ),
                      Semantics(
                        button: true,
                        label: 'Add to cart',
                        excludeSemantics: true,
                        onTap: onAdd,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: onAdd,
                          child: SizedBox(
                            width: 44,
                            height: 44,
                            child: Center(
                              child: Container(
                                width: 40,
                                height: 40,
                                decoration: const BoxDecoration(
                                  color: CnColors.secondaryContainer,
                                  shape: BoxShape.circle,
                                  boxShadow: CnShadow.sm,
                                ),
                                child: const Icon(Symbols.add, size: 22, color: CnColors.onSecondaryContainer),
                              ),
                            ),
                          ),
                        ),
                      ),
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

class _About extends StatelessWidget {
  const _About({required this.biz, required this.raw});

  final Business biz;
  final Map<String, dynamic> raw;

  @override
  Widget build(BuildContext context) {
    Widget row(IconData icon, String label, String value, {VoidCallback? onTap, String? action}) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(color: CnColors.primary.withValues(alpha: 0.1), shape: BoxShape.circle),
              child: Icon(icon, size: 20, color: CnColors.primary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: CnText.labelSm.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w500)),
                  Text(value, style: CnText.bodySemibold.copyWith(color: CnColors.onSurface)),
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
            style: CnText.bodyMd.copyWith(color: CnColors.onSurface, fontWeight: FontWeight.w400, height: 1.6),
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
            style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400),
          ),
      ],
    );
  }
}
