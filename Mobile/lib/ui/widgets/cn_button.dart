import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../cn_tokens.dart';

/// The app's button (16px radius, 54px tall, like the design).
///
/// Variants:
///  - [CnButton.filled]   yellow call-to-action with forest-green text
///  - [CnButton.outlined] transparent with a 1.5px Moringa outline
///  - [CnButton.text]     plain text action
///
/// Pressing scales the button to 98% like the design. Disabled and loading
/// states are built in so forms never need ad-hoc spinners.
class CnButton extends StatefulWidget {
  const CnButton._({
    super.key,
    required this.label,
    required this.onPressed,
    required this.height,
    required this.background,
    required this.foreground,
    required this.border,
    required this.shadow,
    required this.textStyle,
    required this.leading,
    required this.trailing,
    required this.loading,
    required this.expand,
    required this.haptic,
    this.iconColor,
  });

  factory CnButton.filled({
    Key? key,
    required String label,
    required VoidCallback? onPressed,
    double height = 54,
    Color background = CnColors.secondaryContainer,
    Color foreground = CnColors.primaryContainer,
    List<BoxShadow> shadow = CnShadow.sm,
    TextStyle? textStyle,
    IconData? leading,
    IconData? trailing,
    bool loading = false,
    bool expand = true,
    bool haptic = false,
    Color? border,
  }) =>
      CnButton._(
        key: key,
        label: label,
        onPressed: onPressed,
        height: height,
        background: background,
        foreground: foreground,
        border: border == null ? null : Border.all(color: border, width: 1.5),
        shadow: shadow,
        textStyle: textStyle,
        leading: leading,
        trailing: trailing,
        loading: loading,
        expand: expand,
        haptic: haptic,
      );

  /// The main yellow call-to-action used on forms and sign-in screens
  /// (sunny yellow, forest-green bold label, 56px tall).
  factory CnButton.cta({
    Key? key,
    required String label,
    required VoidCallback? onPressed,
    IconData? trailing,
    IconData? leading,
    bool loading = false,
    List<BoxShadow> shadow = CnShadow.sm,
    TextStyle? textStyle,
  }) =>
      CnButton.filled(
        key: key,
        label: label,
        onPressed: onPressed,
        height: 54,
        background: CnColors.sunnyYellow,
        foreground: CnColors.forest,
        shadow: shadow,
        trailing: trailing,
        leading: leading,
        loading: loading,
        textStyle:
            textStyle ?? CnText.labelLg.copyWith(fontWeight: FontWeight.w700),
        haptic: true,
      );

  /// Moringa button with a cream label and a yellow arrow: the main action on
  /// the sign-in and reset forms (design B1, B3, B8).
  factory CnButton.dark({
    Key? key,
    required String label,
    required VoidCallback? onPressed,
    double height = 54,
    IconData? trailing = Symbols.arrow_forward,
    IconData? leading,
    bool loading = false,
    TextStyle? textStyle,
  }) =>
      CnButton._(
        key: key,
        label: label,
        onPressed: onPressed,
        height: height,
        background: CnColors.primaryContainer,
        foreground: CnColors.inverseOnSurface,
        border: null,
        shadow: const [],
        textStyle: textStyle,
        leading: leading,
        trailing: trailing,
        loading: loading,
        expand: true,
        haptic: true,
        iconColor: CnColors.sunnyYellow,
      );

  factory CnButton.outlined({
    Key? key,
    required String label,
    required VoidCallback? onPressed,
    double height = 54,
    Color color = CnColors.primaryContainer,
    Color? borderColor,
    TextStyle? textStyle,
    IconData? leading,
    IconData? trailing,
    bool loading = false,
    bool expand = true,
  }) =>
      CnButton._(
        key: key,
        label: label,
        onPressed: onPressed,
        height: height,
        background: Colors.transparent,
        foreground: color,
        border: Border.all(color: borderColor ?? color, width: 1.5),
        shadow: const [],
        textStyle: textStyle,
        leading: leading,
        trailing: trailing,
        loading: loading,
        expand: expand,
        haptic: false,
      );

