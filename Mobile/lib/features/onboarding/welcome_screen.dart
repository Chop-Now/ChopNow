import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/utils/app_links.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_button.dart';
import '../../ui/widgets/cn_hero_photo.dart';
import '../../ui/widgets/cn_logo.dart';
import '../../ui/widgets/cn_rings.dart';

/// Welcome (design A3): Moringa ground with a pastry + grocery photo collage,
/// the "Good food, not waste." promise, and the three ways in: create an
/// account, log in, or carry on as a guest.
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
      color: CnColors.inverseOnSurface.withValues(alpha: 0.8),
    );
    final legalLink = legal.copyWith(
      fontWeight: FontWeight.w500,
      decoration: TextDecoration.underline,
      decorationColor: CnColors.inverseOnSurface.withValues(alpha: 0.8),
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: CnColors.forest,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: CnColors.forest,
        body: Stack(
          children: [
            const Positioned.fill(
              child: CnRings(
                centerX: 0.846,
                centerY: 0.3436,
                rings: [(180, 0.2)],
              ),
            ),
            SafeArea(
              child: CustomScrollView(
                physics: const ClampingScrollPhysics(),
                slivers: [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        CnSpace.margin,
                        CnSpace.sm + 2,
                        CnSpace.margin,
                        CnSpace.lg + 8,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Align(
                            alignment: Alignment.centerLeft,
                            child: CnLogoLockup(
                              fontSize: 28,
                              textColor: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 50),
                          const _Collage(),
                          const SizedBox(height: 28),
                          Text(
                            'GOOD FOOD,\nNOT WASTE.',
                            style: CnText.antonCustom(
                              size: 58,
                              line: 54,
                              color: CnColors.inverseOnSurface,
                            ),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            'Surplus food from Kigali shops at great prices. '
                            'Pick it up or get it delivered.',
                            style: CnText.custom(
                              size: 17,
                              line: 24,
                              color: CnColors.inverseOnSurface
                                  .withValues(alpha: 0.88),
                            ),
                          ),
                          const Spacer(),
                          const SizedBox(height: 24),
                          CnButton.cta(
                            label: 'Create account',
                            trailing: Symbols.arrow_forward,
                            onPressed: () => context.push('/auth/register'),
                          ),
                          const SizedBox(height: 12),
                          CnButton.outlined(
                            label: 'Log in',
                            color: CnColors.inverseOnSurface,
                            borderColor: CnColors.inverseOnSurface
                                .withValues(alpha: 0.4),
                            textStyle: CnText.labelLg
                                .copyWith(fontWeight: FontWeight.w700),
                            onPressed: () => context.push('/auth/login'),
                          ),
                          Semantics(
                            button: true,
                            label: 'Continue as guest',
                            excludeSemantics: true,
                            onTap: () => context.go('/home'),
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => context.go('/home'),
                              child: SizedBox(
                                height: 48,
                                child: Center(
                                  child: Text(
                                    'Continue as guest',
                                    style: CnText.labelLg.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: CnColors.sunnyYellow,
                                      decoration: TextDecoration.underline,
                                      decorationColor: CnColors.sunnyYellow,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 320),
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
                                  ],
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pastry + grocery-bag collage with the "Up to 70% off" tag. Drawn on a
/// 342x262 canvas (the design width inside the 24px margins) and scaled down
/// on narrower phones.
class _Collage extends StatelessWidget {
  const _Collage();

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: SizedBox(
        width: 342,
        height: 262,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            const CnHeroPhoto(
              asset: 'assets/images/hero_pastry.jpg',
              cx: 111.8,
              cy: 80,
              width: 202,
              height: 157,
              degrees: -2.3,
              semanticLabel: 'A tray of fresh pastries',
            ),
            const CnHeroPhoto(
              asset: 'assets/images/hero_bag.jpg',
              cx: 252.7,
              cy: 160,
              width: 180,
              height: 198,
              degrees: 3.5,
              outline: 3,
              semanticLabel: 'A paper bag of tomatoes and bananas',
            ),
            Positioned(
              left: 20,
              top: 237,
              child: Container(
                height: 24,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: CnColors.tertiaryContainer,
                  borderRadius: BorderRadius.circular(CnRadius.sm),
                ),
                child: Text(
                  'UP TO 70% OFF',
                  style: CnText.monoCustom(
                    size: 11.5,
                    line: 16,
                    weight: FontWeight.w700,
                    tracking: 0.02,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
