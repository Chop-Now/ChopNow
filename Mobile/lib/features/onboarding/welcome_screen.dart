import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../core/utils/app_links.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_button.dart';
import '../../ui/widgets/cn_logo.dart';

/// Welcome screen (Stitch: "Welcome", shown after onboarding and for anyone
/// who is signed out): create an account, log in, or browse as a guest.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  late final TapGestureRecognizer _terms;
  late final TapGestureRecognizer _privacy;

  @override
  void initState() {
    super.initState();
    _terms = TapGestureRecognizer()
      ..onTap = () => AppLinks.open(AppLinks.termsOfService);
    _privacy = TapGestureRecognizer()
      ..onTap = () => AppLinks.open(AppLinks.privacyPolicy);
  }

  @override
  void dispose() {
    _terms.dispose();
    _privacy.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final legal = CnText.custom(
      size: 12,
      line: 18,
      color: CnColors.onSurfaceVariant.withValues(alpha: 0.75),
    );
    final legalLink = legal.copyWith(
      fontWeight: FontWeight.w600,
      decoration: TextDecoration.underline,
      decorationColor: CnColors.onSurfaceVariant.withValues(alpha: 0.75),
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: CnColors.surface,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: CnColors.surface,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    CnSpace.margin,
                    CnSpace.sm,
                    CnSpace.margin,
                    CnSpace.lg,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Brand card
                      Container(
                        padding: const EdgeInsets.all(CnSpace.xl),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: CnColors.forest,
                          borderRadius: BorderRadius.circular(CnRadius.base),
                          boxShadow: CnShadow.sm,
                        ),
                        child: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: CnLogoLockup(fontSize: 34),
                        ),
                      ),
                      const SizedBox(height: 20),
                      // Value statement
                      Container(
                        padding: const EdgeInsets.all(CnSpace.lg),
                        decoration: BoxDecoration(
                          color: CnColors.surfaceContainerLowest,
                          borderRadius: BorderRadius.circular(CnRadius.base),
                          boxShadow: CnShadow.sm,
                        ),
                        child: Column(
                          children: [
                            Text(
                              'Good Food, Not Waste',
                              textAlign: TextAlign.center,
                              style: CnText.custom(
                                size: 26,
                                line: 32,
                                weight: FontWeight.w800,
                                tracking: -0.025,
                                color: CnColors.forest,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 4),
                              child: Text(
                                'Buy surplus fresh food from local bakeries, '
                                'restaurants and markets across Kigali at '
                                'discounted prices.',
                                textAlign: TextAlign.center,
                                style: CnText.custom(
                                  size: 14,
                                  line: 22,
                                  color: CnColors.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      CnButton.filled(
                        label: 'Create account',
                        height: 56,
                        background: CnColors.sunnyYellow,
                        foreground: CnColors.forest,
                        textStyle: CnText.custom(
                          size: 16,
                          line: 24,
                          weight: FontWeight.w700,
                          tracking: 0.025,
                        ),
                        onPressed: () => context.push('/auth/register'),
                      ),
                      const SizedBox(height: CnSpace.sm + 4),
                      CnButton.outlined(
                        label: 'Log in',
                        height: 56,
                        color: CnColors.forest,
                        textStyle: CnText.custom(
                          size: 16,
                          line: 24,
                          weight: FontWeight.w700,
                        ),
                        onPressed: () => context.push('/auth/login'),
                      ),
                      const SizedBox(height: CnSpace.sm + 4),
                      CnButton.text(
                        label: 'Continue as guest',
                        color: CnColors.forest,
                        onPressed: () => context.go('/home'),
                      ),
                      const SizedBox(height: CnSpace.md),
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 320),
                          child: Padding(
                            padding:
                                const EdgeInsets.symmetric(horizontal: 16),
                            child: Text.rich(
                              TextSpan(
                                style: legal,
                                children: [
                                  const TextSpan(
                                    text: 'By continuing you agree to the ',
                                  ),
                                  TextSpan(
                                    text: 'Terms of Service',
                                    style: legalLink,
                                    recognizer: _terms,
                                  ),
                                  const TextSpan(text: ' and '),
                                  TextSpan(
                                    text: 'Privacy Policy',
                                    style: legalLink,
                                    recognizer: _privacy,
                                  ),
                                  const TextSpan(text: '.'),
                                ],
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
