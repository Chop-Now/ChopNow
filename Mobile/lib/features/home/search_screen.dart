import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/models/listing_model.dart';
import '../../core/utils/listing_display.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_top_bar.dart';
import '../../ui/widgets/cn_button.dart';
import '../../ui/widgets/cn_sheet.dart';
import '../listings/listing_detail_screen.dart' show dietaryLabel;
import 'discovery_providers.dart';
import 'filters_sheet.dart';
import 'listing_actions.dart';
import 'listing_collection.dart';
import '../../ui/widgets/cn_logo.dart';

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
      if (widget.openFilters) {
        _openFilters();
      } else {
        // Came here by tapping a search box: be ready to type.
        _focus.requestFocus();
      }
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
    final results =
        query.trim().isNotEmpty || category != 'All' || filters.narrows;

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
              controller: _controller,
              focus: _focus,
              onBack: _leave,
              onChanged: (v) =>
                  ref.read(searchQueryProvider.notifier).state = v,
              onSubmitted: (v) => _setQuery(v, remember: true),
              onClear: () => _setQuery(''),
            ),
            Expanded(
              child: ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(
                  CnSpace.margin - 4,
                  20,
                  CnSpace.margin - 4,
                  32,
                ),
                children: [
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
                        raw
                            .map((e) =>
                                Listing.fromJson(e as Map<String, dynamic>))
                            .toList(),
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
        _FilterRow(chips: chips, onFilters: _openFilters, onReset: _clearAll),
        if (chips.isNotEmpty) const SizedBox(height: CnSpace.md),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(22, 30, 22, 26),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(CnRadius.xl),
            border: Border.all(color: CnColors.hairline),
          ),
          child: Column(
            children: [
              Container(
                width: 104,
                height: 104,
                decoration: const BoxDecoration(
                  color: CnColors.surfaceContainerLow,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Symbols.search,
                    size: 52, color: CnColors.primaryContainer),
              ),
              const SizedBox(height: 18),
              Semantics(
                header: true,
                child: Text('NO MATCHES YET',
                    textAlign: TextAlign.center,
                    style: CnText.antonCustom(
                        size: 34, line: 36, color: CnColors.primaryContainer)),
              ),
              const SizedBox(height: 8),
              Text(
                'Try a different word or remove a filter.',
                textAlign: TextAlign.center,
                style: CnText.bodyLg.copyWith(color: CnColors.onSurfaceVariant),
              ),
              const SizedBox(height: 20),
              CnButton.filled(
                label: 'Clear all filters',
                background: CnColors.surfaceContainerLow,
                foreground: CnColors.primaryContainer,
                border: CnColors.hairline,
                shadow: const [],
                onPressed: _clearAll,
              ),
            ],
          ),
        ),
      ];
    }

    final q = query.trim();
    final countText =
        items.length == 1 ? '1 RESULT' : '${items.length} RESULTS';
    return [
      // A Wrap, not a Row: the "Sort by: ..." pill is wide, and in a Row it squeezed the count
      // until "1 RESULT" broke one letter per line. Now the controls drop under the count when
      // there is no room for both.
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: 8,
        children: [
          Semantics(
            header: true,
            child: Text(countText,
                style: CnText.antonCustom(
                    size: 34, line: 36, color: CnColors.primaryContainer)),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CnLayoutToggle(),
              const SizedBox(width: 8),
              _SortMenu(
                value: filters.sort,
                onChanged: (s) => ref
                    .read(listingFiltersProvider.notifier)
                    .state = filters.copyWith(sort: s),
              ),
            ],
          ),
        ],
      ),
      const SizedBox(height: 8),
      _FilterRow(chips: chips, onFilters: _openFilters, onReset: _clearAll),
      const SizedBox(height: CnSpace.md),
      CnListingCollection(
        listings: items,
        now: now,
        favourites: favourites,
        onFavourite: (l) => toggleListingFavourite(context, ref, l),
        onOpen: (l) {
          if (q.isNotEmpty) {
            ref.read(recentSearchesProvider.notifier).add(q);
          }
          context.push('/listings/${l.id}');
        },
        onAdd: (l) => addListingToCart(context, ref, l),
      ),
    ];
  }

  List<_ChipData> _activeChips(String category, ListingFilters f) {
    final notifier = ref.read(listingFiltersProvider.notifier);
    return [
      if (category != 'All')
        _ChipData(
          label: category,
          onClose: () =>
              ref.read(selectedCategoryProvider.notifier).state = 'All',
        ),
      if (f.maxDistance < kMaxDistanceKm)
        _ChipData(
          label: 'Distance: < ${f.maxDistance.round()} km',
          onClose: () =>
              notifier.state = f.copyWith(maxDistance: kMaxDistanceKm),
        ),
      if (f.minPrice > 0 || f.maxPrice < kMaxPrice)
        _ChipData(
          label:
              '${formatRwf(f.minPrice).replaceFirst('RWF ', '')}–${formatRwf(f.maxPrice).replaceFirst('RWF ', '')} RWF',
          onClose: () =>
              notifier.state = f.copyWith(minPrice: 0, maxPrice: kMaxPrice),
        ),
      for (final d in f.dietary)
        _ChipData(
          label: dietaryLabel(d),
          onClose: () => notifier.state =
              f.copyWith(dietary: f.dietary.where((x) => x != d).toList()),
        ),
      if (f.fulfillment == 'delivery')
        _ChipData(
          label: 'Delivery',
          onClose: () => notifier.state = f.copyWith(fulfillment: null),
        ),
      for (final a in f.selectedAllergens)
        _ChipData(
          label: 'No $a',
          onClose: () => notifier.state = f.copyWith(
            selectedAllergens:
                f.selectedAllergens.where((x) => x != a).toList(),
          ),
        ),
    ];
  }
}

