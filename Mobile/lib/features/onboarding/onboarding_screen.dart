import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/services/auth_service.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_button.dart';
import '../../ui/widgets/cn_hero_photo.dart';
import '../../ui/widgets/cn_logo.dart';
import '../../ui/widgets/cn_page_dots.dart';

/// Onboarding (design A2): three swipeable slides.
///
/// Each slide is a dark Moringa picture panel on top (a photo collage, the
/// pickup / delivery cards, the payment methods) and a warm panel below with
/// a "1 OF 3" eyebrow, an Anton headline and one sentence. One header (logo +
/// Skip) and one footer (dots + Next / Get started) stay put while the slides
/// move. Finishing or skipping remembers that onboarding was seen and goes to
/// the welcome screen.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _Slide {
  const _Slide(this.title, this.body, this.art);
  final String title;
  final String body;
  final Widget art;
}

const List<_Slide> _slides = [
  _Slide(
    'GOOD FOOD,\nNOT WASTE.',
    'Rescue surplus food from local bakeries, restaurants and markets in Kigali.',
    _MarketArt(),
  ),
  _Slide(
    'PICKUP OR\nDELIVERY.',
    'Collect your order with a QR code at the shop, or have a courier bring it to you.',
    _FulfilmentArt(),
  ),
  _Slide(
    'PAY WITH\nMOBILE MONEY.',
    'Pay securely with MTN Mobile Money or Airtel Money. No card needed.',
    _PaymentArt(),
  ),
];

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _controller = PageController();
  int _index = 0;

  bool get _isLast => _index == _slides.length - 1;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    await AuthService.setOnboardingCompleted();
    if (mounted) context.go('/welcome');
  }

  void _next() {
    if (_isLast) {
      _finish();
    } else {
      _controller.nextPage(
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final heroHeight = (media.size.height * 0.41).clamp(290.0, 390.0);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: CnColors.surface,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: CnColors.surface,
        body: Stack(
          children: [
            PageView(
              controller: _controller,
              onPageChanged: (i) => setState(() => _index = i),
              children: [
                for (var i = 0; i < _slides.length; i++)
                  _SlidePage(
                    slide: _slides[i],
                    number: i + 1,
                    heroHeight: heroHeight,
                  ),
              ],
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: CnSpace.margin,
                    vertical: CnSpace.sm,
                  ),
                  child: _Header(onSkip: _finish),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    CnSpace.margin,
                    0,
                    CnSpace.margin,
                    CnSpace.lg,
                  ),
                  child: _Footer(
                    index: _index,
                    count: _slides.length,
                    isLast: _isLast,
                    onNext: _next,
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

// ── Header ──────────────────────────────────────────────────────────────────

class _Header extends StatelessWidget {
  const _Header({required this.onSkip});

  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const CnLogoLockup(fontSize: 24, textColor: Colors.white),
        const Spacer(),
        Semantics(
          button: true,
          label: 'Skip',
          excludeSemantics: true,
          onTap: onSkip,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onSkip,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44, minWidth: 48),
              child: Center(
                widthFactor: 1,
                child: Text(
                  'Skip',
                  style: CnText.labelLg.copyWith(
                    fontWeight: FontWeight.w500,
                    color: CnColors.inverseOnSurface,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ── Footer ──────────────────────────────────────────────────────────────────

class _Footer extends StatelessWidget {
  const _Footer({
    required this.index,
    required this.count,
    required this.isLast,
    required this.onNext,
  });

  final int index;
  final int count;
  final bool isLast;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CnPageDots(count: count, index: index),
        const SizedBox(height: 20),
        CnButton.cta(
          label: isLast ? 'Get started' : 'Next',
          trailing: Symbols.arrow_forward,
          onPressed: onNext,
        ),
      ],
    );
  }
}

// ── One slide: picture panel + text ─────────────────────────────────────────

class _SlidePage extends StatelessWidget {
  const _SlidePage({
    required this.slide,
    required this.number,
    required this.heroHeight,
  });

  final _Slide slide;
  final int number;
  final double heroHeight;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return Column(
      children: [
        SizedBox(
          height: heroHeight + top,
          width: double.infinity,
          child: ColoredBox(
            color: CnColors.forest,
            child: Stack(
              children: [
                Padding(
                  padding: EdgeInsets.only(top: top + 56, bottom: 12),
                  child: Center(child: slide.art),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, c) => SingleChildScrollView(
              physics: const NeverScrollableScrollPhysics(),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: c.maxHeight),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    CnSpace.margin,
                    24,
                    CnSpace.margin,
                    // Room for the pinned dots + Next button.
                    150,
                  ),
                  child: Column(
                    children: [
                      Text(
                        '$number OF ${_slides.length}',
                        style: CnText.monoCustom(
                          size: 11,
                          line: 14,
                          tracking: 0.2,
                          color: CnColors.tertiaryContainer,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        slide.title,
                        textAlign: TextAlign.center,
                        style: CnText.antonCustom(
                          size: 50,
                          line: 49,
                          color: CnColors.primaryContainer,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        slide.body,
                        textAlign: TextAlign.center,
                        style: CnText.custom(
                          size: 16,
                          line: 24,
                          color: CnColors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ── Slide art ───────────────────────────────────────────────────────────────

/// Slide 1: bread, vegetable crate and a lunch bowl, tilted and overlapping.
class _MarketArt extends StatelessWidget {
  const _MarketArt();

  @override
  Widget build(BuildContext context) {
    return const FittedBox(
      fit: BoxFit.scaleDown,
      child: SizedBox(
        width: 390,
        height: 262,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            CnHeroPhoto(
              asset: 'assets/images/hero_bread.jpg',
              cx: 112,
              cy: 100,
              width: 181,
              height: 151,
              degrees: -3.5,
              semanticLabel: 'A floured sourdough loaf',
            ),
            CnHeroPhoto(
              asset: 'assets/images/hero_veg.jpg',
              cx: 285,
              cy: 96,
              width: 164,
              height: 176,
              degrees: 2.2,
              outline: 3,
              semanticLabel: 'A crate of red cabbage and celeriac',
            ),
            CnHeroPhoto(
              asset: 'assets/images/hero_bowl.jpg',
              cx: 201,
              cy: 204,
              width: 192,
              height: 118,
              degrees: 1.2,
              outline: 3,
              semanticLabel: 'A bowl of rice, chicken and beans',
            ),
          ],
        ),
      ),
    );
  }
}

/// Slide 2: the two ways to get an order.
class _FulfilmentArt extends StatelessWidget {
  const _FulfilmentArt();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: CnSpace.margin),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _FulfilmentCard(
              icon: Symbols.qr_code_2,
              title: 'Pickup',
              subtitle: 'Show your QR code at the shop',
            ),
          ),
          SizedBox(width: 12),
          Expanded(
            child: _FulfilmentCard(
              icon: Symbols.deployed_code,
              title: 'Delivery',
              subtitle: 'A courier brings it to you',
            ),
          ),
        ],
      ),
    );
  }
}

class _FulfilmentCard extends StatelessWidget {
  const _FulfilmentCard({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: CnColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(CnRadius.lg),
        border: Border.all(color: CnColors.outlineVariant),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 28, color: CnColors.primaryContainer),
          const SizedBox(height: 12),
          Text(
            title,
            style: CnText.headlineMd.copyWith(color: CnColors.primaryContainer),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

/// Slide 3: the ways to pay, as two operator cards with a coloured badge and
/// an icon instead of plain words. Drawn in the operators' colours (MTN yellow,
/// Airtel red) with Material icons; the operators' own logo artwork is not used.
class _PaymentArt extends StatelessWidget {
  const _PaymentArt();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: CnSpace.margin),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _PayCard(
                    badge: CnColors.secondaryContainer,
                    badgeIcon: Symbols.smartphone,
                    iconColor: CnColors.primaryContainer,
                    name: 'MTN MoMo',
                    note: 'Mobile Money',
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: _PayCard(
                    badge: CnColors.tertiaryContainer,
                    badgeIcon: Symbols.account_balance_wallet,
                    iconColor: Colors.white,
                    name: 'Airtel Money',
                    note: 'Mobile Money',
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 14),
          _SecureLine(),
          // "Pay in person" is switched off (AppFeatures.payInPerson).
        ],
      ),
    );
  }
}

class _PayCard extends StatelessWidget {
  const _PayCard({
    required this.badge,
    required this.badgeIcon,
    required this.iconColor,
    required this.name,
    required this.note,
  });

  final Color badge;
  final IconData badgeIcon;
  final Color iconColor;
  final String name;
  final String note;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: '$name, $note',
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
          decoration: BoxDecoration(
            color: CnColors.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(CnRadius.lg),
            border: Border.all(color: CnColors.outlineVariant),
            boxShadow: CnShadow.sm,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: badge,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Icon(badgeIcon, size: 32, fill: 0, weight: 500, color: iconColor),
              ),
              const SizedBox(height: 10),
              Text(
                name,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: CnText.titleSm.copyWith(
                  fontWeight: FontWeight.w700,
                  color: CnColors.primaryContainer,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                note,
                textAlign: TextAlign.center,
                style:
                    CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SecureLine extends StatelessWidget {
  const _SecureLine();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Symbols.lock, size: 16, color: CnColors.secondaryContainer),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            'Secure payment on your phone. No card needed.',
            textAlign: TextAlign.center,
            style: CnText.labelMd.copyWith(color: CnColors.primaryFixedDim),
          ),
        ),
      ],
    );
  }
}
