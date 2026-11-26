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
import '../../profile/account_kit.dart';
import '../verification/verification_kit.dart' show StepHeader, myShopProvider;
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
  String? _problem;

  @override
  void initState() {
    super.initState();
    final d = ref.read(listingDraftProvider);
    if (d.from == null || d.to == null || d.day == null) {
      final w = defaultWindow(widget.clock());
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.read(listingDraftProvider.notifier).update((x) => x.copyWith(day: widget.clock(), from: w.from, to: w.to));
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
    final t = await pickTime(context, (from ? d.from : d.to) ?? const TimeOfDayLite(17, 0));
    if (t == null) return;
    ref.read(listingDraftProvider.notifier).update((x) => from ? x.copyWith(from: t) : x.copyWith(to: t));
    setState(() => _problem = null);
  }

  Future<void> _day() async {
    final now = widget.clock();
    final d = ref.read(listingDraftProvider);
    final picked = await pickDay(context, now, d.day == null ? null : kigaliTimeLocal(d.day!));
    if (picked == null) return;
    ref.read(listingDraftProvider.notifier).update((x) => x.copyWith(day: kigaliNoon(picked)));
    setState(() => _problem = null);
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
    final from = d0.from ?? fallback.from, to = d0.to ?? fallback.to, day = d0.day ?? now;
    // What the screen shows is what gets saved.
    ref.read(listingDraftProvider.notifier).update((x) => x.copyWith(day: day, from: from, to: to));
    final w = pickupWindowFor(day, from, to);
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
      if (mounted) setState(() => _problem = "We couldn't save your listing. Please try again.");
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
    final day = d.day ?? now;
    final w = pickupWindowFor(day, from, to);
    final hours = (to.minutes - from.minutes) / 60;
    final hint = hours <= 0
        ? 'Closing time must be after opening time'
        : '${hours == hours.roundToDouble() ? hours.round() : hours.toStringAsFixed(1)}-hour ${from.hour >= 16 ? 'evening ' : ''}pickup window';

    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          const AccountTopBar(title: 'New Listing', fallback: '/business/listings/new'),
          Expanded(
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(CnSpace.margin, CnSpace.md, CnSpace.margin, CnSpace.xl),
              children: [
                const StepHeader(step: 2, total: 2, label: 'Pickup & Details'),
                const SizedBox(height: CnSpace.lg),
                Text('Pickup window & details',
                    style: CnText.displayMd.copyWith(color: CnColors.primary, height: 1.2)),
                const SizedBox(height: 4),
                Text('Set when customers can collect their surplus food in Kigali.',
                    style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
                const SizedBox(height: CnSpace.lg),
                const _SectionTitle(icon: Symbols.schedule, title: 'Pickup window', tag: 'Required'),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const FormLabel('From time', required: true),
                          PickerBox(
                            value: from.label,
                            onTap: () => _time(true),
                            semanticsLabel: 'From time, ${from.label}',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const FormLabel('To time', required: true),
                          PickerBox(
                            value: to.label,
                            onTap: () => _time(false),
                            semanticsLabel: 'To time, ${to.label}',
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text('⏰ $hint',
                    style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                const SizedBox(height: CnSpace.md),
                const FormLabel('Available until date & time', required: true),
                PickerBox(
                  value: untilLabel(w.until, now),
                  icon: Symbols.edit_calendar,
                  onTap: _day,
                  semanticsLabel: 'Available until, ${untilLabel(w.until, now)}. Change day',
                ),
                const SizedBox(height: 6),
                Text('Customers see your listing during this window.',
                    style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                const SizedBox(height: CnSpace.lg),
                const _SectionTitle(icon: Symbols.warning, title: 'Allergen information', tag: 'Transparency'),
                const SizedBox(height: 10),
                if (d.allergens.isNotEmpty)
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final a in d.allergens)
                        _RemovableChip(
                          label: a,
                          onRemove: () {
                            ref.read(listingDraftProvider.notifier).removeAllergen(a);
                            HapticFeedback.selectionClick();
                          },
                        ),
                    ],
                  ),
                const SizedBox(height: 8),
                Container(
                  height: 52,
                  padding: const EdgeInsets.only(left: 16),
                  decoration: BoxDecoration(
                    color: CnColors.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(CnRadius.full),
                    boxShadow: CnShadow.sm,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _allergen,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => _addAllergen(),
                          style: CnText.bodyMd.copyWith(color: CnColors.onSurface),
                          decoration: InputDecoration(
                            isCollapsed: true,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                            hintText: 'for example Nuts, Dairy, Gluten',
                            hintStyle: CnText.bodyMd.copyWith(color: CnColors.outline),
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
                              width: 52, height: 52, child: Icon(Symbols.add, size: 22, color: CnColors.primaryContainer)),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text('Common quick-add:',
                        style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final a in kQuickAllergens)
                      if (!d.allergens.any((e) => e.toLowerCase() == a.toLowerCase()))
                        ToggleChip(label: '+ $a', on: false, onTap: () => _addAllergen(a)),
                  ],
                ),
                const SizedBox(height: CnSpace.md),
                const _SectionTitle(icon: Symbols.local_offer, title: 'Dietary tags', tag: 'Transparency'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final t in kDietaryTags)
                      ToggleChip(
                        label: t.label,
                        on: d.dietary.contains(t.key),
                        onTap: () => ref.read(listingDraftProvider.notifier).toggleDietary(t.key),
                      ),
                  ],
                ),
                const SizedBox(height: CnSpace.lg),
                Row(
                  children: [
                    Text('Customer preview', style: CnText.headlineMd.copyWith(color: CnColors.primary)),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text('(How it appears in app)',
                          style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _Preview(draft: d, window: w, now: now),
                if (_problem != null) ...[
                  const SizedBox(height: CnSpace.md),
                  CnBanner.error(_problem!),
                ],
                const SizedBox(height: CnSpace.lg),
                CnButton.cta(
                  label: 'Publish listing',
                  trailing: Symbols.rocket_launch,
                  loading: _busy && !_asDraft,
                  onPressed: _busy ? null : () => _save(publish: true),
                ),
                const SizedBox(height: 8),
                Center(
                  child: CnButton.text(
                    label: 'Save as draft',
                    onPressed: _busy ? null : () => _save(publish: false),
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

/// A calendar picker works in the phone's local date; show it the Kigali day.
DateTime kigaliTimeLocal(DateTime instant) {
  final k = instant.toUtc().add(const Duration(hours: 2));
  return DateTime(k.year, k.month, k.day);
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.icon, required this.title, required this.tag});

  final IconData icon;
  final String title;
  final String tag;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Icon(icon, size: 22, color: CnColors.primaryContainer),
          const SizedBox(width: 8),
          Expanded(child: Text(title, style: CnText.headlineMd.copyWith(color: CnColors.primary))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(color: CnColors.surfaceContainer, borderRadius: BorderRadius.circular(CnRadius.full)),
            child: Text(tag, style: CnText.labelSm.copyWith(color: CnColors.onSurfaceVariant)),
          ),
        ],
      );
}

class _RemovableChip extends StatelessWidget {
  const _RemovableChip({required this.label, required this.onRemove});

  final String label;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.only(left: 14),
        decoration: BoxDecoration(
          color: CnColors.secondaryFixed,
          borderRadius: BorderRadius.circular(CnRadius.full),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: CnText.labelMd.copyWith(color: CnColors.onSecondaryContainer)),
            ),
            Semantics(
              button: true,
              label: 'Remove $label',
              excludeSemantics: true,
              onTap: onRemove,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onRemove,
                child: const SizedBox(width: 44, height: 44, child: Icon(Symbols.close, size: 16, color: CnColors.onSecondaryContainer)),
              ),
            ),
          ],
        ),
      );
}

