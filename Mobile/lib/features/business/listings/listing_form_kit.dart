import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/utils/vendor_dashboard.dart' show groupedNumber;
import '../../../core/utils/vendor_listing.dart';
import '../../../ui/cn_tokens.dart';
import '../../../ui/widgets/cn_image.dart';
import 'listing_form_state.dart';
import '../../../ui/widgets/cn_sheet.dart';

/// Pieces shared by the new-listing steps and the edit screen (Stitch flow 9B).

/// A small bold label above a form control (designs I9-I12). [required] is
/// kept for the call sites that mark it, but the design draws no star.
class FormLabel extends StatelessWidget {
  const FormLabel(this.text, {super.key, this.required = false, this.trailing});

  final String text;
  final bool required;
  final String? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          children: [
            Expanded(
              child: Text(text,
                  style: CnText.bodySemibold.copyWith(color: CnColors.primary)),
            ),
            if (trailing != null)
              Text(trailing!,
                  style: CnText.monoCustom(
                      size: 11,
                      line: 16,
                      tracking: 0.1,
                      color: CnColors.onSurfaceVariant)),
          ],
        ),
      );
}

class FieldError extends StatelessWidget {
  const FieldError(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Symbols.error, size: 16, color: CnColors.error),
            const SizedBox(width: 6),
            Expanded(
                child: Text(text,
                    style: CnText.labelMd.copyWith(color: CnColors.error))),
          ],
        ),
      );
}

/// A white pill-shaped tap target that shows a chosen value: category, unit,
/// time, date. Opens whatever [onTap] opens.
class PickerBox extends StatelessWidget {
  const PickerBox({
    super.key,
    required this.value,
    required this.onTap,
    this.hint = 'Select',
    this.icon = Symbols.expand_more,
    this.semanticsLabel,
    this.error = false,
    this.minHeight = 52,
  });

  final String? value;
  final String hint;
  final IconData icon;
  final VoidCallback onTap;
  final String? semanticsLabel;
  final bool error;
  final double minHeight;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: semanticsLabel ?? value ?? hint,
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            constraints: BoxConstraints(minHeight: minHeight),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: CnColors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(CnRadius.md),
              border: Border.all(
                  color: error ? CnColors.error : CnColors.outlineVariant,
                  width: error ? 1.5 : 1),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(value ?? hint,
                      style: CnText.bodyLg.copyWith(
                          color: value == null
                              ? CnColors.outline
                              : CnColors.onSurface)),
                ),
                Icon(icon, size: 22, color: CnColors.onSurfaceVariant),
              ],
            ),
          ),
        ),
      );
}

/// Opens a list sheet and returns the pick.
Future<T?> showChoiceSheet<T>(
  BuildContext context, {
  required String title,
  required List<({T value, String label})> options,
  T? selected,
}) {
  return showCnChoiceSheet<T>(
    context,
    title: title,
    options: [for (final o in options) (o.value, o.label)],
    selected: selected,
  );
}

/// The product photo area: a "Take product photo" tile, or the photo with
/// Replace and Delete. Shows [url] (an already-saved photo) when there is no
/// new [photo].
class ProductPhotoCard extends StatelessWidget {
  const ProductPhotoCard({
    super.key,
    required this.photo,
    this.url,
    required this.onTake,
    this.onRemove,
    this.error,
  });

