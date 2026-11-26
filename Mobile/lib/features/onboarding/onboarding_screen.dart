import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/services/auth_service.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_button.dart';
import '../../ui/widgets/cn_logo.dart';
import '../../ui/widgets/cn_page_dots.dart';

/// Onboarding (Stitch: "Onboarding: Good Food, Not Waste", "Pickup or
/// Delivery" and "Pay with Mobile Money").
///
/// Three swipeable slides share one header (logo + Skip) and one footer
/// (progress dots + Next / Get started). Finishing or skipping remembers that
/// onboarding was seen and continues to the welcome screen.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _controller = PageController();
  int _index = 0;

  static const int _count = 3;
  bool get _isLast => _index == _count - 1;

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
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: CnSpace.margin,
                  vertical: CnSpace.sm,
                ),
                child: _Header(onSkip: _finish),
              ),
              Expanded(
                child: PageView(
                  controller: _controller,
                  onPageChanged: (i) => setState(() => _index = i),
                  children: const [
                    _SlidePage(builder: _marketSlide),
                    _SlidePage(builder: _courierSlide),
                    _SlidePage(builder: _paymentSlide),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  CnSpace.margin,
                  0,
                  CnSpace.margin,
                  CnSpace.lg,
                ),
                child: _Footer(
                  index: _index,
                  count: _count,
                  isLast: _isLast,
                  onNext: _next,
                ),
              ),
            ],
          ),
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
        const CnAppIconBadge(),
        const SizedBox(width: 8),
        Text(
          'ChopNow',
          style: CnText.headlineMd.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.025 * 19,
            color: CnColors.primaryContainer,
          ),
        ),
        const Spacer(),
        Semantics(
          button: true,
          label: 'Skip',
          excludeSemantics: true,
          onTap: onSkip,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onSkip,
            child: SizedBox(
              height: 44,
              child: Center(
                child: Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: CnColors.surfaceContainer,
                    borderRadius: BorderRadius.circular(CnRadius.full),
                  ),
                  child: Text(
                    'Skip',
                    style: CnText.labelLg.copyWith(
                      color: CnColors.primaryContainer,
                    ),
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
        SizedBox(height: isLast ? CnSpace.md : CnSpace.lg),
        CnButton.filled(
          label: isLast ? 'Get started' : 'Next',
          trailing: Symbols.arrow_forward,
          shadow: isLast ? CnShadow.md : CnShadow.sm,
          haptic: true,
          onPressed: onNext,
        ),
      ],
    );
  }
}

// ── Slide shell ─────────────────────────────────────────────────────────────

typedef _SlideBuilder = Widget Function(BuildContext context, Size size);

/// Top-aligned slide content that scrolls on very small screens and shrinks
/// its hero artwork to fit shorter phones.
class _SlidePage extends StatelessWidget {
  const _SlidePage({required this.builder});

  final _SlideBuilder builder;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: CnSpace.margin),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Align(
            alignment: Alignment.topCenter,
            child: builder(context, Size(constraints.maxWidth, constraints.maxHeight)),
          ),
        ),
      ),
    );
  }
}

class _Narrative extends StatelessWidget {
  const _Narrative({
    required this.title,
    required this.body,
    this.titleTracking,
    this.bodyStyle,
  });

  final String title;
  final String body;
  final double? titleTracking;
  final TextStyle? bodyStyle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: CnText.displayMd.copyWith(
            height: 1.25,
            letterSpacing: titleTracking,
            color: CnColors.primaryContainer,
          ),
        ),
        const SizedBox(height: CnSpace.sm),
        Text(
          body,
          style: (bodyStyle ?? CnText.bodyLg).copyWith(
            height: 1.625,
            color: CnColors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

// ── Slide 1: Good Food, Not Waste ───────────────────────────────────────────

Widget _marketSlide(BuildContext context, Size size) {
  // Natural layout is 8 + 256 image + 16 + ~190 text + 32; shrink the photo
  // on shorter phones instead of overflowing.
  final imageHeight = (size.height - 246).clamp(150.0, 256.0);

  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SizedBox(height: CnSpace.sm),
      Container(
        height: imageHeight,
        width: double.infinity,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: CnColors.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(CnRadius.lg),
          boxShadow: CnShadow.md,
        ),
        child: Image.asset(
          'assets/images/onboarding_market.jpg',
          fit: BoxFit.cover,
          semanticLabel: 'Surplus market crate of fresh bakery goods and fruit',
        ),
      ),
      const SizedBox(height: CnSpace.md),
      const _Narrative(
        title: 'Good Food, Not Waste',
        body: 'Rescue delicious surplus food from your favourite local '
            'bakeries, restaurants, and markets before it goes to waste.',
      ),
      const SizedBox(height: CnSpace.xl),
    ],
  );
}

// ── Slide 2: Pickup or Delivery ─────────────────────────────────────────────

