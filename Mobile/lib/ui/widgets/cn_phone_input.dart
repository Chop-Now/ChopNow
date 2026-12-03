import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../cn_tokens.dart';

/// A Rwandan phone number field: a rounded tinted bar with a white "+250"
/// chip inside it (Stitch: "Enter your Mobile Money number"). The person types
/// the rest, with or without a leading 0.
class CnPhoneInput extends StatelessWidget {
  const CnPhoneInput({
    super.key,
    required this.controller,
    this.hint = '788 123 456',
    this.errorText,
    this.onChanged,
    this.onSubmitted,
    this.autofocus = false,
    this.semanticLabel = 'Phone number',
    this.textInputAction = TextInputAction.done,
  });

  final TextEditingController controller;
  final String hint;
  final String? errorText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool autofocus;
  final String semanticLabel;
  final TextInputAction textInputAction;

  @override
  Widget build(BuildContext context) {
    final hasError = errorText != null && errorText!.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          height: 56,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: CnColors.surfaceContainer,
            borderRadius: BorderRadius.circular(CnRadius.full),
            border:
                hasError ? Border.all(color: CnColors.orange, width: 2) : null,
          ),
          child: Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: CnColors.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(CnRadius.full),
                  boxShadow: CnShadow.sm,
                ),
                child: Text(
                  '+250',
                  style: CnText.labelLg.copyWith(color: CnColors.primary),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Semantics(
                  textField: true,
                  label: semanticLabel,
                  child: TextField(
                    controller: controller,
                    autofocus: autofocus,
                    keyboardType: TextInputType.phone,
                    textInputAction: textInputAction,
                    autofillHints: const [
                      AutofillHints.telephoneNumberNational
                    ],
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9 +]')),
                      LengthLimitingTextInputFormatter(16),
                    ],
                    onChanged: onChanged,
                    onSubmitted: onSubmitted,
                    cursorColor: CnColors.primary,
                    style: CnText.bodyLg.copyWith(color: CnColors.onSurface),
                    decoration: InputDecoration(
                      isCollapsed: true,
                      filled: false,
                      contentPadding: EdgeInsets.zero,
                      hintText: hint,
                      hintStyle: CnText.bodyLg.copyWith(
                        color: CnColors.onSurfaceVariant.withValues(alpha: 0.6),
                      ),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (hasError)
          Padding(
            padding: const EdgeInsets.only(left: 12, top: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(Symbols.error,
                      size: 16, fill: 1, color: CnColors.orange),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    errorText!,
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