  final TakenPhoto? photo;
  final String? url;
  final VoidCallback onTake;
  final VoidCallback? onRemove;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final has = photo != null || (url != null && url!.isNotEmpty);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!has)
          Semantics(
            button: true,
            label: 'Take product photo',
            excludeSemantics: true,
            onTap: onTake,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTake,
              child: Container(
                height: 168,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: CnColors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(CnRadius.lg),
                  border: Border.all(
                      color: error != null
                          ? CnColors.error
                          : CnColors.outlineVariant,
                      width: error != null ? 1.5 : 1),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: const BoxDecoration(
                          color: CnColors.secondaryContainer,
                          shape: BoxShape.circle),
                      child: const Icon(Symbols.photo_camera,
                          size: 28, color: CnColors.primaryContainer),
                    ),
                    const SizedBox(height: 10),
                    Text('Take product photo',
                        style:
                            CnText.titleSm.copyWith(color: CnColors.primary)),
                    const SizedBox(height: 2),
                    Text('Photos are taken live with your camera',
                        textAlign: TextAlign.center,
                        style: CnText.labelMd.copyWith(
                            color: CnColors.onSurfaceVariant,
                            fontWeight: FontWeight.w400)),
                  ],
                ),
              ),
            ),
          )
        else ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(CnRadius.lg),
            child: SizedBox(
              height: 180,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (photo != null)
                    Image.file(File(photo!.path),
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const ColoredBox(
                            color: CnColors.surfaceContainer,
                            child: Center(
                                child: Icon(Symbols.image,
                                    size: 40, color: CnColors.outlineVariant))))
                  else
                    CnImage(url),
                  Positioned(
                    left: 10,
                    right: 10,
                    bottom: 10,
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _PhotoPill(label: 'Replace photo', onTap: onTake),
                        if (onRemove != null)
                          _PhotoPill(label: 'Delete photo', onTap: onRemove!),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (error != null) FieldError(error!),
      ],
    );
  }
}

/// A white pill on the photo: "Replace photo", "Delete photo".
class _PhotoPill extends StatelessWidget {
  const _PhotoPill({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Center(
              widthFactor: 1,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(CnRadius.full),
                ),
                child: Text(label,
                    style: CnText.labelMd.copyWith(color: CnColors.primary)),
              ),
            ),
          ),
        ),
      );
}

/// "You save customers 2,700 RWF per loaf" with the Pepper "-60% OFF" chip
/// (design I9).
class DiscountPill extends StatelessWidget {
  const DiscountPill(
      {super.key,
      required this.original,
      required this.offer,
      required this.unit});