Widget _courierSlide(BuildContext context, Size size) {
  // Everything except the photo: paddings, tiles (stacked on narrow phones),
  // headline and body copy. The photo takes whatever height is left.
  final tileWidth = (size.width - 2 * CnSpace.margin - 32 - 10) / 2;
  final stacked = tileWidth < 150;
  final tileHeight = stacked ? 114.0 : 72.0;
  final bodyLines = size.width >= 360 ? 3 : 4;
  final fixed = 8 + 16 + 16 + tileHeight + 16 + 24 + 35 + 8 +
      bodyLines * 22.75 + 32;
  final imageHeight = (size.height - fixed - 12).clamp(80.0, 192.0);

  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SizedBox(height: CnSpace.sm),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(CnSpace.md),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: CnColors.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(CnRadius.lg),
          boxShadow: CnShadow.sm,
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // Soft yellow "sun" glow in the top-right corner.
            Positioned(
              right: -48,
              top: -48,
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                child: Container(
                  width: 112,
                  height: 112,
                  decoration: BoxDecoration(
                    color: CnColors.secondaryFixed.withValues(alpha: 0.3),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
            Column(
              children: [
                Container(
                  height: imageHeight,
                  width: double.infinity,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(CnRadius.base),
                  ),
                  child: Image.asset(
                    'assets/images/onboarding_courier.jpg',
                    fit: BoxFit.cover,
                    semanticLabel:
                        'Delivery courier on a motorbike in Kigali',
                  ),
                ),
                const SizedBox(height: CnSpace.md),
                const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _FulfilmentTile(
                        icon: Symbols.qr_code_2,
                        circle: CnColors.primaryContainer,
                        iconColor: CnColors.onPrimary,
                        title: 'Pickup',
                        subtitle: 'With QR code',
                      ),
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: _FulfilmentTile(
                        icon: Symbols.two_wheeler,
                        circle: CnColors.secondaryContainer,
                        iconColor: CnColors.onSecondaryContainer,
                        title: 'Delivery',
                        subtitle: 'By courier',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: CnSpace.lg),
      _Narrative(
        title: 'Pickup or Delivery',
        body: 'Collect your order directly from local vendors with an '
            'instant pickup QR code, or get it delivered to your door by '
            'courier.',
        bodyStyle: CnText.bodyMd,
      ),
      const SizedBox(height: CnSpace.xl),
    ],
  );
}

class _FulfilmentTile extends StatelessWidget {
  const _FulfilmentTile({
    required this.icon,
    required this.circle,
    required this.iconColor,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final Color circle;
  final Color iconColor;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Side by side like the design when there is room; stacked on narrow
        // phones so the labels are never cut off.
        final stacked = constraints.maxWidth < 150;

        final iconCircle = Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(color: circle, shape: BoxShape.circle),
          child: Icon(icon, size: 20, color: iconColor),
        );
        final labels = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              style: CnText.titleSm.copyWith(color: CnColors.primary),
            ),
            Text(
              subtitle,
              style: CnText.labelSm.copyWith(
                color: CnColors.onSurfaceVariant,
              ),
            ),
          ],
        );

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: CnColors.surfaceContainer,
            borderRadius: BorderRadius.circular(CnRadius.base),
          ),
          child: stacked
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [iconCircle, const SizedBox(height: 10), labels],
                )
              : Row(
                  children: [
                    iconCircle,
                    const SizedBox(width: 12),
                    Expanded(child: labels),
                  ],
                ),
        );
      },
    );
  }
}

// ── Slide 3: Pay with Mobile Money ──────────────────────────────────────────

Widget _paymentSlide(BuildContext context, Size size) {
  // Tighten spacing a little on short phones so nothing is cramped.
  final t = ((size.height - 430) / 80).clamp(0.0, 1.0);
  double fit(double compact, double full) => compact + (full - compact) * t;

  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(height: fit(12, CnSpace.lg)),
      Container(
        width: double.infinity,
        padding: EdgeInsets.all(fit(14, 20)),
        decoration: BoxDecoration(
          color: CnColors.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(CnRadius.lg),
          boxShadow: CnShadow.sm,
        ),
        child: Column(
          children: [
            _PaymentRow(
              icon: Symbols.phone_iphone,
              iconColor: CnColors.secondary,
              circle: const Color(0x33FDC32F), // secondary-container at 20%
              label: 'MTN Mobile Money',
              selected: true,
              padding: fit(12, CnSpace.md),
            ),
            SizedBox(height: fit(8, 12)),
            _PaymentRow(
              icon: Symbols.account_balance_wallet,
              iconColor: CnColors.onTertiaryFixed,
              circle: CnColors.tertiaryFixed,
              label: 'Airtel Money',
              padding: fit(12, CnSpace.md),
            ),
            SizedBox(height: fit(8, 12)),
            _PaymentRow(
              icon: Symbols.storefront,
              iconColor: CnColors.primaryContainer,
              circle: CnColors.surfaceContainerHigh,
              label: 'Pay in person',
              padding: fit(12, CnSpace.md),
            ),
          ],
        ),
      ),
      SizedBox(height: fit(20, CnSpace.xl)),
      const _Narrative(
        title: 'Pay with Mobile Money',
        titleTracking: -0.025 * 28,
        body: 'Pay seamlessly with MTN Mobile Money, Airtel Money, or pay in '
            'person when you collect.',
      ),
      SizedBox(height: fit(16, CnSpace.xl)),
    ],
  );
}

class _PaymentRow extends StatelessWidget {
  const _PaymentRow({
    required this.icon,
    required this.iconColor,
    required this.circle,
    required this.label,
    this.selected = false,
    this.padding = CnSpace.md,
  });

  final IconData icon;
  final Color iconColor;
  final Color circle;
  final String label;
  final bool selected;
  final double padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: CnColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(CnRadius.base),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: circle, shape: BoxShape.circle),
            child: Icon(icon, size: 22, color: iconColor),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: CnText.titleSm.copyWith(
                fontWeight: FontWeight.w700,
                color: CnColors.primaryContainer,
              ),
            ),
          ),
          Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: selected
                  ? CnColors.primaryContainer
                  : CnColors.surfaceContainerHighest,
              shape: BoxShape.circle,
            ),
            child: selected
                ? const Icon(
                    Symbols.check,
                    size: 14,
                    weight: 700,
                    color: CnColors.primaryFixed,
                  )
                : null,
          ),
        ],
      ),
    );
  }
}
