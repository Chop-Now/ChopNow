import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/utils/vendor_dashboard.dart' show groupedNumber;
import '../../../core/utils/vendor_listing.dart';
import '../../../ui/cn_tokens.dart';
import '../../../ui/widgets/cn_image.dart';
import 'listing_form_state.dart';

/// Pieces shared by the new-listing steps and the edit screen (Stitch flow 9B).

/// A small bold label above a form control, with an optional red star.
class FormLabel extends StatelessWidget {
  const FormLabel(this.text, {super.key, this.required = false, this.trailing});

  final String text;
  final bool required;
  final String? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          children: [
            Expanded(
              child: Text.rich(TextSpan(children: [
                TextSpan(text: text),
                if (required) const TextSpan(text: ' *', style: TextStyle(color: CnColors.orange)),
              ]), style: CnText.labelLg.copyWith(color: CnColors.onSurface)),
            ),
            if (trailing != null)
              Text(trailing!, style: CnText.labelSm.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w500)),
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
            Expanded(child: Text(text, style: CnText.labelMd.copyWith(color: CnColors.error))),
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
  });

  final String? value;
  final String hint;
  final IconData icon;
  final VoidCallback onTap;
  final String? semanticsLabel;
  final bool error;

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
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: CnColors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(CnRadius.base),
              boxShadow: CnShadow.sm,
              border: error ? Border.all(color: CnColors.orange, width: 2) : null,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(value ?? hint,
                      style: CnText.bodyMd.copyWith(color: value == null ? CnColors.outline : CnColors.onSurface)),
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
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: false,
    isScrollControlled: true,
    backgroundColor: CnColors.surfaceContainerLowest,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(CnRadius.lg))),
    builder: (ctx) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.8),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(CnSpace.margin, 0, CnSpace.margin, CnSpace.md),
          children: [
            Text(title, style: CnText.headlineMd.copyWith(color: CnColors.primary)),
            const SizedBox(height: 8),
            for (final o in options)
              Semantics(
                button: true,
                selected: o.value == selected,
                label: o.label,
                excludeSemantics: true,
                onTap: () => Navigator.pop(ctx, o.value),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    Navigator.pop(ctx, o.value);
                  },
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 52),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(o.label,
                              style: CnText.bodyMd.copyWith(
                                  color: CnColors.primary,
                                  fontWeight: o.value == selected ? FontWeight.w700 : FontWeight.w400)),
                        ),
                        if (o.value == selected) const Icon(Symbols.check, color: CnColors.primaryContainer),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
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
                  border: Border.all(color: error != null ? CnColors.orange : CnColors.outlineVariant, width: 2),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: const BoxDecoration(color: CnColors.primaryFixed, shape: BoxShape.circle),
                      child: const Icon(Symbols.photo_camera, size: 28, color: CnColors.primaryContainer),
                    ),
                    const SizedBox(height: 10),
                    Text('Take product photo', style: CnText.titleSm.copyWith(color: CnColors.primary)),
                    const SizedBox(height: 2),
                    Text('Photos are taken live with your camera',
                        textAlign: TextAlign.center,
                        style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                  ],
                ),
              ),
            ),
          )
        else
          ClipRRect(
            borderRadius: BorderRadius.circular(CnRadius.lg),
            child: SizedBox(
              height: 190,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (photo != null)
                    Image.file(File(photo!.path),
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const ColoredBox(
                            color: CnColors.surfaceContainer,
                            child: Center(child: Icon(Symbols.image, size: 40, color: CnColors.outlineVariant))))
                  else
                    CnImage(url),
                  Positioned(
                    right: 8,
                    top: 8,
                    child: Row(
                      children: [
                        _RoundAction(icon: Symbols.edit, label: 'Replace photo', onTap: onTake),
                        if (onRemove != null) ...[
                          const SizedBox(width: 8),
                          _RoundAction(icon: Symbols.delete, label: 'Delete photo', onTap: onRemove!),
                        ],
                      ],
                    ),
                  ),
                  if (photo != null)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        color: const Color(0x99000000),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(photo!.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: CnText.labelMd.copyWith(color: Colors.white)),
                            ),
                            Text(photo!.sizeLabel, style: CnText.labelSm.copyWith(color: Colors.white)),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        if (error != null) FieldError(error!),
      ],
    );
  }
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(color: Color(0xE6FFFFFF), shape: BoxShape.circle),
            child: Icon(icon, size: 20, color: CnColors.primary),
          ),
        ),
      );
}

/// The "Discount 60%  You save customers 2,700 RWF per loaf" pill.
class DiscountPill extends StatelessWidget {
  const DiscountPill({super.key, required this.original, required this.offer, required this.unit});

  final num original;
  final num offer;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final off = discountPercent(original, offer);
    final save = savingPerUnit(original, offer);
    if (off == null || save == null) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: CnColors.primaryFixed.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(CnRadius.base),
      ),
      child: Row(
        children: [
          const Icon(Symbols.local_offer, size: 20, color: CnColors.primaryContainer),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Discount $off%', style: CnText.titleSm.copyWith(color: CnColors.primary)),
                Text('You save customers ${groupedNumber(save)} RWF per ${unitSingular(unit)}',
                    style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A round minus / count / round plus stepper.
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
  Widget build(BuildContext context) => Row(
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
          SizedBox(
            width: 56,
            child: Text('$value',
                textAlign: TextAlign.center, style: CnText.headlineMd.copyWith(color: CnColors.primary)),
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
      );
}

class _StepButton extends StatelessWidget {
  const _StepButton({required this.icon, required this.label, required this.enabled, required this.onTap});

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
            width: 48,
            height: 48,
            child: Center(
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: enabled ? CnColors.primaryFixed : CnColors.surfaceContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 22, color: enabled ? CnColors.primaryContainer : CnColors.outlineVariant),
              ),
            ),
          ),
        ),
      );
}

/// A tappable on/off chip used for dietary tags.
class ToggleChip extends StatelessWidget {
  const ToggleChip({super.key, required this.label, required this.on, required this.onTap});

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
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: on ? CnColors.forest : CnColors.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(CnRadius.full),
                  border: Border.all(color: on ? CnColors.forest : CnColors.outlineVariant),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (on) ...[
                      const Icon(Symbols.check, size: 16, color: CnColors.onPrimary),
                      const SizedBox(width: 4),
                    ],
                    Text(label, style: CnText.labelMd.copyWith(color: on ? CnColors.onPrimary : CnColors.primary)),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}

/// Opens the clock and returns the pick as a Kigali-style time of day.
Future<TimeOfDayLite?> pickTime(BuildContext context, TimeOfDayLite initial) async {
  final t = await showTimePicker(
    context: context,
    initialTime: TimeOfDay(hour: initial.hour, minute: initial.minute),
  );
  return t == null ? null : TimeOfDayLite(t.hour, t.minute);
}

/// Opens the calendar for the pickup day (today up to 30 days ahead).
Future<DateTime?> pickDay(BuildContext context, DateTime now, DateTime? current) {
  return showDatePicker(
    context: context,
    initialDate: current ?? now,
    firstDate: DateTime(now.year, now.month, now.day).subtract(const Duration(days: 0)),
    lastDate: now.add(const Duration(days: 30)),
  );
}

/// A calendar pick is a local date; this turns it into a moment on the same
/// calendar day in Kigali (noon, so the day cannot slip across midnight).
DateTime kigaliNoon(DateTime pickedLocalDate) =>
    DateTime.utc(pickedLocalDate.year, pickedLocalDate.month, pickedLocalDate.day, 10);