  final num original;
  final num offer;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final off = discountPercent(original, offer);
    final save = savingPerUnit(original, offer);
    if (off == null || save == null) return const SizedBox.shrink();
    return Semantics(
      label:
          'Discount $off%. You save customers ${groupedNumber(save)} RWF per ${unitSingular(unit)}',
      child: ExcludeSemantics(
        child: Row(
          children: [
            Expanded(
              child: Text(
                'You save customers ${groupedNumber(save)} RWF per ${unitSingular(unit)}',
                style: CnText.labelMd.copyWith(
                    color: CnColors.onSurfaceVariant,
                    fontWeight: FontWeight.w400),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: CnColors.tertiaryContainer,
                borderRadius: BorderRadius.circular(CnRadius.sm),
              ),
              child: Text('-$off% OFF',
                  style: CnText.monoCustom(
                      size: 11,
                      line: 14,
                      weight: FontWeight.w700,
                      tracking: 0.1,
                      color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }
}

/// A bordered minus / count / plus stepper (designs I9, I12).
class QuantityStepper extends StatelessWidget {
  const QuantityStepper({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.max = 10000,
    this.decreaseLabel = 'Decrease quantity',
    this.increaseLabel = 'Increase quantity',
  });

  final int value;
  final ValueChanged<int> onChanged;
  final int min;
  final int max;
  final String decreaseLabel;
  final String increaseLabel;

  @override
  Widget build(BuildContext context) => Container(
        height: 56,
        decoration: BoxDecoration(
          color: CnColors.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(CnRadius.md),
          border: Border.all(color: CnColors.outlineVariant),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _StepButton(
              icon: Symbols.remove,
              label: decreaseLabel,
              enabled: value > min,
              onTap: () {
                HapticFeedback.selectionClick();
                onChanged(value - 1);
              },
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 36),
              child: Text('$value',
                  textAlign: TextAlign.center,
                  style: CnText.antonCustom(
                      size: 24, line: 28, color: CnColors.primary)),
            ),
            _StepButton(
              icon: Symbols.add,
              label: increaseLabel,
              enabled: value < max,
              onTap: () {
                HapticFeedback.selectionClick();
                onChanged(value + 1);
              },
            ),
          ],
        ),
      );
}

class _StepButton extends StatelessWidget {
  const _StepButton(
      {required this.icon,
      required this.label,
      required this.enabled,
      required this.onTap});

  final IconData icon;
  final String label;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        enabled: enabled,
        label: label,
        excludeSemantics: true,
        onTap: enabled ? onTap : null,
        child: GestureDetector(
          onTap: enabled ? onTap : null,
          behavior: HitTestBehavior.opaque,
          child: SizedBox(
            width: 44,
            height: 56,
            child: Icon(icon,
                size: 22,
                color: enabled ? CnColors.primary : CnColors.outlineVariant),
          ),
        ),
      );
}

/// A tappable on/off chip used for dietary tags.
class ToggleChip extends StatelessWidget {
  const ToggleChip(
      {super.key, required this.label, required this.on, required this.onTap});

  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        toggled: on,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Center(
              widthFactor: 1,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: on ? CnColors.forest : CnColors.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(CnRadius.full),
                  border: Border.all(
                      color: on ? CnColors.forest : CnColors.outlineVariant),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(label,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: CnText.labelMd.copyWith(
                              color:
                                  on ? CnColors.onPrimary : CnColors.primary)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}

/// Opens the clock and returns the pick as a Kigali-style time of day.
Future<TimeOfDayLite?> pickTime(
    BuildContext context, TimeOfDayLite initial) async {
  final t = await showTimePicker(
    context: context,
    initialTime: TimeOfDay(hour: initial.hour, minute: initial.minute),
  );
  return t == null ? null : TimeOfDayLite(t.hour, t.minute);
}

/// Opens the calendar for a start or end day: [first] (today by default) up to
/// 60 days ahead. [help] is the title shown on the calendar.
Future<DateTime?> pickDay(
    BuildContext context, DateTime now, DateTime? current,
    {DateTime? first, String? help}) {
  final today = DateTime(now.year, now.month, now.day);
  final start = first == null ? today : DateTime(first.year, first.month, first.day);
  var initial = current ?? now;
  initial = DateTime(initial.year, initial.month, initial.day);
  if (initial.isBefore(start)) initial = start;
  return showDatePicker(
    context: context,
    helpText: help,
    initialDate: initial,
    firstDate: start,
    lastDate: today.add(const Duration(days: 60)),
  );
}

/// A calendar pick is a local date; this turns it into a moment on the same
/// calendar day in Kigali (noon, so the day cannot slip across midnight).
DateTime kigaliNoon(DateTime pickedLocalDate) => DateTime.utc(
    pickedLocalDate.year, pickedLocalDate.month, pickedLocalDate.day, 10);

/// "How can customers get it?" Pickup is always on; the switch adds delivery,
/// which a courier prices and carries at checkout.
class DeliveryOption extends StatelessWidget {
  const DeliveryOption({super.key, required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: CnColors.outlineVariant),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Offer delivery too',
                      style: CnText.bodySemibold.copyWith(color: CnColors.primary)),
                  const SizedBox(height: 2),
                  Text(
                    value
                        ? 'Customers can collect it or have it delivered. A courier prices the delivery at checkout.'
                        : 'Pickup only. Customers collect it from your shop.',
                    style: CnText.labelMd.copyWith(
                        color: CnColors.onSurfaceVariant,
                        fontWeight: FontWeight.w400),
                  ),
                ],
              ),
            ),
            Semantics(
              label: 'Offer delivery too',
              toggled: value,
              child: Switch.adaptive(
                value: value,
                onChanged: onChanged,
                activeThumbColor: CnColors.primaryContainer,
                activeTrackColor: CnColors.secondaryContainer,
              ),
            ),
          ],
        ),
      );
}
