import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../cn_tokens.dart';
import 'cn_logo.dart';
import 'cn_rings.dart';

/// Colour of the big header panel on the sign-up, login and reset screens.
enum CnHeaderTone {
  /// Moringa panel, cream headline, yellow eyebrow.
  moringa,

  /// Now Yellow panel, Moringa headline and eyebrow.
  yellow,
}

/// Page frame for the sign-up, login and reset screens (design B1-B9):
/// a coloured header panel (white back button, centred logo, a mono eyebrow, an
/// Anton headline and an optional step bar) over a scrolling form body.
///
/// The whole page scrolls together, so on a small phone or with the keyboard
/// open the form never gets squeezed under a fixed header.
class CnFormPage extends StatelessWidget {
  const CnFormPage({
    super.key,
    required this.child,
    this.onBack,
    this.showBack = true,
    this.eyebrow,
    this.headline,
    this.headlineSize = 46,
    this.tone = CnHeaderTone.moringa,
    this.step,
    this.stepCount = 2,
    this.bodyColor = CnColors.surfaceContainerLowest,
    this.topGap = 20,
    this.bottomGap = 32,
    this.showLogo = true,
    this.fillBody = false,
  });

  final Widget child;
  final VoidCallback? onBack;
  final bool showBack;

  /// Small mono line above the headline ("WELCOME BACK"). Upper-cased here.
  final String? eyebrow;

  /// Anton headline (upper-cased here). Use "\n" for the design's line break.
  final String? headline;
  final double headlineSize;
  final CnHeaderTone tone;

  /// 1-based step shown as a two-part bar under the eyebrow.
  final int? step;
  final int stepCount;
  final Color bodyColor;
  final double topGap;
  final double bottomGap;
  final bool showLogo;

  /// Stretch the body to the rest of the screen, so a `Spacer` in [child]
  /// pins the main button to the bottom. Leave off for long forms.
  final bool fillBody;

  @override
  Widget build(BuildContext context) {
    void back() => onBack != null ? onBack!() : Navigator.maybePop(context);
    final yellow = tone == CnHeaderTone.yellow;
    final panel = yellow ? CnColors.secondaryContainer : CnColors.forest;
    final ink = yellow ? CnColors.primaryContainer : CnColors.inverseOnSurface;
    final accent = yellow ? CnColors.primaryContainer : CnColors.sunnyYellow;
    final insetTop = MediaQuery.of(context).padding.top;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: yellow ? Brightness.dark : Brightness.light,
        statusBarBrightness: yellow ? Brightness.light : Brightness.dark,
        systemNavigationBarColor: bodyColor,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: bodyColor,
        body: CustomScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverToBoxAdapter(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: ColoredBox(
                      color: panel,
                      child: CnRings(
                        centerX: 0.79,
                        centerY: 0.42,
                        color: yellow
                            ? CnColors.primaryContainer
                            : CnColors.secondaryContainer,
                        rings: const [(105, 0.2)],
                      ),
                    ),
                  ),
                  Padding(
                    // The design has no status bar; below a real one the
                    // header only needs a small gap.
                    padding: EdgeInsets.fromLTRB(
                      22,
                      insetTop + (insetTop > 0 ? 8 : 22),
                      22,
                      32,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          height: 44,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              if (showBack)
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: Semantics(
                                    button: true,
                                    label: 'Go back',
                                    excludeSemantics: true,
                                    onTap: back,
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: back,
                                      child: Container(
                                        width: 44,
                                        height: 44,
                                        decoration: const BoxDecoration(
                                          color: Colors.white,
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Symbols.chevron_left,
                                          size: 26,
                                          color: CnColors.primaryContainer,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              if (showLogo)
                                CnLogoLockup(
                                  fontSize: 23,
                                  markColor: yellow
                                      ? CnColors.primaryContainer
                                      : CnColors.sunnyYellow,
                                  textColor: yellow
                                      ? CnColors.primaryContainer
                                      : Colors.white,
                                ),
                            ],
                          ),
                        ),
                        if (eyebrow != null || headline != null)
                          const SizedBox(height: 24),
                        if (eyebrow != null)
                          Text(
                            eyebrow!.toUpperCase(),
                            style: CnText.monoCustom(
                              size: 11,
                              line: 16,
                              tracking: 0.2,
                              color: accent,
                            ),
                          ),
                        if (step != null) ...[
                          const SizedBox(height: 8),
                          _StepBars(
                            step: step!,
                            count: stepCount,
                            on: accent,
                            off: ink.withValues(alpha: 0.22),
                          ),
                        ],
                        if (headline != null) ...[
                          SizedBox(height: step != null ? 12 : 8),
                          Text(
                            headline!.toUpperCase(),
                            style: CnText.antonCustom(
                              size: headlineSize,
                              line: headlineSize * 0.956,
                              color: ink,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (fillBody)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(20, topGap, 20, bottomGap),
                  child: child,
                ),
              )
            else
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(20, topGap, 20, bottomGap),
                  child: child,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _StepBars extends StatelessWidget {
  const _StepBars({
    required this.step,
    required this.count,
    required this.on,
    required this.off,
  });

  final int step;
  final int count;
  final Color on;
  final Color off;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Step $step of $count',
      child: ExcludeSemantics(
        child: Row(
          children: [
            for (var i = 0; i < count; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: Container(
                  height: 6,
                  decoration: BoxDecoration(
                    color: i < step ? on : off,
                    borderRadius: BorderRadius.circular(CnRadius.full),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Filled progress bar used by multi-step forms ("Step 1 of 2" etc).
class CnStepBar extends StatelessWidget {
  const CnStepBar({super.key, required this.fraction});

  /// 0..1 of the bar that is filled.
  final double fraction;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(CnRadius.full),
      child: SizedBox(
        height: 6,
        child: Stack(
          children: [
            const Positioned.fill(
              child: ColoredBox(color: CnColors.surfaceContainer),
            ),
            FractionallySizedBox(
              widthFactor: fraction.clamp(0.0, 1.0),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: CnColors.secondaryContainer,
                  borderRadius: BorderRadius.circular(CnRadius.full),
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
