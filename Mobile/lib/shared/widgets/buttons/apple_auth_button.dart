import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

/// Apple's own "Continue with Apple" button. Apple's App Store rules require
/// this button to use their branding (black or white, their logo), which the
/// package's [SignInWithAppleButton] provides - so it is not restyled here,
/// apart from matching the height and corner radius of the Google button.
class AppleAuthButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool isLoading;

  const AppleAuthButton({
    super.key,
    this.label = 'Continue with Apple',
    this.onTap,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    final disabled = onTap == null || isLoading;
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
              height: 52,
              borderRadius: const BorderRadius.all(Radius.circular(14)),
              style: SignInWithAppleButtonStyle.black,
              onPressed: () {
                HapticFeedback.lightImpact();
                onTap?.call();
              },
            ),
          ),
        ),
      ),
    );
  }
}
