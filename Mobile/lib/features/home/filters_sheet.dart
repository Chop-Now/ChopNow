import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_button.dart';
import '../../ui/widgets/cn_text_field.dart';
import 'discovery_providers.dart';
import '../../ui/widgets/cn_sheet.dart';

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
          color: Colors.white,
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(CnRadius.xl)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 48,
              height: 5,
              decoration: BoxDecoration(
                color: CnColors.outlineVariant,
                borderRadius: BorderRadius.circular(CnRadius.full),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 14, 22, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        'FILTERS',
                        style: CnText.antonCustom(
                            size: 32,
                            line: 34,
                            color: CnColors.primaryContainer),
                      ),
                    ),
                  ),
                  CnSheetClose(onTap: () => Navigator.of(context).pop()),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 8, 22, 24),
                children: [
                  _Section(
                    title: 'Sort by',
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final o in ListingSort.values)
                          _Pill(
                            label: o.label,
                            selected: _f.sort == o,
                            onTap: () =>
                                setState(() => _f = _f.copyWith(sort: o)),
                          ),
                      ],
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
                  _Section(
                    title: 'Fulfillment type',
                    child: _FulfillmentCards(
                      value: _f.fulfillment,
                      onChanged: (v) =>
                          setState(() => _f = _f.copyWith(fulfillment: v)),
                    ),
                  ),
                  _DistanceControl(
                    value: _f.maxDistance,
                    onChanged: (v) =>
                        setState(() => _f = _f.copyWith(maxDistance: v)),
                  ),
                  const SizedBox(height: 24),
                  _PriceControl(
                    min: _f.minPrice,
                    max: _f.maxPrice,
                    onChanged: (lo, hi) => setState(
                      () => _f = _f.copyWith(minPrice: lo, maxPrice: hi),
                    ),
                  ),
                ],
              ),
            ),
            DecoratedBox(
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: CnColors.hairline)),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 14, 22, 14),
                  child: Row(
                    children: [
                      CnInlineLink(
                        label: 'Reset',
                        style: CnText.bodySemibold.copyWith(
                          color: CnColors.primaryContainer,
                          decoration: TextDecoration.underline,
                        ),
                        onTap: _reset,
                      ),
                      const SizedBox(width: 18),
                      Expanded(
                        child: CnButton.cta(
                          label: count == 1
                              ? 'Show 1 result'
                              : 'Show $count results',
                          trailing: Symbols.arrow_forward,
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
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title.toUpperCase(),
              style: CnText.monoCustom(
                  size: 11,
                  line: 16,
                  tracking: 0.2,
                  color: CnColors.onSurfaceVariant)),
          const SizedBox(height: 10),
          child,
        ],
      ),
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
          constraints: const BoxConstraints(minHeight: 40),
          padding:
              EdgeInsets.symmetric(horizontal: compact ? 16 : 16, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? CnColors.primaryContainer : Colors.white,
            borderRadius: BorderRadius.circular(CnRadius.full),
            border: selected
                ? null
                : Border.all(color: CnColors.hairline, width: 1.5),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: CnText.labelLg.copyWith(
                  fontWeight: FontWeight.w600,
                  color: selected
                      ? CnColors.inverseOnSurface
                      : CnColors.primaryContainer,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

SliderThemeData _sliderTheme(BuildContext context) =>
    SliderTheme.of(context).copyWith(
      trackHeight: 4,
      activeTrackColor: CnColors.primaryContainer,
      inactiveTrackColor: CnColors.outlineVariant,
      thumbColor: CnColors.sunnyYellow,
      overlayColor: CnColors.sunnyYellow.withValues(alpha: 0.25),
      thumbShape: const _RingThumb(),
      trackShape: const RoundedRectSliderTrackShape(),
      tickMarkShape: SliderTickMarkShape.noTickMark,
    );

/// Yellow dot with a forest ring, as drawn in the design.
class _RingThumb extends SliderComponentShape {
  const _RingThumb();

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => const Size(24, 24);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    final c = context.canvas;
    c.drawCircle(center, 12, Paint()..color = CnColors.primaryContainer);
    c.drawCircle(center, 9.5, Paint()..color = CnColors.sunnyYellow);
  }
}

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
            Expanded(child: _sectionLabel('Maximum distance')),
            Text(
              any ? 'Any distance' : 'Within ${value.round()} km',
              style: CnText.bodySemibold
                  .copyWith(color: CnColors.primaryContainer),
            ),
          ],
        ),
        const SizedBox(height: 6),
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
      ],
    );
  }
}

Widget _sectionLabel(String title) => Text(
      title.toUpperCase(),
      style: CnText.monoCustom(
          size: 11, line: 16, tracking: 0.2, color: CnColors.onSurfaceVariant),
    );

/// Min and Max price boxes. Empty means no limit on that side.
class _PriceControl extends StatefulWidget {
  const _PriceControl({
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final double min;
  final double max;
  final void Function(double lo, double hi) onChanged;

  @override
  State<_PriceControl> createState() => _PriceControlState();
}

class _PriceControlState extends State<_PriceControl> {
  late final TextEditingController _lo = TextEditingController(
      text: widget.min > 0 ? widget.min.round().toString() : '');
  late final TextEditingController _hi = TextEditingController(
      text: widget.max < kMaxPrice ? widget.max.round().toString() : '');

  @override
  void didUpdateWidget(covariant _PriceControl old) {
    super.didUpdateWidget(old);
    // "Reset" clears the boxes.
    if (widget.min <= 0 && old.min > 0 && _lo.text.isNotEmpty) _lo.clear();
    if (widget.max >= kMaxPrice && old.max < kMaxPrice && _hi.text.isNotEmpty) {
      _hi.clear();
    }
  }

  @override
  void dispose() {
    _lo.dispose();
    _hi.dispose();
    super.dispose();
  }

  double _read(TextEditingController c, double empty) {
    final v = double.tryParse(c.text.replaceAll(RegExp(r'[^0-9]'), ''));
    return v == null ? empty : v.clamp(0, 100000000).toDouble();
  }

  void _changed() => widget.onChanged(_read(_lo, 0), _read(_hi, kMaxPrice));

  @override
  Widget build(BuildContext context) {
    Widget box(String label, TextEditingController c, String hint) => Expanded(
          child: CnTextField(
            label: label,
            controller: c,
            hint: hint,
            style: CnFieldStyle.card,
            height: 52,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            maxLength: 9,
            onChanged: (_) => _changed(),
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionLabel('Price range (RWF)'),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            box('Min', _lo, '0'),
            const SizedBox(width: 12),
            box('Max', _hi, '15,000'),
          ],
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
              constraints: const BoxConstraints(minHeight: 76),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: on ? CnColors.surfaceContainerLow : Colors.white,
                borderRadius: BorderRadius.circular(CnRadius.base),
                border: Border.all(
                  color:
                      on ? CnColors.primaryContainer : CnColors.outlineVariant,
                  width: on ? 2 : 1.5,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                          color: CnColors.primaryContainer, width: 2),
                    ),
                    child: on
                        ? Center(
                            child: Container(
                              width: 10,
                              height: 10,
                              decoration: const BoxDecoration(
                                  color: CnColors.primaryContainer,
                                  shape: BoxShape.circle),
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title,
                            style: CnText.bodySemibold
                                .copyWith(color: CnColors.primaryContainer)),
                        Text(sub,
                            style: CnText.labelSm.copyWith(
                                color: CnColors.onSurfaceVariant,
                                fontWeight: FontWeight.w400)),
                      ],
                    ),
                  ),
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
