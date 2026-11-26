import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../cn_tokens.dart';

/// The two field looks used by the design:
///  - [card]: white rounded box with a soft shadow (sign-up, vendor step 1)
///  - [pill]: fully rounded tinted field (login, reset, vendor step 2)
enum CnFieldStyle { card, pill }

/// Text field with its label above, optional leading icon, password reveal,
/// a "valid" tick, and an inline error line.
///
/// Focus draws a 2px forest ring on card fields (the pill fields change fill
/// instead). Errors draw a 2px orange ring and show [errorText] below with an
/// icon, matching the design's error state.
class CnTextField extends StatefulWidget {
  const CnTextField({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.style = CnFieldStyle.card,
    this.leadingIcon,
    this.password = false,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.errorText,
    this.showValidTick = false,
    this.onChanged,
    this.onSubmitted,
    this.focusNode,
    this.inputFormatters,
    this.enabled = true,
    this.height = 52,
    this.fill,
    this.focusFill,
    this.horizontalPadding,
    this.textStyle,
    this.labelStyle,
    this.labelInset = 0,
    this.maxLength,
    this.autofocus = false,
    this.capitalization = TextCapitalization.none,
    this.hideLabel = false,
    this.errorRing = false,
  });

  final String label;
  final TextEditingController controller;
  final String? hint;
  final CnFieldStyle style;
  final IconData? leadingIcon;
  final bool password;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final String? errorText;
  final bool showValidTick;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final FocusNode? focusNode;
  final List<TextInputFormatter>? inputFormatters;
  final bool enabled;
  final double height;

  /// Pill fields only: resting and focused fill colours.
  final Color? fill;
  final Color? focusFill;
  final double? horizontalPadding;
  final TextStyle? textStyle;
  final TextStyle? labelStyle;

  /// Left inset for the label (pill fields indent it slightly).
  final double labelInset;
  final int? maxLength;
  final bool autofocus;
  final TextCapitalization capitalization;

  /// Leave out the label line (the caller draws its own above a field group).
  final bool hideLabel;

  /// Draw the error ring without any message (a pair of fields sharing one
  /// message, like email + password on the login screen).
  final bool errorRing;

  @override
  State<CnTextField> createState() => _CnTextFieldState();
}

class _CnTextFieldState extends State<CnTextField> {
  late final FocusNode _focus = widget.focusNode ?? FocusNode();
  bool _focused = false;
  bool _obscured = true;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
  }

  void _onFocus() {
    if (mounted) setState(() => _focused = _focus.hasFocus);
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    if (widget.focusNode == null) _focus.dispose();
    super.dispose();
  }

  bool get _hasError => widget.errorText != null && widget.errorText!.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final isCard = widget.style == CnFieldStyle.card;
    final pillFill = widget.fill ?? CnColors.surfaceContainer;
    final fill = isCard
        ? CnColors.surfaceContainerLowest
        : (_focused
            ? (widget.focusFill ?? CnColors.surfaceContainerLowest)
            : pillFill);
    final radius = isCard
        ? BorderRadius.circular(CnRadius.base)
        : BorderRadius.circular(CnRadius.full);

    Color? ring;
    if (_hasError || widget.errorRing) {
      ring = CnColors.orange;
    } else if (isCard && _focused) {
      ring = CnColors.primary;
    }

    final inputStyle = (widget.textStyle ??
            (isCard ? CnText.bodyMd : CnText.bodyLg))
        .copyWith(color: CnColors.onSurface);
    final hintStyle = inputStyle.copyWith(
      color: isCard
          ? CnColors.outline
          : CnColors.onSurfaceVariant.withValues(alpha: 0.6),
    );
    final padH = widget.horizontalPadding ?? (isCard ? 16 : 24);

    final field = AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      height: widget.height,
      padding: EdgeInsets.only(left: padH, right: widget.password ? 4 : padH),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: radius,
        boxShadow: isCard || _focused ? CnShadow.sm : const [],
        border: ring != null ? Border.all(color: ring, width: 2) : null,
      ),
      child: Row(
        children: [
          if (widget.leadingIcon != null) ...[
            Icon(
              widget.leadingIcon,
              size: 20,
              color: isCard ? CnColors.outline : CnColors.onSurfaceVariant,
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: TextField(
              controller: widget.controller,
              focusNode: _focus,
              enabled: widget.enabled,
              autofocus: widget.autofocus,
              obscureText: widget.password && _obscured,
              keyboardType: widget.keyboardType,
              textInputAction: widget.textInputAction,
              autofillHints: widget.autofillHints,
              inputFormatters: widget.inputFormatters,
              maxLength: widget.maxLength,
              textCapitalization: widget.capitalization,
              onChanged: widget.onChanged,
              onSubmitted: widget.onSubmitted,
              cursorColor: CnColors.primary,
              style: inputStyle,
              // Every border is switched off explicitly: the app theme sets
              // enabled/focused borders, and InputDecoration.collapsed does not
              // override those, so a second rounded outline showed inside the
              // field box.
              decoration: InputDecoration(
                isCollapsed: true,
                filled: false,
                contentPadding: EdgeInsets.zero,
                hintText: widget.hint,
                hintStyle: hintStyle,
                counterText: '',
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                focusedErrorBorder: InputBorder.none,
              ),
            ),
          ),
          if (widget.showValidTick && !widget.password)
            const Padding(
              padding: EdgeInsets.only(left: 8),
              child: Icon(
                Symbols.check_circle,
                size: 20,
                fill: 1,
                color: CnColors.primaryContainer,
              ),
            ),
          if (widget.password)
            Semantics(
              button: true,
              label: _obscured ? 'Show password' : 'Hide password',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _obscured = !_obscured),
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: Icon(
                    _obscured ? Symbols.visibility_off : Symbols.visibility,
                    size: 20,
                    color: CnColors.outline,
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!widget.hideLabel) ...[
          Padding(
            padding: EdgeInsets.only(left: widget.labelInset),
            child: Text(
              widget.label,
              style: (widget.labelStyle ?? CnText.labelMd)
                  .copyWith(color: CnColors.primary),
            ),
          ),
          const SizedBox(height: 6),
        ],
        field,
        if (_hasError)
          Padding(
            padding: const EdgeInsets.only(left: 4, top: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(
                    Symbols.error,
                    size: 16,
                    fill: 1,
                    color: CnColors.orange,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    widget.errorText!,
                    style: CnText.labelMd.copyWith(color: CnColors.orange),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