/// The listing as a customer's card will show it.
class _Preview extends ConsumerWidget {
  const _Preview({required this.draft, required this.window, required this.now});

  final ListingDraft draft;
  final ({DateTime from, DateTime until}) window;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shop = ref.watch(myShopProvider).valueOrNull;
    final off = discountPercent(draft.originalNum, draft.offerNum);
    final save = savingPerUnit(draft.originalNum, draft.offerNum);
    final area = shop?.address?.split(',').first.trim();
    final photo = draft.photo;

    return Container(
      decoration: BoxDecoration(
        color: CnColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(CnRadius.lg),
        boxShadow: CnShadow.md,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 150,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (photo != null)
                  Image.file(File(photo.path),
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const ColoredBox(
                          color: CnColors.surfaceContainer,
                          child: Center(child: Icon(Symbols.image, size: 40, color: CnColors.outlineVariant))))
                else
                  const ColoredBox(
                      color: CnColors.surfaceContainer,
                      child: Center(child: Icon(Symbols.restaurant, size: 40, color: CnColors.outlineVariant))),
                Positioned(
                  left: 10,
                  top: 10,
                  child: Wrap(
                    spacing: 6,
                    children: [
                      if (off != null) _PreviewTag('Discount $off%', CnColors.secondaryContainer, CnColors.primaryContainer),
                      _PreviewTag('${draft.stockNum} left', CnColors.surfaceContainerLowest, CnColors.primary),
                    ],
                  ),
                ),
                Positioned(
                  right: 10,
                  top: 10,
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                        color: CnColors.surfaceContainerLowest.withValues(alpha: 0.92), shape: BoxShape.circle),
                    child: const Icon(Symbols.favorite, size: 20, color: CnColors.onSurface),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Symbols.storefront, size: 16, color: CnColors.onSurfaceVariant),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        [if (shop != null) shop.name, if (area != null && area.isNotEmpty) area].join(' • '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(draft.name.trim().isEmpty ? 'Your product name' : draft.name.trim(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: CnText.titleSm.copyWith(color: CnColors.primary)),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(priceLabel(draft.offerNum), style: CnText.headlineMd.copyWith(color: CnColors.secondary)),
                    if (off != null)
                      Text(priceLabel(draft.originalNum),
                          style: CnText.labelMd.copyWith(
                              color: CnColors.outline, decoration: TextDecoration.lineThrough, fontWeight: FontWeight.w400)),
                  ],
                ),
                if (save != null)
                  Text('You save customers ${groupedNumber(save)} RWF per ${unitSingular(draft.unit)}',
                      style: CnText.labelMd.copyWith(color: CnColors.primaryContainer)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Symbols.cloud_download, size: 16, color: CnColors.onSurfaceVariant),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${_dayWord(window.from, now)}, ${kigaliClockUpper(window.from)} – ${kigaliClockUpper(window.until)}',
                        style: CnText.labelMd.copyWith(color: CnColors.onSurface),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration:
                          BoxDecoration(color: CnColors.primaryFixed, borderRadius: BorderRadius.circular(CnRadius.full)),
                      child: Text('Pickup', style: CnText.labelSm.copyWith(color: CnColors.onPrimaryFixedVariant)),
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

String _dayWord(DateTime t, DateTime now) {
  final a = t.toUtc().add(const Duration(hours: 2)), b = now.toUtc().add(const Duration(hours: 2));
  if (a.year == b.year && a.month == b.month && a.day == b.day) return 'Today';
  final n = b.add(const Duration(days: 1));
  if (a.year == n.year && a.month == n.month && a.day == n.day) return 'Tomorrow';
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${a.day} ${m[a.month - 1]}';
}

class _PreviewTag extends StatelessWidget {
  const _PreviewTag(this.text, this.bg, this.fg);

  final String text;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(CnRadius.full)),
        child: Text(text, style: CnText.labelSm.copyWith(color: fg)),
      );
}
