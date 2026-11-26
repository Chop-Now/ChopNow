import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../cn_tokens.dart';

/// Page frame for the sign-up, login and reset screens: a cream header bar
/// (with an optional back arrow) over a scrolling 20px-margin body.
class CnFormPage extends StatelessWidget {
  const CnFormPage({
    super.key,
    required this.child,
    this.onBack,
    this.showBack = true,
    this.topGap = 8,
    this.bottomGap = 32,
  });

  final Widget child;
  final VoidCallback? onBack;
  final bool showBack;
  final double topGap;
  final double bottomGap;

  @override
  Widget build(BuildContext context) {
    void back() => onBack != null ? onBack!() : Navigator.maybePop(context);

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
        body: Column(
          children: [
            Container(
              decoration: const BoxDecoration(
                color: CnColors.cream,
                boxShadow: [
                  BoxShadow(
                    color: Color(0x0A000000),
                    offset: Offset(0, 1),
                    blurRadius: 8,
                  ),
                ],
              ),
              child: SafeArea(
                bottom: false,
                child: SizedBox(
                  height: showBack ? 56 : 8,
                  child: showBack
                      ? Align(
                          alignment: Alignment.centerLeft,
                          child: Padding(
                            padding: const EdgeInsets.only(left: 12),
                            child: Semantics(
                              button: true,
                              label: 'Go back',
                              excludeSemantics: true,
                              onTap: back,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: back,
                                child: const SizedBox(
                                  width: 44,
                                  height: 44,
                                  child: Icon(
                                    Symbols.arrow_back,
                                    size: 24,
                                    color: CnColors.onSurface,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        )
                      : null,
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.fromLTRB(
                  CnSpace.margin,
                  topGap,
                  CnSpace.margin,
                  bottomGap,
                ),
                child: child,
              ),
            ),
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
        height: 8,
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
