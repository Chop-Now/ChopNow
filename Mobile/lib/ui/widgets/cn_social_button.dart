import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import '../cn_tokens.dart';

const String _googleG =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">'
    '<path d="M23.745 12.27c0-.7-.06-1.4-.19-2.07H12v4.51h6.6c-.29 1.52-1.14 2.8-2.4 3.66v3.05h3.88c2.27-2.09 3.665-5.17 3.665-9.15z" fill="#4285F4"/>'
    '<path d="M12 24c3.24 0 5.95-1.08 7.93-2.91l-3.88-3.05c-1.08.72-2.45 1.16-4.05 1.16-3.12 0-5.77-2.1-6.72-4.93H1.25v3.15C3.26 21.36 7.35 24 12 24z" fill="#34A853"/>'
    '<path d="M5.28 14.27c-.25-.72-.38-1.49-.38-2.27s.13-1.55.38-2.27V6.58H1.25C.45 8.18 0 9.98 0 12s.45 3.82 1.25 5.42l4.03-3.15z" fill="#FBBC05"/>'
    '<path d="M12 4.75c1.77 0 3.35.61 4.6 1.8l3.42-3.42C17.95 1.19 15.24 0 12 0 7.35 0 3.26 2.64 1.25 6.58l4.03 3.15c.95-2.83 3.6-4.98 6.72-4.98z" fill="#EA4335"/>'
    '</svg>';

/// Cream "Continue with Google" button (design B1): sand fill, 1px border.
class CnGoogleButton extends StatelessWidget {
  const CnGoogleButton({
    super.key,
    required this.onPressed,
    this.label = 'Continue with Google',
    this.loading = false,
    this.height = 52,
  });

  final VoidCallback? onPressed;
  final String label;
  final bool loading;
  final double height;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      onTap: enabled ? onPressed : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled
            ? () {
                HapticFeedback.lightImpact();
                onPressed!();
              }
            : null,
        child: Opacity(
          opacity: onPressed == null && !loading ? 0.5 : 1,
          child: Container(
            height: height,
            width: double.infinity,
            decoration: BoxDecoration(
              color: CnColors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(CnRadius.md),
              border: Border.all(color: CnColors.hairline),
            ),
            child: Center(
              child: loading
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        valueColor:
                            AlwaysStoppedAnimation(CnColors.primaryContainer),
                      ),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SvgPicture.string(_googleG, width: 20, height: 20),
                        const SizedBox(width: 12),
                        Text(
                          label,
                          style: CnText.labelLg.copyWith(
                            color: CnColors.onSurface,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Apple's own button (Apple's rules require their branding: logo and a
/// black / white / outlined style), sized to sit under the Google button.
/// iPhone and iPad only.
class CnAppleButton extends StatelessWidget {
  const CnAppleButton({
    super.key,
    required this.onPressed,
    this.label = 'Continue with Apple',
    this.loading = false,
    this.height = 52,
  });

  final VoidCallback? onPressed;
  final String label;
  final bool loading;
  final double height;

  @override
  Widget build(BuildContext context) {
    final disabled = onPressed == null || loading;
    return Semantics(
      button: true,
      enabled: !disabled,
      label: label,
      child: ExcludeSemantics(
        child: IgnorePointer(
          ignoring: disabled,
          child: Opacity(
            opacity: disabled ? 0.6 : 1,
            child: SignInWithAppleButton(
              text: label,
              height: height,
              borderRadius: BorderRadius.circular(CnRadius.md),
              style: SignInWithAppleButtonStyle.whiteOutlined,
              onPressed: () {
                HapticFeedback.lightImpact();
                onPressed?.call();
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// "or" divider between social buttons and the form.
class CnOrDivider extends StatelessWidget {
  const CnOrDivider({super.key, this.vertical = 24});

  final double vertical;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: vertical),
      child: Row(
        children: [
          const Expanded(
            child: SizedBox(
              height: 1,
              child: ColoredBox(color: CnColors.outlineVariant),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              'or',
              style: CnText.bodyMd.copyWith(
                color: CnColors.onSurfaceVariant,
              ),
            ),
          ),
          const Expanded(
            child: SizedBox(
              height: 1,
              child: ColoredBox(color: CnColors.outlineVariant),
            ),
          ),
        ],
      ),
    );
  }
}
