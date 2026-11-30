import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/utils/listing_display.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_button.dart';
import 'discovery_providers.dart';

/// "Filters" (Stitch: bottom sheet over the results): sort, category, allergens
/// to avoid, how far, price range. Nothing changes until "Show N results" is
/// pressed, and that button counts the results as the choices change.
Future<void> showFiltersSheet(
  BuildContext context,
  WidgetRef ref, {
  required List<dynamic> raw,
}) {
  final filters = ref.read(listingFiltersProvider);
  final category = ref.read(selectedCategoryProvider);
  final query = ref.read(searchQueryProvider);
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: false,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x9900281C),
    builder: (sheetContext) => _FiltersSheet(
      raw: raw,
      query: query,
      initialFilters: filters,
      initialCategory: category,
      onApply: (f, c) {
        ref.read(listingFiltersProvider.notifier).state = f;
        ref.read(selectedCategoryProvider.notifier).state = c;
      },
    ),
  );
}

class _FiltersSheet extends StatefulWidget {
  const _FiltersSheet({
    required this.raw,
    required this.query,
    required this.initialFilters,
    required this.initialCategory,
    required this.onApply,
  });

  final List<dynamic> raw;
  final String query;
  final ListingFilters initialFilters;
  final String initialCategory;
  final void Function(ListingFilters, String) onApply;

  @override
  State<_FiltersSheet> createState() => _FiltersSheetState();
}

class _FiltersSheetState extends State<_FiltersSheet> {
  late ListingFilters _f = widget.initialFilters;
  late String _category = widget.initialCategory;

  int get _count => filterListings(
        widget.raw,
        category: _category,
        query: widget.query,
        filters: _f,
      ).length;

  void _reset() {
    HapticFeedback.selectionClick();
    setState(() {
      _f = const ListingFilters();
      _category = 'All';
    });
  }