// ── Header with the search pill ───────────────────────────────────────────────
class _SearchHeader extends StatelessWidget {
  const _SearchHeader({
    required this.controller,
    required this.focus,
    required this.onBack,
    required this.onChanged,
    required this.onSubmitted,
    required this.onClear,
  });

  final TextEditingController controller;
  final FocusNode focus;
  final VoidCallback onBack;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.of(context).padding.top;
    final hasText = controller.text.isNotEmpty;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: CnTopBar.overlay,
      child: ColoredBox(
        color: CnColors.forest,
        child: Padding(
          padding:
              EdgeInsets.fromLTRB(20, inset + (inset > 0 ? 8 : 14), 20, 18),
          child: Column(
            children: [
              const SizedBox(height: 4),
              const FittedBox(
                fit: BoxFit.scaleDown,
                child: CnLogoLockup(fontSize: 24),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Semantics(
                    button: true,
                    label: 'Go back',
                    excludeSemantics: true,
                    onTap: onBack,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: onBack,
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Symbols.chevron_left,
                            size: 28, color: CnColors.primaryContainer),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Container(
                      height: 52,
                      padding: const EdgeInsets.only(left: 16),
                      decoration: BoxDecoration(
                        color: CnColors.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(CnRadius.md),
                      ),
                      child: Row(
                        children: [
                          const Icon(Symbols.search,
                              size: 24, color: CnColors.primaryContainer),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: controller,
                              focusNode: focus,
                              textInputAction: TextInputAction.search,
                              onChanged: onChanged,
                              onSubmitted: onSubmitted,
                              cursorColor: CnColors.primaryContainer,
                              style: CnText.bodyLg
                                  .copyWith(color: CnColors.primaryContainer),
                              decoration: InputDecoration(
                                isCollapsed: true,
                                filled: false,
                                contentPadding: EdgeInsets.zero,
                                hintText: 'Search surplus bakery, meals...',
                                hintStyle: CnText.bodyMd
                                    .copyWith(color: CnColors.onSurfaceVariant),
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
                                child: const SizedBox(
                                  width: 52,
                                  height: 52,
                                  child: Icon(Symbols.close,
                                      size: 22,
                                      color: CnColors.primaryContainer),
                                ),
                              ),
                            )
                          else
                            const SizedBox(width: 12),
                        ],
                      ),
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

// ── Suggestions ───────────────────────────────────────────────────────────────
TextStyle _label() => CnText.monoCustom(
      size: 11,
      line: 16,
      tracking: 0.2,
      color: CnColors.onSurfaceVariant,
    );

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
    final titles =
        ref.watch(trendingSearchesProvider).valueOrNull ?? const <String>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (recents.isNotEmpty) ...[
          Row(
            children: [
              Expanded(child: Text('RECENT SEARCHES', style: _label())),
              CnInlineLink(
                label: 'Clear all',
                style: CnText.bodySemibold.copyWith(
                  color: CnColors.primaryContainer,
                  decoration: TextDecoration.underline,
                ),
                onTap: () => ref.read(recentSearchesProvider.notifier).clear(),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 10,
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
        Text('POPULAR CATEGORIES', style: _label()),
        const SizedBox(height: 12),
        _CategoryGrid(raw: raw, onPick: onPickCategory),
        if (titles.isNotEmpty) ...[
          const SizedBox(height: CnSpace.lg),
          Text('TRENDING SEARCHES IN KIGALI', style: _label()),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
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
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 48),
                      padding: const EdgeInsets.symmetric(horizontal: 22),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(CnRadius.full),
                        border:
                            Border.all(color: CnColors.hairline, width: 1.5),
                      ),
                      child: Text(t,
                          style: CnText.bodyLg
                              .copyWith(color: CnColors.primaryContainer)),
                    ),
                  ),
                ),
            ],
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
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.only(left: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(CnRadius.full),
        border: Border.all(color: CnColors.hairline, width: 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Semantics(
                button: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onTap,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Symbols.schedule,
                          size: 18, color: CnColors.primaryContainer),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: CnText.bodyLg
                              .copyWith(color: CnColors.primaryContainer),
                        ),
                      ),
                    ],
                  ),
                )),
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
                width: 44,
                height: 48,
                child: Icon(Symbols.close,
                    size: 16, color: CnColors.onSurfaceVariant),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The popular categories as coloured tiles (yellow, Moringa, Pepper, cream).
class _CategoryGrid extends StatelessWidget {
  const _CategoryGrid({required this.raw, required this.onPick});