  factory CnButton.text({
    Key? key,
    required String label,
    required VoidCallback? onPressed,
    double height = 44,
    Color color = CnColors.primaryContainer,
    TextStyle? textStyle,
    IconData? leading,
    IconData? trailing,
    bool expand = true,
  }) =>
      CnButton._(
        key: key,
        label: label,
        onPressed: onPressed,
        height: height,
        background: Colors.transparent,
        foreground: color,
        border: null,
        shadow: const [],
        textStyle: textStyle ?? CnText.bodySemibold,
        leading: leading,
        trailing: trailing,
        loading: false,
        expand: expand,
        haptic: false,
      );

  final String label;
  final VoidCallback? onPressed;
  final double height;
  final Color background;
  final Color foreground;
  final BoxBorder? border;
  final List<BoxShadow> shadow;
  final TextStyle? textStyle;
  final IconData? leading;
  final IconData? trailing;
  final bool loading;
  final bool expand;
  final bool haptic;
  final Color? iconColor;

  @override
  State<CnButton> createState() => _CnButtonState();
}

class _CnButtonState extends State<CnButton> {
  bool _pressed = false;

  bool get _enabled => widget.onPressed != null && !widget.loading;

  void _setPressed(bool v) {
    if (_pressed != v && mounted) setState(() => _pressed = v);
  }

  @override
  Widget build(BuildContext context) {
    final style = (widget.textStyle ??
            CnText.labelLg.copyWith(fontWeight: FontWeight.w700))
        .copyWith(color: widget.foreground);

    final content = widget.loading
        ? SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2.4,
              valueColor: AlwaysStoppedAnimation<Color>(widget.foreground),
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (widget.leading != null) ...[
                Icon(widget.leading,
                    size: 20, color: widget.iconColor ?? widget.foreground),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: style,
                ),
              ),
              if (widget.trailing != null) ...[
                const SizedBox(width: 8),
                Icon(widget.trailing,
                    size: 20,
                    weight: 600,
                    color: widget.iconColor ?? widget.foreground),
              ],
            ],
          );

    final button = AnimatedScale(
      scale: _pressed && _enabled ? 0.98 : 1,
      duration: const Duration(milliseconds: 100),
      curve: Curves.easeOut,
      child: Opacity(
        opacity: widget.onPressed == null && !widget.loading ? 0.5 : 1,
        child: Container(
          height: widget.height,
          padding: const EdgeInsets.symmetric(horizontal: 24),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: widget.background,
            borderRadius: BorderRadius.circular(CnRadius.base),
            border: widget.border,
            boxShadow: widget.shadow,
          ),
          child: content,
        ),
      ),
    );

    return Semantics(
      button: true,
      enabled: _enabled,
      label: widget.label,
      excludeSemantics: true,
      onTap: _enabled ? widget.onPressed : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _enabled ? (_) => _setPressed(true) : null,
        onTapUp: _enabled ? (_) => _setPressed(false) : null,
        onTapCancel: () => _setPressed(false),
        onTap: _enabled
            ? () {
                if (widget.haptic) HapticFeedback.lightImpact();
                widget.onPressed!();
              }
            : null,
        child: widget.expand
            ? SizedBox(width: double.infinity, child: button)
            : button,
      ),
    );
  }
}

/// Inline text link ("Log in", "Create account", "Resend link") with a
/// comfortable 44px-tall tap area and no button padding.
class CnInlineLink extends StatelessWidget {
  const CnInlineLink({
    super.key,
    required this.label,
    required this.onTap,
    this.style,
    this.color = CnColors.primary,
    this.leading,
    this.trailing,
  });

  final String label;
  final VoidCallback? onTap;
  final TextStyle? style;
  final Color color;
  final IconData? leading;
  final IconData? trailing;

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
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
          child: Center(
            widthFactor: 1,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (leading != null) ...[
                  Icon(leading, size: 16, color: color),
                  const SizedBox(width: 4),
                ],
                Flexible(
                  child: Text(
                    label,
                    style:
                        (style ?? CnText.bodySemibold).copyWith(color: color),
                  ),
                ),
                if (trailing != null) ...[
                  const SizedBox(width: 4),
                  Icon(trailing, size: 16, color: color),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