  void _apply() {
    widget.onApply(_f, _category);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top + 48;
    final count = _count;
    return Padding(
      padding: EdgeInsets.only(top: top),
      child: Container(
        decoration: const BoxDecoration(
          color: CnColors.surfaceContainerLowest,
          borderRadius: BorderRadius.vertical(top: Radius.circular(40)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 48,
              height: 6,
              decoration: BoxDecoration(
                color: CnColors.surfaceVariant,
                borderRadius: BorderRadius.circular(CnRadius.full),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Row(
                children: [
                  Semantics(
                    button: true,
                    label: 'Close filters',
                    excludeSemantics: true,
                    onTap: () => Navigator.of(context).pop(),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => Navigator.of(context).pop(),
                      child: const SizedBox(
                        width: 44,
                        height: 44,
                        child: Icon(
                          Symbols.close,
                          size: 24,
                          color: CnColors.primary,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      'FILTERS',
                      textAlign: TextAlign.center,
                      style: CnText.displayMd.copyWith(color: CnColors.primary),
                    ),
                  ),
                  CnInlineLink(
                    label: 'Reset',
                    color: CnColors.secondary,
                    style: CnText.labelLg,
                    onTap: _reset,
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  _Section(
                    title: 'Sort by',
                    child: _SortSegments(
                      value: _f.sort,
                      onChanged: (s) => setState(() => _f = _f.copyWith(sort: s)),
                    ),
                  ),
                  _Section(
                    title: 'Category',
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _Pill(
                          label: 'All',
                          selected: _category == 'All',
                          onTap: () => setState(() => _category = 'All'),
                        ),
                        for (final c in kCategoryChips)
                          _Pill(
                            label: c.label,
                            selected: _category == c.label,
                            onTap: () => setState(() => _category = c.label),
                          ),
                      ],
                    ),
                  ),
                  _Section(
                    title: 'Dietary preferences',
                    note: 'Only deals whose shop has marked them so.',
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final d in kDietaryChoices)
                          _Pill(
                            label: d.label,
                            selected: _f.dietary.contains(d.key),
                            compact: true,
                            onTap: () => setState(() {
                              final next = [..._f.dietary];
                              next.contains(d.key)
                                  ? next.remove(d.key)
                                  : next.add(d.key);
                              _f = _f.copyWith(dietary: next);
                            }),
                          ),
                      ],
                    ),
                  ),
                  _Section(
                    title: 'Avoid allergens',
                    note: 'Hides deals whose shop lists the allergen.',
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final a in kAllergenChoices)
                          _Pill(
                            label: a,
                            selected: _f.selectedAllergens.contains(a),
                            compact: true,
                            onTap: () => setState(() {
                              final next = [..._f.selectedAllergens];
                              next.contains(a) ? next.remove(a) : next.add(a);
                              _f = _f.copyWith(selectedAllergens: next);
                            }),
                          ),
                      ],
                    ),
                  ),
                  _Card(
                    child: _DistanceControl(
                      value: _f.maxDistance,
                      onChanged: (v) =>
                          setState(() => _f = _f.copyWith(maxDistance: v)),
                    ),
                  ),
                  const SizedBox(height: 24),
                  _Card(
                    child: _PriceControl(
                      min: _f.minPrice,
                      max: _f.maxPrice,
                      onChanged: (lo, hi) => setState(
                        () => _f = _f.copyWith(minPrice: lo, maxPrice: hi),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  _Section(
                    title: 'Fulfillment type',
                    child: _FulfillmentCards(
                      value: _f.fulfillment,
                      onChanged: (v) =>
                          setState(() => _f = _f.copyWith(fulfillment: v)),
                    ),
                  ),
                ],
              ),
            ),
            DecoratedBox(
              decoration: const BoxDecoration(
                color: CnColors.surfaceContainerLowest,
                boxShadow: [
                  BoxShadow(
                    color: Color(0x0F000000),
                    offset: Offset(0, -8),
                    blurRadius: 20,
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 35,
                        child: CnButton.filled(
                          label: 'Reset',
                          height: 56,
                          background: CnColors.surfaceContainer,
                          foreground: CnColors.primary,
                          shadow: const [],
                          onPressed: _reset,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 65,
                        child: CnButton.cta(
                          label: count == 1
                              ? 'Show 1 result'
                              : 'Show $count results',
                          onPressed: _apply,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child, this.note});

  final String title;
  final String? note;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: CnText.titleSm.copyWith(color: CnColors.primary)),
          if (note != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                note!,
                style: CnText.labelSm.copyWith(
                  color: CnColors.onSurfaceVariant,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: CnColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(CnRadius.base),
      ),
      child: child,
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.compact = false,
  });

  final String label;
  final bool selected;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          constraints: const BoxConstraints(minHeight: 44),
          padding: EdgeInsets.symmetric(horizontal: compact ? 16 : 16, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? CnColors.primary : CnColors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(CnRadius.full),
            boxShadow: selected ? CnShadow.sm : const [],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected) ...[
                const Icon(
                  Symbols.check,
                  size: 16,
                  color: CnColors.secondaryFixed,
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: CnText.labelMd.copyWith(
                  color: selected ? CnColors.secondaryFixed : CnColors.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SortSegments extends StatelessWidget {
  const _SortSegments({required this.value, required this.onChanged});

  final ListingSort value;
  final ValueChanged<ListingSort> onChanged;

  static const _options = [
    ListingSort.distance,
    ListingSort.ending,
    ListingSort.priceAsc,
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: CnColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(CnRadius.full),
      ),
      child: Row(
        children: [
          for (final o in _options)
            Expanded(
              child: Semantics(
                button: true,
                selected: value == o,
                label: o.label,
                excludeSemantics: true,
                onTap: () => onChanged(o),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(o),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    constraints: const BoxConstraints(minHeight: 44),
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: value == o ? CnColors.primary : Colors.transparent,
                      borderRadius: BorderRadius.circular(CnRadius.full),
                      boxShadow: value == o ? CnShadow.sm : const [],
                    ),
                    // One line always: the label scales down rather than wrap.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (value == o) ...[
                            const Icon(
                              Symbols.check,
                              size: 16,
                              color: CnColors.secondaryFixed,
                            ),
                            const SizedBox(width: 2),
                          ],
                          Text(
                            o.label,
                            maxLines: 1,
                            style: CnText.labelMd.copyWith(
                              color: value == o
                                  ? CnColors.onPrimary
                                  : CnColors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

SliderThemeData _sliderTheme(BuildContext context) =>
    SliderTheme.of(context).copyWith(
      trackHeight: 10,
      activeTrackColor: CnColors.primary,
      inactiveTrackColor: CnColors.surfaceVariant,
      thumbColor: CnColors.primary,
      overlayColor: CnColors.primary.withValues(alpha: 0.12),
      rangeThumbShape: const RoundRangeSliderThumbShape(enabledThumbRadius: 12),
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 12),
      trackShape: const RoundedRectSliderTrackShape(),
      rangeTrackShape: const RoundedRectRangeSliderTrackShape(),
      tickMarkShape: SliderTickMarkShape.noTickMark,
      rangeTickMarkShape: const RoundRangeSliderTickMarkShape(tickMarkRadius: 0),
    );

class _DistanceControl extends StatelessWidget {
  const _DistanceControl({required this.value, required this.onChanged});

  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final any = value >= kMaxDistanceKm;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Maximum distance',
                style: CnText.titleSm.copyWith(color: CnColors.primary),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: CnColors.primary,
                borderRadius: BorderRadius.circular(CnRadius.full),
                boxShadow: CnShadow.sm,
              ),
              child: Text(
                any ? 'Any distance' : 'Within ${value.round()} km',
                style: CnText.labelMd.copyWith(color: CnColors.onPrimary),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        SliderTheme(
          data: _sliderTheme(context),
          child: Semantics(
            label: 'Maximum distance',
            value: any ? 'Any distance' : '${value.round()} kilometres',
            child: Slider(
              min: 1,
              max: kMaxDistanceKm,
              divisions: (kMaxDistanceKm - 1).round(),
              value: value.clamp(1, kMaxDistanceKm),
              onChanged: onChanged,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final l in const ['1 km', '5 km', '10 km', '15 km'])
                Text(
                  l,
                  style: CnText.labelSm.copyWith(
                    color: CnColors.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PriceControl extends StatelessWidget {
  const _PriceControl({
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final double min;
  final double max;
  final void Function(double lo, double hi) onChanged;

  String _fmt(double v, {bool top = false}) {
    final s = formatRwf(v).replaceFirst('RWF ', '');
    return top && v >= kMaxPrice ? '$s+' : s;
  }

  @override
  Widget build(BuildContext context) {
    Widget box(String label, String value) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: CnColors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(CnRadius.base),
              boxShadow: CnShadow.sm,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: CnText.labelSm.copyWith(
                    color: CnColors.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text.rich(
                  TextSpan(
                    text: value,
                    children: [
                      TextSpan(
                        text: ' RWF',
                        style: CnText.labelSm.copyWith(color: CnColors.primary),
                      ),
                    ],
                  ),
                  style: CnText.priceDisplay.copyWith(color: CnColors.primary),
                ),
              ],
            ),
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Price range (RWF)',
                style: CnText.titleSm.copyWith(color: CnColors.primary),
              ),
            ),
            Text(
              'Drag to adjust',
              style: CnText.labelSm.copyWith(
                color: CnColors.onSurfaceVariant,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            box('Min Price', _fmt(min)),
            const SizedBox(width: 12),
            box('Max Price', _fmt(max, top: true)),
          ],
        ),
        const SizedBox(height: 4),
        SliderTheme(
          data: _sliderTheme(context).copyWith(
            activeTrackColor: CnColors.secondary,
            thumbColor: CnColors.secondary,
          ),
          child: Semantics(
            label: 'Price range',
            child: RangeSlider(
              min: 0,
              max: kMaxPrice,
              divisions: 30,
              values: RangeValues(min.clamp(0, kMaxPrice), max.clamp(0, kMaxPrice)),
              onChanged: (v) => onChanged(v.start, v.end),
            ),
          ),
        ),
      ],
    );
  }
}


/// Dietary tags a shop can mark a deal with (the server's list).
class DietaryChoice {
  const DietaryChoice(this.key, this.label);
  final String key;
  final String label;
}

const List<DietaryChoice> kDietaryChoices = [
  DietaryChoice('vegetarian', 'Vegetarian'),
  DietaryChoice('vegan', 'Vegan'),
  DietaryChoice('halal', 'Halal'),
  DietaryChoice('gluten-free', 'Gluten-free'),
];

/// Pickup / Delivery. Every deal can be collected, so Pickup shows everything;
/// Delivery narrows to the deals whose shop offers delivery. Tapping the chosen
/// card again clears it.
class _FulfillmentCards extends StatelessWidget {
  const _FulfillmentCards({required this.value, required this.onChanged});

  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget card(String key, IconData icon, String title, String sub) {
      final on = value == key;
      void tap() {
        HapticFeedback.selectionClick();
        onChanged(on ? null : key);
      }

      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          label: '$title, $sub',
          excludeSemantics: true,
          onTap: tap,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: tap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              constraints: const BoxConstraints(minHeight: 88),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: on ? CnColors.primary : CnColors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(CnRadius.base),
                boxShadow: on ? CnShadow.sm : const [],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Icon(icon,
                          size: 22,
                          color: on ? CnColors.secondaryFixed : CnColors.primary),
                      on
                          ? const Icon(Symbols.check_circle,
                              size: 20, fill: 1, color: CnColors.secondaryFixed)
                          : Container(
                              width: 20,
                              height: 20,
                              decoration: const BoxDecoration(
                                color: CnColors.surfaceVariant,
                                shape: BoxShape.circle,
                              ),
                            ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(title,
                      style: CnText.bodySemibold.copyWith(
                          color: on ? CnColors.onPrimary : CnColors.primary)),
                  Text(sub,
                      style: CnText.labelSm.copyWith(
                          color: on
                              ? CnColors.onPrimary
                              : CnColors.onSurfaceVariant,
                          fontWeight: FontWeight.w400)),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        card('pickup', Symbols.storefront, 'Pickup', 'At the shop'),
        const SizedBox(width: 12),
        card('delivery', Symbols.two_wheeler, 'Delivery', 'To your door'),
      ],
    );
  }
}
