import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../cn_tokens.dart';

/// Six boxes for a one-time code (Stitch: "Forgot Password - Step 2").
///
/// One invisible text field sits over the boxes and owns the typing, so paste,
/// backspace, the number pad and the SMS/email autofill suggestion all work
/// like a normal field; the boxes only show what has been typed. The box that
/// will receive the next digit is lifted on a white card.
class CnCodeInput extends StatefulWidget {
  const CnCodeInput({
    super.key,
    required this.controller,
    this.length = 6,
    this.hasError = false,
    this.autofocus = true,
    this.enabled = true,
    this.onChanged,
    this.onCompleted,
    this.semanticLabel = '6 digit code',
    this.alphanumeric = false,
  });

  final TextEditingController controller;
  final int length;
  final bool hasError;
  final bool autofocus;
  final bool enabled;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onCompleted;
  final String semanticLabel;

  /// Letters and digits (a pickup code), not just digits. Typed letters are
  /// shown in capitals.
  final bool alphanumeric;

  @override
  State<CnCodeInput> createState() => _CnCodeInputState();
}

class _CnCodeInputState extends State<CnCodeInput> {
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(_rebuild);
    widget.controller.addListener(_rebuild);
  }

  @override
  void dispose() {
    _focus.removeListener(_rebuild);
    widget.controller.removeListener(_rebuild);
    _focus.dispose();
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  void _changed(String value) {
    widget.onChanged?.call(value);
    if (value.length == widget.length) widget.onCompleted?.call(value);
  }

  @override
  Widget build(BuildContext context) {
    final text = widget.controller.text;
    final active = text.length.clamp(0, widget.length - 1);

    return Semantics(
      textField: true,
      label: widget.semanticLabel,
      value: text,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.enabled ? () => _focus.requestFocus() : null,
        child: SizedBox(
          height: 56,
          child: Stack(
            children: [
              ExcludeSemantics(
                child: Row(
                  children: [
                    for (var i = 0; i < widget.length; i++) ...[
                      if (i > 0) const SizedBox(width: CnSpace.sm),
                      Expanded(
                        child: _Box(
                          char: i < text.length ? text[i] : '',
                          lifted: _focus.hasFocus && i == active,
                          hasError: widget.hasError,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              // The real field: invisible, but it takes the focus and input.
              Positioned.fill(
                child: Opacity(
                  opacity: 0.0,
                  child: TextField(
                    controller: widget.controller,
                    focusNode: _focus,
                    enabled: widget.enabled,
                    autofocus: widget.autofocus,
                    keyboardType: widget.alphanumeric ? TextInputType.visiblePassword : TextInputType.number,
                    textCapitalization: widget.alphanumeric ? TextCapitalization.characters : TextCapitalization.none,
                    textInputAction: TextInputAction.done,
                    autofillHints: const [AutofillHints.oneTimeCode],
                    enableInteractiveSelection: false,
                    showCursor: false,
                    maxLength: widget.length,
                    inputFormatters: [
                      if (widget.alphanumeric) ...[
                        FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9]')),
                        const _UpperCase(),
                      ] else
                        FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(widget.length),
                    ],
                    onChanged: _changed,
                    decoration: const InputDecoration.collapsed(hintText: '')
                        .copyWith(counterText: ''),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({
    required this.char,
    required this.lifted,
    required this.hasError,
  });

  final String char;
  final bool lifted;
  final bool hasError;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: lifted
            ? CnColors.surfaceContainerLowest
            : CnColors.surfaceContainer,
        borderRadius: BorderRadius.circular(CnRadius.base),
        boxShadow: lifted ? CnShadow.md : const [],
        border: hasError ? Border.all(color: CnColors.orange, width: 2) : null,
      ),
      child: Text(
        char,
        style: CnText.displayMd.copyWith(color: CnColors.primary, height: 1.1),
      ),
    );
  }
}

class _UpperCase extends TextInputFormatter {
  const _UpperCase();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) =>
      newValue.copyWith(text: newValue.text.toUpperCase());
}
