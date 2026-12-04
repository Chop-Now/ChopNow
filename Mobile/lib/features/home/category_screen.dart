import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/models/listing_model.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_button.dart';
import 'discovery_header.dart';
import 'discovery_providers.dart';
import 'listing_actions.dart';
import 'listing_collection.dart';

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
    final now = widget.clock();

    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          DiscoveryHeader(title: widget.category, back: true),
          Expanded(
            child: RefreshIndicator(
              color: CnColors.primary,
              onRefresh: () async => ref.refresh(listingsProvider.future),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(top: 16, bottom: 32),
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: CnSpace.margin - 4,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                            button: true,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => context.canPop()
                                  ? context.pop()
                                  : context.go('/browse'),
                              child: ConstrainedBox(
                                constraints:
                                    const BoxConstraints(minHeight: 32),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Symbols.arrow_back,
                                      size: 18,
                                      color: CnColors.primaryContainer,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Back to Browse categories',
                                      style: CnText.bodySemibold.copyWith(
                                        color: CnColors.primaryContainer,
                                        fontWeight: FontWeight.w700,
                                        decoration: TextDecoration.underline,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )),
                        const SizedBox(height: 8),
                        Text(
                          widget.category.toUpperCase(),
                          style: CnText.antonCustom(
                            size: 44,
                            line: 44,
                            color: CnColors.primaryContainer,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            _SortChip(
                              value: _sort,
                              onChanged: (s) => setState(() => _sort = s),
                            ),
                            _ToggleChip(
                              label: 'Under 2,500 RWF',
                              on: _underPrice,
                              onTap: () =>
                                  setState(() => _underPrice = !_underPrice),
                            ),
                            _ToggleChip(
                              label: 'Within 3 km',
                              on: _within,
                              onTap: () => setState(() => _within = !_within),
                            ),
                            const CnLayoutToggle(),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: CnSpace.margin - 4),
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
                            .map((e) =>
                                Listing.fromJson(e as Map<String, dynamic>))
                            .toList();
                        if (items.isEmpty) {
                          final narrowed = _underPrice || _within;
                          return _Message(
                            icon: Symbols.shopping_basket,
                            title: 'No deals here right now',
                            body: narrowed
                                ? 'Try removing a filter to see more.'
                                : 'New ${widget.category.toLowerCase()} deals are posted every day. Check back soon.',
                            action: narrowed
                                ? 'Clear filters'
                                : 'Browse categories',
                            onAction: narrowed
                                ? () => setState(() {
                                      _underPrice = false;
                                      _within = false;
                                    })
                                : () => context.go('/browse'),
                          );
                        }
                        return CnListingCollection(
                          listings: items,
                          now: now,
                          onOpen: (l) => context.push('/listings/${l.id}'),
                          onAdd: (l) => addListingToCart(context, ref, l),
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
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CnRadius.base)),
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
        padding: const EdgeInsets.only(left: 18, right: 12),
        decoration: BoxDecoration(
          color: CnColors.primaryContainer,
          borderRadius: BorderRadius.circular(CnRadius.full),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              value.label,
              style: CnText.labelLg.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 6),
            const Icon(Symbols.keyboard_arrow_down,
                size: 20, color: Colors.white),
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
  });

  final String label;
  final bool on;
  final VoidCallback onTap;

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
          padding: const EdgeInsets.symmetric(horizontal: 18),
          decoration: BoxDecoration(
            color: on
                ? CnColors.primaryContainer
                : CnColors.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(CnRadius.full),
            border: Border.all(
              color: on ? CnColors.primaryContainer : CnColors.outlineVariant,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: CnText.labelLg.copyWith(
                  fontWeight: FontWeight.w600,
                  color: on ? Colors.white : CnColors.primaryContainer,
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
        Text(title.toUpperCase(),
            textAlign: TextAlign.center,
            style: CnText.antonCustom(
                size: 26, line: 28, color: CnColors.primaryContainer)),
        const SizedBox(height: 4),
        Text(body,
            textAlign: TextAlign.center,
            style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
        const SizedBox(height: 20),
        CnButton.cta(label: action, onPressed: onAction),
      ],
    );
  }
}
