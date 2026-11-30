import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/models/listing_model.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/utils/listing_display.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/illustrations/no_results_art.dart';
import '../../ui/widgets/cn_button.dart';
import '../listings/listing_detail_screen.dart' show dietaryLabel;
import '../../ui/widgets/cn_listing_cards.dart';
import 'discovery_providers.dart';
import 'filters_sheet.dart';
import 'listing_actions.dart';

/// Search (Stitch: "Search - start", "Search results", "Filters", "No
/// results"). One screen with two looks: suggestions while nothing is typed or
/// filtered, a results grid once there is a search or a filter.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({
    super.key,
    this.openFilters = false,
    this.clock = DateTime.now,
  });

  /// Open the filters sheet as soon as the screen is up (from Home's filter
  /// button).
  final bool openFilters;
  final DateTime Function() clock;

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _controller = TextEditingController();
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) return;
      ref.read(searchQueryProvider.notifier).state = '';
      if (widget.openFilters) _openFilters();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _setQuery(String q, {bool remember = false}) {
    if (_controller.text != q) {
      _controller.value = TextEditingValue(
        text: q,
        selection: TextSelection.collapsed(offset: q.length),
      );
    }
    ref.read(searchQueryProvider.notifier).state = q;
    if (remember) ref.read(recentSearchesProvider.notifier).add(q);
  }

  void _clearAll() {
    HapticFeedback.selectionClick();
    _setQuery('');
    ref.read(listingFiltersProvider.notifier).state = const ListingFilters();
    ref.read(selectedCategoryProvider.notifier).state = 'All';
  }

  void _leave() {
    _focus.unfocus();
    _setQuery('');
    context.canPop() ? context.pop() : context.go('/home');
  }

  Future<void> _openFilters() async {
    _focus.unfocus();
    // Wait for the deals: the sheet's live "Show N results" count needs them,
    // and Home's filter button can open this before they have loaded.
    var raw = ref.read(listingsProvider).valueOrNull ?? const [];
    if (raw.isEmpty) {
      try {
        raw = await ref.read(listingsProvider.future);
      } catch (_) {
        // Open anyway; the count will read 0 until a retry works.
      }
    }
    if (!mounted) return;
    showFiltersSheet(context, ref, raw: raw);
  }

  @override
  Widget build(BuildContext context) {
    final query = ref.watch(searchQueryProvider);
    final category = ref.watch(selectedCategoryProvider);
    final filters = ref.watch(listingFiltersProvider);
    final listings = ref.watch(listingsProvider);
    final filtered = ref.watch(filteredListingsProvider);
    final signedIn = ref.watch(authProvider) is AuthAuthenticated;

    final results = query.trim().isNotEmpty ||
        category != 'All' ||
        filters.narrows;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: CnColors.surface,
        body: Column(
          children: [
            _SearchHeader(
              onBack: _leave,
              onSearch: () => _focus.requestFocus(),
              onFilters: _openFilters,
              onProfile: () =>
                  signedIn ? context.go('/profile') : context.go('/auth/login'),
            ),
            Expanded(
              child: ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(
                  CnSpace.margin,
                  8,
                  CnSpace.margin,
                  32,
                ),
                children: [
                  _SearchBar(
                    controller: _controller,
                    focus: _focus,
                    resultsLook: results,
                    filtersActive: filters.narrows || category != 'All',
                    onChanged: (v) => ref
                        .read(searchQueryProvider.notifier)
                        .state = v,
                    onSubmitted: (v) => _setQuery(v, remember: true),
                    onClear: () => _setQuery(''),
                    onCancel: _leave,
                    onFilters: _openFilters,
                  ),
                  const SizedBox(height: CnSpace.md),
                  if (!results)
                    _Suggestions(
                      raw: listings.valueOrNull ?? const [],
                      onPickQuery: (q) => _setQuery(q, remember: true),
                      onPickCategory: (label) => ref
                          .read(selectedCategoryProvider.notifier)
                          .state = label,
                    )
                  else
                    ...filtered.when(
                      loading: () => const [_ResultsSkeleton()],
                      error: (_, __) => [
                        _SearchError(
                          onRetry: () => ref.invalidate(listingsProvider),
                        ),
                      ],
                      data: (raw) => _results(
                        context,
                        raw.map((e) => Listing.fromJson(e as Map<String, dynamic>)).toList(),
                        query: query,
                        category: category,
                        filters: filters,
                        allRaw: listings.valueOrNull ?? const [],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _results(
    BuildContext context,
    List<Listing> items, {
    required String query,
    required String category,
    required ListingFilters filters,
    required List<dynamic> allRaw,
  }) {
    final now = widget.clock();
    final favourites = ref.watch(favouriteIdsProvider);
    final chips = _activeChips(category, filters);

    if (items.isEmpty) {
      return [
        if (chips.isNotEmpty) ...[
          _ChipRow(
            chips: chips,
            trailing: CnInlineLink(
              label: 'Reset all',
              color: CnColors.secondary,
              style: CnText.labelSm,
              onTap: _clearAll,
            ),
          ),
          const SizedBox(height: CnSpace.md),
        ],
        const _NoResultsArt(),
        const SizedBox(height: CnSpace.md),
        Text(
          'NO MATCHES YET',
          textAlign: TextAlign.center,
          style: CnText.headlineLg.copyWith(
            color: CnColors.primary,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Text(
              'We could not find surplus food matching your criteria right '
              'now. Try a different search word or widen your distance filter.',
              textAlign: TextAlign.center,
              style: CnText.bodyMd.copyWith(
                color: CnColors.onSurfaceVariant,
                height: 1.6,
              ),
            ),
          ),
        ),
        const SizedBox(height: CnSpace.lg),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: CnButton.cta(
              label: 'Clear all filters',
              onPressed: _clearAll,
              shadow: CnShadow.md,
              textStyle: CnText.titleSm.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        ),
        const SizedBox(height: CnSpace.xl),
        Text(
          'Browse popular surplus categories in Kigali',
          style: CnText.titleSm.copyWith(
            color: CnColors.primary,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),
        _CategoryGrid(
          raw: allRaw,
          onPick: (label) {
            ref.read(selectedCategoryProvider.notifier).state = label;
            ref.read(listingFiltersProvider.notifier).state =
                const ListingFilters();
            _setQuery('');
          },
        ),
      ];
    }

    final q = query.trim();
    final countText = items.length == 1 ? '1 result' : '${items.length} results';
    return [
      if (chips.isNotEmpty) ...[
        _ChipRow(chips: chips),
        const SizedBox(height: CnSpace.md),
      ],
      Text.rich(
        TextSpan(
          style: CnText.headlineMd.copyWith(color: CnColors.onSurface),
          children: [
            TextSpan(text: q.isEmpty ? countText : '$countText for '),
            if (q.isNotEmpty)
              TextSpan(
                text: '“$q”',
                style: CnText.headlineMd.copyWith(
                  color: CnColors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 8),
      Align(
        alignment: Alignment.centerLeft,
        child: _SortMenu(
          value: filters.sort,
          onChanged: (s) => ref.read(listingFiltersProvider.notifier).state =
              filters.copyWith(sort: s),
        ),
      ),
      const SizedBox(height: CnSpace.md),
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
                          favourite: favourites.contains(items[j].id),
                          onTap: () {
                            if (q.isNotEmpty) {
                              ref.read(recentSearchesProvider.notifier).add(q);
                            }
                            context.push('/listings/${items[j].id}');
                          },
                          onFavourite: () =>
                              toggleListingFavourite(context, ref, items[j]),
                          onAdd: () =>
                              addListingToCart(context, ref, items[j]),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ],
          ),
        ),
      ],
    ];
  }

  List<_ChipData> _activeChips(String category, ListingFilters f) {
    final notifier = ref.read(listingFiltersProvider.notifier);
    return [
      if (category != 'All')
        _ChipData(
          label: category,
          selected: true,
          onClose: () =>
              ref.read(selectedCategoryProvider.notifier).state = 'All',
        ),
      _ChipData(
        label: 'Sort: ${f.sort.label}',
        dropdown: true,
        onTap: _openFilters,
      ),
      if (f.maxDistance < kMaxDistanceKm)
        _ChipData(
          label: 'Distance: < ${f.maxDistance.round()} km',
          selected: true,
          onClose: () => notifier.state = f.copyWith(maxDistance: kMaxDistanceKm),
        ),
      if (f.minPrice > 0 || f.maxPrice < kMaxPrice)
        _ChipData(
          label:
              '${formatRwf(f.minPrice).replaceFirst('RWF ', '')}–${formatRwf(f.maxPrice).replaceFirst('RWF ', '')} RWF',
          selected: true,
          onClose: () => notifier.state = f.copyWith(minPrice: 0, maxPrice: kMaxPrice),
        ),
      for (final d in f.dietary)
        _ChipData(
          label: dietaryLabel(d),
          selected: true,
          onClose: () => notifier.state =
              f.copyWith(dietary: f.dietary.where((x) => x != d).toList()),
        ),
      if (f.fulfillment == 'delivery')
        _ChipData(
          label: 'Delivery',
          selected: true,
          onClose: () => notifier.state = f.copyWith(fulfillment: null),
        ),
      for (final a in f.selectedAllergens)
        _ChipData(
          label: 'No $a',
          selected: true,
          onClose: () => notifier.state = f.copyWith(
            selectedAllergens: f.selectedAllergens.where((x) => x != a).toList(),
          ),
        ),
    ];
  }
}

// ── Header and search bar ─────────────────────────────────────────────────────
class _SearchHeader extends StatelessWidget {
  const _SearchHeader({
    required this.onBack,
    required this.onSearch,
    required this.onFilters,
    required this.onProfile,
  });

  final VoidCallback onBack;
  final VoidCallback onSearch;
  final VoidCallback onFilters;
  final VoidCallback onProfile;

  @override
  Widget build(BuildContext context) {
    Widget icon(IconData i, String label, VoidCallback tap) => Semantics(
          button: true,
          label: label,
          excludeSemantics: true,
          onTap: tap,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: tap,
            child: SizedBox(
              width: 44,
              height: 44,
              child: Icon(i, size: 24, color: CnColors.onSurface),
            ),
          ),
        );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: CnColors.surface.withValues(alpha: 0.97),
        boxShadow: const [
          BoxShadow(color: Color(0x08000000), offset: Offset(0, 1), blurRadius: 8),
        ],
      ),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 56,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: CnSpace.margin),
            child: Row(
              children: [
                icon(Symbols.arrow_back, 'Go back', onBack),
                const Spacer(),
                icon(Symbols.search, 'Search', onSearch),
                icon(Symbols.tune, 'Filters', onFilters),
                const SizedBox(width: 4),
                Semantics(
                  button: true,
                  label: 'Profile',
                  excludeSemantics: true,
                  onTap: onProfile,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onProfile,
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: const BoxDecoration(
                        color: CnColors.primary,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Symbols.person,
                        size: 18,
                        color: CnColors.onPrimary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SearchBar extends StatelessWidget {
  const _SearchBar({
    required this.controller,
    required this.focus,
    required this.resultsLook,
    required this.filtersActive,
    required this.onChanged,
    required this.onSubmitted,
    required this.onClear,
    required this.onCancel,
    required this.onFilters,
  });

  final TextEditingController controller;
  final FocusNode focus;
  final bool resultsLook;
  final bool filtersActive;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onClear;
  final VoidCallback onCancel;
  final VoidCallback onFilters;

  @override
  Widget build(BuildContext context) {
    final hasText = controller.text.isNotEmpty;
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 52,
            padding: const EdgeInsets.only(left: 16, right: 10),
            decoration: BoxDecoration(
              color: resultsLook
                  ? CnColors.surfaceContainer
                  : CnColors.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(CnRadius.full),
              boxShadow: CnShadow.sm,
            ),
            child: Row(
              children: [
                const Icon(Symbols.search, size: 22, color: CnColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: controller,
                    focusNode: focus,
                    textInputAction: TextInputAction.search,
                    onChanged: onChanged,
                    onSubmitted: onSubmitted,
                    cursorColor: CnColors.primary,
                    style: CnText.bodySemibold.copyWith(color: CnColors.onSurface),
                    decoration: InputDecoration(
                      isCollapsed: true,
                      filled: false,
                      contentPadding: EdgeInsets.zero,
                      hintText: 'Search surplus bakery, meals...',
                      hintStyle: CnText.bodyMd.copyWith(
                        color: CnColors.onSurfaceVariant.withValues(alpha: 0.6),
                      ),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                  ),
                ),
                if (hasText)
                  Semantics(
                    button: true,
                    label: 'Clear search input',
                    excludeSemantics: true,
                    onTap: onClear,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: onClear,
                      child: SizedBox(
                        width: 44,
                        height: 44,
                        child: Center(
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: const BoxDecoration(
                              color: CnColors.surfaceContainerHighest,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Symbols.close,
                              size: 16,
                              color: CnColors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (resultsLook) ...[
          const SizedBox(width: 8),
          Semantics(
            button: true,
            label: 'Open filter modal',
            excludeSemantics: true,
            onTap: onFilters,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onFilters,
              child: Container(
                width: 52,
                height: 52,
                decoration: const BoxDecoration(
                  color: CnColors.surfaceContainer,
                  shape: BoxShape.circle,
                  boxShadow: CnShadow.sm,
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    const Icon(Symbols.tune, size: 22, color: CnColors.primary),
                    if (filtersActive)
                      Positioned(
                        top: 10,
                        right: 10,
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: CnColors.tertiaryContainer,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: CnColors.surface,
                              width: 2,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ] else ...[
          const SizedBox(width: 4),
          CnInlineLink(
            label: 'Cancel',
            style: CnText.labelLg,
            onTap: onCancel,
          ),
        ],
      ],
    );
  }
}

// ── Suggestions ───────────────────────────────────────────────────────────────
class _Suggestions extends ConsumerWidget {
  const _Suggestions({
    required this.raw,
    required this.onPickQuery,
    required this.onPickCategory,
  });

  final List<dynamic> raw;
  final ValueChanged<String> onPickQuery;
  final ValueChanged<String> onPickCategory;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recents = ref.watch(recentSearchesProvider);

    // What people really searched for lately (the server counts it); nothing
    // is shown until enough people have searched for the same words.
    final titles = ref.watch(trendingSearchesProvider).valueOrNull ?? const <String>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (recents.isNotEmpty) ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  'Recent searches',
                  style: CnText.headlineMd.copyWith(color: CnColors.onSurface),
                ),
              ),
              CnInlineLink(
                label: 'Clear all',
                color: CnColors.secondary,
                style: CnText.labelMd,
                onTap: () => ref.read(recentSearchesProvider.notifier).clear(),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in recents)
                _RecentChip(
                  label: s,
                  onTap: () => onPickQuery(s),
                  onRemove: () =>
                      ref.read(recentSearchesProvider.notifier).remove(s),
                ),
            ],
          ),
          const SizedBox(height: CnSpace.lg),
        ],
        Text(
          'Popular categories',
          style: CnText.headlineMd.copyWith(color: CnColors.onSurface),
        ),
        const SizedBox(height: 12),
        _CategoryGrid(raw: raw, onPick: onPickCategory),
        if (titles.isNotEmpty) ...[
          const SizedBox(height: CnSpace.lg),
          Text(
            'Trending searches in Kigali',
            style: CnText.headlineMd.copyWith(color: CnColors.onSurface),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: CnColors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(CnRadius.base),
              boxShadow: CnShadow.sm,
            ),
            child: Column(
              children: [
                for (final t in titles)
                  Semantics(
                    button: true,
                    label: t,
                    excludeSemantics: true,
                    onTap: () => onPickQuery(t),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onPickQuery(t),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 56),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: CnColors.secondaryContainer
                                      .withValues(alpha: 0.5),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Symbols.trending_up,
                                  size: 18,
                                  color: CnColors.onSecondaryContainer,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  t,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: CnText.bodySemibold
                                      .copyWith(color: CnColors.onSurface),
                                ),
                              ),
                              const Icon(
                                Symbols.north_east,
                                size: 18,
                                color: CnColors.outline,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _RecentChip extends StatelessWidget {
  const _RecentChip({
    required this.label,
    required this.onTap,
    required this.onRemove,
  });

  final String label;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      padding: const EdgeInsets.only(left: 12),
      decoration: BoxDecoration(
        color: CnColors.surfaceContainer,
        borderRadius: BorderRadius.circular(CnRadius.full),
        boxShadow: CnShadow.sm,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Symbols.history,
                  size: 16,
                  color: CnColors.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 200),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: CnText.labelMd.copyWith(color: CnColors.onSurface),
                  ),
                ),
              ],
            ),
          ),
          Semantics(
            button: true,
            label: 'Remove search $label',
            excludeSemantics: true,
            onTap: onRemove,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onRemove,
              child: const SizedBox(
                width: 40,
                height: 44,
                child: Icon(
                  Symbols.close,
                  size: 14,
                  color: CnColors.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryGrid extends StatelessWidget {
  const _CategoryGrid({required this.raw, required this.onPick});

  final List<dynamic> raw;
  final ValueChanged<String> onPick;

  int _packs(String key) {
    var n = 0;
    for (final r in raw) {
      final l = Listing.fromJson(r as Map<String, dynamic>);
      if (l.category == key && !l.isSoldOut) n += l.quantity;
    }
    return n;
  }

  @override
  Widget build(BuildContext context) {
    const chips = kCategoryChips;
    return Column(
      children: [
        for (var i = 0; i < chips.length; i += 2) ...[
          if (i > 0) const SizedBox(height: 10),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var j = i; j < i + 2; j++) ...[
                  if (j > i) const SizedBox(width: 10),
                  Expanded(
                    child: j < chips.length
                        ? _CategoryTile(
                            chip: chips[j],
                            packs: _packs(chips[j].key),
                            onTap: () => onPick(chips[j].label),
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
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({
    required this.chip,
    required this.packs,
    required this.onTap,
  });

  final CategoryChip chip;
  final int packs;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${chip.label}. ${packs == 0 ? 'None right now' : '$packs packs available'}',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: CnColors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(CnRadius.base),
            boxShadow: CnShadow.sm,
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: CnColors.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(chip.emoji, style: const TextStyle(fontSize: 20, height: 1)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      chip.label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: CnText.labelLg.copyWith(
                        color: CnColors.onSurface,
                        height: 1.25,
                      ),
                    ),
                    Text(
                      packs == 0 ? 'Check back soon' : '$packs packs available',
                      maxLines: 2,
                      style: CnText.labelSm.copyWith(
                        color: CnColors.secondary,
                        fontWeight: FontWeight.w500,
                      ),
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

// ── Results ───────────────────────────────────────────────────────────────────
class _ChipData {
  const _ChipData({
    required this.label,
    this.selected = false,
    this.dropdown = false,
    this.onClose,
    this.onTap,
  });

  final String label;
  final bool selected;
  final bool dropdown;
  final VoidCallback? onClose;
  final VoidCallback? onTap;
}

class _ChipRow extends StatelessWidget {
  const _ChipRow({required this.chips, this.trailing});

  final List<_ChipData> chips;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          for (final c in chips) ...[
            _FilterChip(data: c),
            const SizedBox(width: 8),
          ],
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.data});

  final _ChipData data;

  @override
  Widget build(BuildContext context) {
    final sel = data.selected;
    final fg = sel ? CnColors.onPrimary : CnColors.onSurface;
    final action = data.onClose ?? data.onTap;
    return Semantics(
      button: true,
      label: sel && data.onClose != null ? 'Remove ${data.label}' : data.label,
      excludeSemantics: true,
      onTap: action,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: action,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Center(
            child: Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: sel ? CnColors.primary : CnColors.surfaceContainer,
                borderRadius: BorderRadius.circular(CnRadius.full),
                boxShadow: sel ? CnShadow.sm : const [],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(data.label, style: CnText.labelMd.copyWith(color: fg)),
                  if (sel && data.onClose != null) ...[
                    const SizedBox(width: 6),
                    Icon(Symbols.close, size: 15, color: fg.withValues(alpha: 0.85)),
                  ],
                  if (data.dropdown) ...[
                    const SizedBox(width: 2),
                    const Icon(
                      Symbols.keyboard_arrow_down,
                      size: 18,
                      color: CnColors.onSurfaceVariant,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SortMenu extends StatelessWidget {
  const _SortMenu({required this.value, required this.onChanged});

  final ListingSort value;
  final ValueChanged<ListingSort> onChanged;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<ListingSort>(
      tooltip: 'Change sort filter',
      initialValue: value,
      onSelected: onChanged,
      color: CnColors.cream,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(CnRadius.base),
      ),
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
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: CnColors.surfaceContainer,
          borderRadius: BorderRadius.circular(CnRadius.full),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Sort by: ',
              style: CnText.labelSm.copyWith(
                color: CnColors.onSurfaceVariant,
                fontSize: 12,
              ),
            ),
            Text(
              value.label,
              style: CnText.labelMd.copyWith(color: CnColors.onSurface),
            ),
            const Icon(
              Symbols.keyboard_arrow_down,
              size: 18,
              color: CnColors.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

class _NoResultsArt extends StatelessWidget {
  const _NoResultsArt();

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Center(
        child: SizedBox(
          width: 176,
          height: 176,
          child: SvgPicture.string(kNoResultsArt),
        ),
      ),
    );
  }
}

class _ResultsSkeleton extends StatelessWidget {
  const _ResultsSkeleton();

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

class _SearchError extends StatelessWidget {
  const _SearchError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 24),
        const Icon(Symbols.cloud_off, size: 48, color: CnColors.outline),
        const SizedBox(height: 12),
        Text(
          'We could not search right now',
          style: CnText.headlineMd.copyWith(color: CnColors.primary),
        ),
        const SizedBox(height: 4),
        Text(
          'Check your connection and try again.',
          textAlign: TextAlign.center,
          style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
        ),
        const SizedBox(height: 20),
        CnButton.cta(label: 'Try again', onPressed: onRetry),
      ],
    );
  }
}
