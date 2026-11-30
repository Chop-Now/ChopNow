import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../cn_tokens.dart';
import 'cn_logo.dart';

/// The compact Moringa bar at the top of inner screens (design C5, D1, E2,
/// G1, H4...): a white round back button, the centred logo with a small mono
/// caption under it, and optional trailing buttons. About 72px tall, padded
/// below the status bar / notch / dynamic island.
class CnTopBar extends StatelessWidget {
  const CnTopBar({
    super.key,
    this.caption,
    this.onBack,
    this.trailing,
    this.showLogo = true,
  });

  /// Mono line under the logo ("YOUR CART"). Upper-cased here.
  final String? caption;

  /// Shows the back button when set.
  final VoidCallback? onBack;

  /// Widgets on the right (a 44px circle, or a text link).
  final Widget? trailing;
  final bool showLogo;

  static const SystemUiOverlayStyle overlay = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
  );

  @override
  Widget build(BuildContext context) {
    final insetTop = MediaQuery.of(context).padding.top;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlay,
      child: ColoredBox(
        color: CnColors.forest,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            insetTop + (insetTop > 0 ? 6 : 14),
            20,
            14,
          ),
          child: SizedBox(
            height: 44,
            child: Row(
              children: [
                SizedBox(
                  width: 44,
                  child: onBack == null
                      ? null
                      : Semantics(
                          button: true,
                          label: 'Go back',
                          excludeSemantics: true,
                          onTap: onBack,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: onBack,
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
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (showLogo)
                          const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: CnLogoLockup(
                              fontSize: 20,
                              textColor: Colors.white,
                            ),
                          ),
                        if (caption != null && caption!.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 3),
                            child: Text(
                              caption!.toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: CnText.monoCustom(
                                size: 10,
                                line: 12,
                                tracking: 0.2,
                                color: CnColors.sunnyYellow,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                SizedBox(
                  width: trailing == null ? 44 : null,
                  child: trailing,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Clear cart" style text action for a [CnTopBar]'s trailing side.
class CnTopBarLink extends StatelessWidget {
  const CnTopBarLink({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
          child: Center(
            widthFactor: 1,
            child: Text(
              label,
              style: CnText.custom(
                size: 14,
                line: 18,
                weight: FontWeight.w700,
                color: CnColors.sunnyYellow,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
