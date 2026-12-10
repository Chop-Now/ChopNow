import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/utils/vendor_dashboard.dart' show groupedNumber;
import '../../../core/utils/vendor_listing.dart';
import '../../../ui/cn_tokens.dart';
import '../../../ui/widgets/cn_banner.dart';
import '../../../ui/widgets/cn_button.dart';
import '../verification/verification_kit.dart' show VerifyPanel, myShopProvider;
import 'listing_form_kit.dart';
import 'listing_form_state.dart';

/// Stitch flow 9B, new listing step 2 of 2: pickup window, allergens, dietary
/// tags, a preview of the customer's card, then Publish or Save as draft.
class NewListingStep2Screen extends ConsumerStatefulWidget {
  const NewListingStep2Screen({super.key, this.clock = DateTime.now});

  final DateTime Function() clock;

  @override
  ConsumerState<NewListingStep2Screen> createState() => _NewListingStep2State();
}

class _NewListingStep2State extends ConsumerState<NewListingStep2Screen> {
  final _allergen = TextEditingController();
  bool _busy = false;
  bool _asDraft = false;
  bool _customOpen = false;
  String? _problem;

  @override
  void initState() {
    super.initState();
    final d = ref.read(listingDraftProvider);
    if (d.from == null || d.to == null || d.day == null) {
      final w = defaultWindow(widget.clock());
      final start = defaultStartDay(widget.clock(), w.to);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.read(listingDraftProvider.notifier).update((x) =>
            x.copyWith(day: start, endDay: start, from: w.from, to: w.to));
      });
    }
  }

  @override
  void dispose() {
    _allergen.dispose();
    super.dispose();
  }

  Future<void> _time(bool from) async {
    final d = ref.read(listingDraftProvider);
    final t = await pickTime(
        context, (from ? d.from : d.to) ?? const TimeOfDayLite(17, 0));
    if (t == null) return;
    ref
        .read(listingDraftProvider.notifier)
        .update((x) => from ? x.copyWith(from: t) : x.copyWith(to: t));
    setState(() => _problem = null);
  }

  /// The day the listing goes live. If it is moved past the end day, the end
  /// day follows it, so the end can never come before the start.
  Future<void> _startDay() async {
    final now = widget.clock();
    final d = ref.read(listingDraftProvider);
    final picked = await pickDay(
        context, now, d.day == null ? null : kigaliTimeLocal(d.day!),
        help: 'Day the listing goes live');
    if (picked == null) return;
    final start = kigaliNoon(picked);
    ref.read(listingDraftProvider.notifier).update((x) {
      final end = x.endDay;
      final endBefore = end == null || kigaliTimeLocal(end).isBefore(picked);
      return x.copyWith(day: start, endDay: endBefore ? start : end);
    });
    setState(() => _problem = null);
  }

  /// The day the listing ends (never before the start day).
  Future<void> _endDay() async {
    final now = widget.clock();
    final d = ref.read(listingDraftProvider);
    final start = d.day ?? now;
    final picked = await pickDay(context, now,
        kigaliTimeLocal(d.endDay ?? start),
        first: kigaliTimeLocal(start), help: 'Day the listing ends');
    if (picked == null) return;
    ref
        .read(listingDraftProvider.notifier)
        .update((x) => x.copyWith(endDay: kigaliNoon(picked)));
    setState(() => _problem = null);
  }

  /// Tapping a lit allergen chip takes it off; an unlit one puts it on.
  void _toggleAllergen(String label, bool on) {
    final n = ref.read(listingDraftProvider.notifier);
    if (on) {
      n.removeAllergen(label);
    } else {
      n.addAllergen(label);
    }
    HapticFeedback.selectionClick();
  }

  void _addAllergen([String? v]) {
    ref.read(listingDraftProvider.notifier).addAllergen(v ?? _allergen.text);
    _allergen.clear();
    HapticFeedback.selectionClick();
    setState(() {});
  }

  Future<void> _save({required bool publish}) async {
    final now = widget.clock();
    final d0 = ref.read(listingDraftProvider);
    final fallback = defaultWindow(now);
    final from = d0.from ?? fallback.from,
        to = d0.to ?? fallback.to,
        day = d0.day ?? defaultStartDay(now, fallback.to),
        endDay = d0.endDay ?? day;
    // What the screen shows is what gets saved.
    ref
        .read(listingDraftProvider.notifier)
        .update((x) => x.copyWith(day: day, endDay: endDay, from: from, to: to));
    final w = pickupWindowFor(day, from, to, endDay: endDay);
    final issue = windowProblem(w.from, w.until, now);
    if (issue != null) {
      setState(() => _problem = issue);
      HapticFeedback.mediumImpact();
      return;
    }
    setState(() {
      _busy = true;
      _asDraft = !publish;
      _problem = null;
    });
    try {
      final saved = await ref.read(listingSaverProvider)(publish: publish);
      HapticFeedback.mediumImpact();
      if (!mounted) return;
      if (publish) {
        context.go('/business/listings/published', extra: saved.listing);
      } else {
        ref.read(listingDraftProvider.notifier).reset();
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Saved as a draft'),
          behavior: SnackBarBehavior.floating,
        ));
        context.go('/business/listings');
      }
    } on ListingSaveException catch (e) {
      if (mounted) setState(() => _problem = e.message);
    } catch (_) {
      if (mounted) {
        setState(() =>
            _problem = "We couldn't save your listing. Please try again.");
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = ref.watch(listingDraftProvider);
    final now = widget.clock();
    final from = d.from ?? const TimeOfDayLite(17, 0);
    final to = d.to ?? const TimeOfDayLite(19, 0);
    final day = d.day ?? defaultStartDay(now, to);
    final w = pickupWindowFor(day, from, to, endDay: d.endDay ?? day);
    final live = liveForLabel(w.from, w.until);
    final hint = live.isEmpty
        ? 'The end must be after the start. Check the dates and times.'
        : live;

    // The chips: the five quick ones, then anything typed by hand.
    bool has(String x) =>
        d.allergens.any((e) => e.toLowerCase() == x.toLowerCase());
    final custom = [
      for (final x in d.allergens)
        if (!kQuickAllergens.any((q) => q.toLowerCase() == x.toLowerCase())) x,
    ];

    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          const VerifyPanel(
            step: 2,
            total: 2,
            phase: 'New listing',
            title: 'Pickup and details.',
            fallback: '/business/listings/new',
          ),
          Expanded(
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(
                  CnSpace.margin, CnSpace.md + 4, CnSpace.margin, CnSpace.xl),
              children: [
                const _SectionTitle('When is it available?'),
                const SizedBox(height: 4),
                Text(
                    'Customers can see and order this listing from the start until the end.',
                    style: CnText.labelMd.copyWith(
                        color: CnColors.onSurfaceVariant,
                        fontWeight: FontWeight.w400)),
                const SizedBox(height: CnSpace.md),
                const FormLabel('Goes live', required: true),
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: PickerBox(
                        value: dayLabel(w.from, now),
                        icon: Symbols.edit_calendar,
                        onTap: _startDay,
                        semanticsLabel:
                            'Start date, ${dayLabel(w.from, now)}. Change day',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: PickerBox(
                        value: from.label,
                        icon: Symbols.schedule,
                        onTap: () => _time(true),
                        semanticsLabel: 'Start time, ${from.label}',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: CnSpace.md),
                const FormLabel('Ends', required: true),
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: PickerBox(
                        value: dayLabel(w.until, now),
                        icon: Symbols.edit_calendar,
                        onTap: _endDay,
                        semanticsLabel:
                            'End date, ${dayLabel(w.until, now)}. Change day',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: PickerBox(
                        value: to.label,
                        icon: Symbols.schedule,
                        onTap: () => _time(false),
                        semanticsLabel: 'End time, ${to.label}',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(hint,
                    style: CnText.labelMd.copyWith(
                        color: live.isEmpty
                            ? CnColors.error
                            : CnColors.onSurfaceVariant,
                        fontWeight: FontWeight.w400)),
                const SizedBox(height: CnSpace.md),
                const _SectionTitle('Allergen information'),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final q in kQuickAllergens)
                      ToggleChip(
                          label: q,
                          on: has(q),
                          onTap: () => _toggleAllergen(q, has(q))),
                    for (final x in custom)
                      ToggleChip(
                          label: x,
                          on: true,
                          onTap: () => _toggleAllergen(x, true)),
                    ToggleChip(
                      label: '+ Custom',
                      on: false,
                      onTap: () => setState(() => _customOpen = !_customOpen),
                    ),
                  ],
                ),
                if (_customOpen) ...[
                  const SizedBox(height: 8),
                  Container(
                    height: 52,
                    padding: const EdgeInsets.only(left: 16),
                    decoration: BoxDecoration(
                      color: CnColors.surfaceContainerLowest,
                      borderRadius: BorderRadius.circular(CnRadius.md),
                      border: Border.all(color: CnColors.outlineVariant),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _allergen,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _addAllergen(),
                            style: CnText.bodyLg
                                .copyWith(color: CnColors.onSurface),
                            decoration: InputDecoration(
                              isCollapsed: true,
                              contentPadding: EdgeInsets.zero,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              filled: false,
                              hintText: 'for example Sesame, Celery',
                              hintStyle: CnText.bodyLg
                                  .copyWith(color: CnColors.outline),
                            ),
                          ),
                        ),
                        Semantics(
                          button: true,
                          label: 'Add custom allergen',
                          excludeSemantics: true,
                          onTap: _addAllergen,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: _addAllergen,
                            child: const SizedBox(
                                width: 52,
                                height: 52,
                                child: Icon(Symbols.add,
                                    size: 22,
                                    color: CnColors.primaryContainer)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: CnSpace.md),
                const _SectionTitle('Dietary tags'),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final t in kDietaryTags)
                      ToggleChip(
                        label: t.label,
                        on: d.dietary.contains(t.key),
                        onTap: () => ref
                            .read(listingDraftProvider.notifier)
                            .toggleDietary(t.key),
                      ),
                  ],
                ),
                const SizedBox(height: CnSpace.md),
                const _SectionTitle('How customers get it'),
                const SizedBox(height: 10),
                DeliveryOption(
                  value: d.delivery,
                  onChanged: (v) => ref
                      .read(listingDraftProvider.notifier)
                      .update((x) => x.copyWith(delivery: v)),
                ),
                const SizedBox(height: CnSpace.lg),
                Text('CUSTOMER PREVIEW',
                    style: CnText.monoCustom(
                        size: 11,
                        line: 16,
                        tracking: 0.2,
                        color: CnColors.onSurfaceVariant)),
                const SizedBox(height: 10),
                _Preview(draft: d, window: w, now: now),
                if (_problem != null) ...[
                  const SizedBox(height: CnSpace.md),
                  CnBanner.error(_problem!),
                ],
                const SizedBox(height: CnSpace.md),
                CnButton.cta(
                  label: 'Publish listing',
                  trailing: Symbols.arrow_forward,
                  loading: _busy && !_asDraft,
                  onPressed: _busy ? null : () => _save(publish: true),
                ),
                const SizedBox(height: 10),
                CnButton.filled(
                  label: 'Save as draft',
                  background: CnColors.surfaceContainerLow,
                  foreground: CnColors.primary,
                  border: CnColors.outlineVariant,
                  shadow: const [],
                  onPressed: _busy ? null : () => _save(publish: false),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A calendar picker works in the phone's local date; show it the Kigali day.
DateTime kigaliTimeLocal(DateTime instant) {
  final k = instant.toUtc().add(const Duration(hours: 2));
  return DateTime(k.year, k.month, k.day);
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Semantics(
        header: true,
        child: Text(title.toUpperCase(),
            style: CnText.antonCustom(
                size: 24, line: 28, color: CnColors.primary)),
      );
}

/// The listing as a customer's card will show it (design I10).
class _Preview extends ConsumerWidget {
  const _Preview(
      {required this.draft, required this.window, required this.now});

  final ListingDraft draft;
  final ({DateTime from, DateTime until}) window;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shop = ref.watch(myShopProvider).valueOrNull;
    final off = discountPercent(draft.originalNum, draft.offerNum);
    final area = shop?.address?.split(',').first.trim();
    final photo = draft.photo;
    final meta = [
      if (draft.category != null) categoryLabel(draft.category),
      if (area != null && area.isNotEmpty) area,
    ].join(' · ').toUpperCase();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: CnColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(CnRadius.lg),
        border: Border.all(color: CnColors.outlineVariant),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(CnRadius.md),
            child: SizedBox(
              width: 96,
              height: 100,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (photo != null)
                    Image.file(File(photo.path),
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const ColoredBox(
                            color: CnColors.surfaceContainer,
                            child: Center(
                                child: Icon(Symbols.image,
                                    size: 32, color: CnColors.outlineVariant))))
                  else
                    const ColoredBox(
                        color: CnColors.surfaceContainer,
                        child: Center(
                            child: Icon(Symbols.restaurant,
                                size: 32, color: CnColors.outlineVariant))),
                  if (off != null)
                    Positioned(
                      left: 6,
                      top: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                            color: CnColors.tertiaryContainer,
                            borderRadius: BorderRadius.circular(CnRadius.sm)),
                        child: Text('-$off%',
                            style: CnText.monoCustom(
                                size: 10,
                                line: 12,
                                weight: FontWeight.w700,
                                tracking: 0.1,
                                color: Colors.white)),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (meta.isNotEmpty)
                  Text(meta,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: CnText.monoCustom(
                          size: 10,
                          line: 14,
                          tracking: 0.12,
                          color: CnColors.onSurfaceVariant)),
                const SizedBox(height: 4),
                Text(
                    draft.name.trim().isEmpty
                        ? 'Your product name'
                        : draft.name.trim(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: CnText.headlineMd
                        .copyWith(color: CnColors.primaryContainer)),
                const SizedBox(height: 2),
                Text(
                  windowLine(window.from, window.until, now),
                  style: CnText.labelMd.copyWith(
                      color: CnColors.onSurfaceVariant,
                      fontWeight: FontWeight.w400),
                ),
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.end,
                        children: [
                          Text('RWF ${groupedNumber(draft.offerNum)}',
                              style: CnText.antonCustom(
                                  size: 22, line: 26, color: CnColors.primary)),
                          if (off != null)
                            Text(groupedNumber(draft.originalNum),
                                style: CnText.labelMd.copyWith(
                                    color: CnColors.outline,
                                    decoration: TextDecoration.lineThrough,
                                    fontWeight: FontWeight.w400)),
                        ],
                      ),
                    ),
                    ExcludeSemantics(
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                            color: CnColors.primaryContainer,
                            borderRadius: BorderRadius.circular(CnRadius.md)),
                        child: const Icon(Symbols.add,
                            size: 22, color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
