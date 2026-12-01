import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../cn_tokens.dart';
import 'cn_logo.dart';

/// The big "it worked" panel at the top of a result screen (design D5, E4,
/// E6): the logo, a tick in a circle, a mono eyebrow, an Anton headline and a
/// line of text, on Now Yellow or Moringa. An optional white back button sits
/// at the left.
class CnResultPanel extends StatelessWidget {
  const CnResultPanel({
    super.key,
    required this.headline,
    this.eyebrow,
    this.subtitle,
    this.onBack,
    this.yellow = true,
    this.icon = Symbols.check,
  });

  final String headline;
  final String? eyebrow;
  final String? subtitle;
  final VoidCallback? onBack;

  /// Now Yellow panel with Moringa ink; otherwise Moringa with cream ink.
  final bool yellow;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final panel = yellow ? CnColors.secondaryContainer : CnColors.forest;
    final ink = yellow ? CnColors.primaryContainer : CnColors.inverseOnSurface;
    final accent =
        yellow ? CnColors.primaryContainer : CnColors.secondaryContainer;
    final insetTop = MediaQuery.of(context).padding.top;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: yellow ? Brightness.dark : Brightness.light,
        statusBarBrightness: yellow ? Brightness.light : Brightness.dark,
      ),
      child: Container(
        width: double.infinity,
        color: panel,
        padding:
            EdgeInsets.fromLTRB(22, insetTop + (insetTop > 0 ? 8 : 16), 22, 26),
        child: Column(
          children: [
            SizedBox(
              height: 44,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (onBack != null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Semantics(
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
                  CnLogoLockup(
                    fontSize: 22,
                    markColor: yellow
                        ? CnColors.primaryContainer
                        : CnColors.sunnyYellow,
                    textColor:
                        yellow ? CnColors.primaryContainer : Colors.white,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            ExcludeSemantics(
              child: Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: yellow
                      ? CnColors.primaryContainer
                      : CnColors.secondaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  size: 44,
                  weight: 700,
                  color: yellow
                      ? CnColors.secondaryContainer
                      : CnColors.primaryContainer,
                ),
              ),
            ),
            if (eyebrow != null) ...[
              const SizedBox(height: 14),
              Text(
                eyebrow!.toUpperCase(),
                textAlign: TextAlign.center,
                style: CnText.monoCustom(
                  size: 11,
                  line: 16,
                  tracking: 0.2,
                  color: accent,
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              headline.toUpperCase(),
              textAlign: TextAlign.center,
              style: CnText.antonCustom(size: 46, line: 44, color: ink),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 10),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: CnText.bodyMd.copyWith(color: ink),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
