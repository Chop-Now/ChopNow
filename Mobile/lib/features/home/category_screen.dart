import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/models/listing_model.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_button.dart';
import '../../ui/widgets/cn_listing_cards.dart';
import 'discovery_header.dart';
import 'discovery_providers.dart';
import 'listing_actions.dart';

/// One category's deals (Stitch: "Bakery and Breads"): a sort chip and two
/// quick filters over a grid of deals.
class CategoryScreen extends ConsumerStatefulWidget {
  const CategoryScreen({
    super.key,
    required this.category,
    this.clock = DateTime.now,
  });

  /// The chip label, for example "Bakery & Breads".
  final String category;
  final DateTime Function() clock;

  @override
  ConsumerState<CategoryScreen> createState() => _CategoryScreenState();
}

class _CategoryScreenState extends ConsumerState<CategoryScreen> {
  static const double _cheap = 2500;
  static const double _near = 3;

  ListingSort _sort = ListingSort.ending;
  bool _underPrice = false;
  bool _within = false;

  ListingFilters get _filters => ListingFilters(
        sort: _sort,
        maxPrice: _underPrice ? _cheap : kMaxPrice,
        maxDistance: _within ? _near : kMaxDistanceKm,
      );

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(listingsProvider);
    final favourites = ref.watch(favouriteIdsProvider);
    final now = widget.clock();

    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          DiscoveryHeader(title: widget.category, back: true, showSearch: true),
          Expanded(
            child: RefreshIndicator(
              color: CnColors.primary,
              onRefresh: () async => ref.refresh(listingsProvider.future),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(top: 8, bottom: 32),
                children: [
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: CnSpace.margin),
                    child: Row(
                      children: [
                        _SortChip(
                          value: _sort,
                          onChanged: (s) => setState(() => _sort = s),
                        ),
                        const SizedBox(width: 8),
                        _ToggleChip(
                          label: 'Under 2,500 RWF',
                          on: _underPrice,
                          onTap: () => setState(() => _underPrice = !_underPrice),
                        ),
                        const SizedBox(width: 8),
                        _ToggleChip(
                          label: 'Within 3 km',
                          icon: Symbols.near_me,
                          on: _within,
                          onTap: () => setState(() => _within = !_within),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: CnSpace.margin),
                    child: async.when(
                      loading: () => const _Skeleton(),
                      error: (_, __) => _Message(
                        icon: Symbols.cloud_off,
                        title: 'We could not load deals',
                        body: 'Check your connection and try again.',
                        action: 'Try again',
                        onAction: () => ref.invalidate(listingsProvider),
                      ),
                      data: (raw) {
                        final items = filterListings(
                          raw,
                          category: widget.category,
                          query: '',
                          filters: _filters,
                        )
                            .map((e) => Listing.fromJson(e as Map<String, dynamic>))
                            .toList();
                        if (items.isEmpty) {
                          final narrowed = _underPrice || _within;
                          return _Message(
                            icon: Symbols.shopping_basket,
                            title: 'No deals here right now',
                            body: narrowed
                                ? 'Try removing a filter to see more.'
                                : 'New ${widget.category.toLowerCase()} deals are posted every day. Check back soon.',
                            action: narrowed ? 'Clear filters' : 'Browse categories',
                            onAction: narrowed
                                ? () => setState(() {
                                      _underPrice = false;
                                      _within = false;
                                    })
                                : () => context.go('/browse'),
                          );
                        }
                        return Column(
                          children: [
                            for (var i = 0; i < items.length; i += 2) ...[
                              if (i > 0) const SizedBox(height: 12),
                              IntrinsicHeight(
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    for (var j = i; j < i + 2; j++) ...[
                                      if (j > i) const SizedBox(width: 12),
                                      Expanded(
                                        child: j < items.length
                                            ? CnResultCard(
                                                listing: items[j],
                                                now: now,
                                                favourite: favourites
                                                    .contains(items[j].id),
                                                onTap: () => context.push(
                                                    '/listings/${items[j].id}'),
                                                onFavourite: () =>
                                                    toggleListingFavourite(
                                                        context, ref, items[j]),
                                                onAdd: () => addListingToCart(
                                                    context, ref, items[j]),
                                              )
                                            : const SizedBox.shrink(),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SortChip extends StatelessWidget {
  const _SortChip({required this.value, required this.onChanged});

  final ListingSort value;
  final ValueChanged<ListingSort> onChanged;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<ListingSort>(
      tooltip: 'Change sort',
      initialValue: value,
      onSelected: onChanged,
      color: CnColors.cream,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CnRadius.base)),
      itemBuilder: (_) => [
        for (final s in ListingSort.values)
          PopupMenuItem(
            value: s,
            height: 48,
            child: Text(
              s.label,
              style: CnText.labelLg.copyWith(
                color: CnColors.onSurface,
                fontWeight: s == value ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
          ),
      ],
      child: Container(
        height: 44,
        padding: const EdgeInsets.only(left: 16, right: 10),
        decoration: BoxDecoration(
          color: CnColors.primaryContainer,
          borderRadius: BorderRadius.circular(CnRadius.full),
          boxShadow: CnShadow.sm,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Sort: ${value.label}',
              style: CnText.labelMd.copyWith(color: CnColors.onPrimary),
            ),
            const SizedBox(width: 4),
            const Icon(Symbols.keyboard_arrow_down, size: 18, color: CnColors.onPrimary),
          ],
        ),
      ),
    );
  }
}

class _ToggleChip extends StatelessWidget {
  const _ToggleChip({
    required this.label,
    required this.on,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool on;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: on,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: on ? CnColors.primary : CnColors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(CnRadius.full),
            border: on
                ? null
                : Border.all(color: CnColors.outlineVariant.withValues(alpha: 0.4)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 16,
                  color: on ? CnColors.secondaryContainer : CnColors.onSurface,
                ),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: CnText.labelMd.copyWith(
                  color: on ? CnColors.secondaryContainer : CnColors.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) {
    Widget tile() => Expanded(
          child: Container(
            height: 230,
            decoration: BoxDecoration(
              color: CnColors.surfaceContainer,
              borderRadius: BorderRadius.circular(CnRadius.lg),
            ),
          ),
        );
    return ExcludeSemantics(
      child: Column(
        children: [
          for (var i = 0; i < 2; i++) ...[
            Row(children: [tile(), const SizedBox(width: 12), tile()]),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    required this.body,
    required this.action,
    required this.onAction,
  });

  final IconData icon;
  final String title;
  final String body;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 32),
        Icon(icon, size: 48, color: CnColors.outline),
        const SizedBox(height: 12),
        Text(title, textAlign: TextAlign.center, style: CnText.headlineMd.copyWith(color: CnColors.primary)),
        const SizedBox(height: 4),
        Text(body, textAlign: TextAlign.center, style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
        const SizedBox(height: 20),
        CnButton.cta(label: action, onPressed: onAction),
      ],
    );
  }
}