  final List<dynamic> raw;
  final ValueChanged<String> onPick;

  static const _tiles = [
    (CnColors.secondaryContainer, CnColors.primaryContainer),
    (CnColors.primaryContainer, CnColors.secondaryContainer),
    (CnColors.tertiaryContainer, Colors.white),
    (CnColors.surfaceContainerLow, CnColors.primaryContainer),
  ];

  @override
  Widget build(BuildContext context) {
    const chips = kCategoryChips;
    return Column(
      children: [
        for (var i = 0; i < chips.length; i += 2) ...[
          if (i > 0) const SizedBox(height: 12),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var j = i; j < i + 2; j++) ...[
                  if (j > i) const SizedBox(width: 12),
                  Expanded(
                    child: j < chips.length
                        ? _CategoryTile(
                            label: chips[j].label,
                            colors: _tiles[j % _tiles.length],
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
    required this.label,
    required this.colors,
    required this.onTap,
  });

  final String label;
  final (Color, Color) colors;
  final VoidCallback onTap;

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
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(
            color: colors.$1,
            borderRadius: BorderRadius.circular(CnRadius.lg),
          ),
          child: Text(
            label.toUpperCase(),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: CnText.antonCustom(size: 24, line: 26, color: colors.$2),
          ),
        ),
      ),
    );
  }
}

// ── Results ───────────────────────────────────────────────────────────────────
class _ChipData {
  const _ChipData({required this.label, required this.onClose});

  final String label;
  final VoidCallback onClose;
}

/// The yellow filter button, the active filters (dark, with a cross) and
/// "Reset all".
class _FilterRow extends StatelessWidget {
  const _FilterRow({
    required this.chips,
    required this.onFilters,
    required this.onReset,
  });

  final List<_ChipData> chips;
  final VoidCallback onFilters;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Semantics(
          button: true,
          label: 'Open filter modal',
          excludeSemantics: true,
          onTap: onFilters,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onFilters,
            child: Container(
              width: 48,
              height: 48,
              decoration: const BoxDecoration(
                color: CnColors.secondaryContainer,
                shape: BoxShape.circle,
              ),
              child: const Icon(Symbols.filter_list,
                  size: 24, color: CnColors.primaryContainer),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: Row(
              children: [
                for (final c in chips) ...[
                  _FilterChip(data: c),
                  const SizedBox(width: 8),
                ],
                if (chips.isNotEmpty)
                  CnInlineLink(
                    label: 'Reset all',
                    style: CnText.bodySemibold.copyWith(
                      color: CnColors.primaryContainer,
                      decoration: TextDecoration.underline,
                    ),
                    onTap: onReset,
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.data});

  final _ChipData data;

  @override
  Widget build(BuildContext context) {
    final action = data.onClose;
    return Semantics(
      button: true,
      label: 'Remove ${data.label}',
      excludeSemantics: true,
      onTap: action,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: action,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Center(
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: CnColors.primaryContainer,
                borderRadius: BorderRadius.circular(CnRadius.full),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(data.label,
                      style: CnText.labelLg.copyWith(
                          color: CnColors.inverseOnSurface,
                          fontWeight: FontWeight.w600)),
                  const SizedBox(width: 6),
                  const Icon(Symbols.close,
                      size: 16, color: CnColors.inverseOnSurface),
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
    Future<void> open() async {
      final picked = await showCnChoiceSheet<ListingSort>(
        context,
        title: 'Sort by',
        options: [for (final s in ListingSort.values) (s, s.label)],
        selected: value,
      );
      if (picked != null) onChanged(picked);
    }

    return Semantics(
      button: true,
      label: 'Change sort order, now ${value.label}',
      excludeSemantics: true,
      onTap: open,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: open,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(CnRadius.md),
            border: Border.all(color: CnColors.hairline),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Sort by: ${value.label}',
                style: CnText.labelLg.copyWith(
                    color: CnColors.primaryContainer,
                    fontWeight: FontWeight.w700),
              ),
              const SizedBox(width: 4),
              const Icon(Symbols.keyboard_arrow_down,
                  size: 20, color: CnColors.primaryContainer),
            ],
          ),
        ),
      ),
    );
  }
}

class _ResultsSkeleton extends StatelessWidget {
  const _ResultsSkeleton();

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Column(
        children: [
          for (var i = 0; i < 3; i++) ...[
            Container(
              height: 150,
              decoration: BoxDecoration(
                color: CnColors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(CnRadius.xl),
              ),
            ),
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
