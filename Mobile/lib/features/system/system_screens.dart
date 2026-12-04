import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_banner.dart';
import '../../ui/widgets/cn_button.dart';
import '../../ui/widgets/cn_header_panel.dart';
import '../../ui/widgets/cn_logo.dart';
import '../../ui/widgets/cn_rings.dart';
import '../../ui/widgets/cn_text_field.dart';
import '../../ui/widgets/cn_top_bar.dart';

/// The calm full-screen states of flow 11 (design K1-K8, B9): offline, not
/// found, an error, maintenance, update, session ended, and the location and
/// notification primers. Each is a plain widget that takes its actions, so
/// the same screen serves the app gate, a route, or a test.

/// Which colour a system page is drawn in (read by [SystemArt] and buttons).
class _SystemTone extends InheritedWidget {
  const _SystemTone({required this.light, required super.child});

  final bool light;

  static bool lightOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_SystemTone>()?.light ?? false;

  @override
  bool updateShouldNotify(_SystemTone old) => old.light != light;
}

/// The common layout: the logo, a ringed icon, a mono eyebrow, an Anton
/// headline (broken into lines by "\n") and a line of text, then the buttons
/// at the bottom.
class SystemPage extends StatelessWidget {
  const SystemPage({
    super.key,
    required this.art,
    required this.title,
    this.eyebrow,
    this.body,
    this.primary,
    this.secondary,
    this.footnote,
    this.extra,
    this.onClose,
    this.onBack,
    this.light = false,
  });

  final Widget art;

  /// Upper-cased here; use "\n" for the design's line break.
  final String title;

  /// Small mono line above the headline ("BACK SHORTLY").
  final String? eyebrow;
  final String? body;
  final Widget? primary;
  final Widget? secondary;
  final String? footnote;

  /// Anything between the text and the buttons (a search field, a card).
  final Widget? extra;
  final VoidCallback? onClose;
  final VoidCallback? onBack;

  /// Cream ground with Moringa text instead of the Moringa ground.
  final bool light;

  /// The icon's circle is centred this far below the top bar.
  static const double _artCentre = 171;

  @override
  Widget build(BuildContext context) {
    final ink = light ? CnColors.primaryContainer : CnColors.inverseOnSurface;
    final soft = light
        ? CnColors.onSurfaceVariant
        : CnColors.inverseOnSurface.withValues(alpha: 0.9);
    final top = MediaQuery.of(context).padding.top;
    return _SystemTone(
      light: light,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: light
            ? CnHeaderPanel.overlay(CnHeaderTone.yellow)
            : CnTopBar.overlay,
        child: Scaffold(
          backgroundColor: light ? CnColors.surface : CnColors.forest,
          body: Stack(
            children: [
              Positioned.fill(
                child: LayoutBuilder(
                  builder: (context, c) => CnRings(
                    // One thin ring behind the icon and the headline.
                    centerY: ((top + 56 + _artCentre + 69) / c.maxHeight).clamp(0.0, 1.0),
                    color: light ? CnColors.primaryContainer : CnColors.secondaryContainer,
                    rings: [(190, light ? 0.14 : 0.2)],
                  ),
                ),
              ),
              SafeArea(
                child: Column(
                  children: [
                    SizedBox(
                      height: 56,
                      child: Row(
                        children: [
                          SizedBox(
                            width: 56,
                            child: onBack == null
                                ? null
                                : _TopIcon(
                                    icon: Symbols.arrow_back,
                                    label: 'Go back',
                                    onTap: onBack!,
                                    light: light,
                                  ),
                          ),
                          Expanded(
                            child: Center(
                              child: CnLogoLockup(
                                fontSize: 22,
                                markColor: light ? CnColors.primaryContainer : CnColors.sunnyYellow,
                                textColor: light ? CnColors.primaryContainer : Colors.white,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 56,
                            child: onClose == null
                                ? null
                                : _TopIcon(
                                    icon: Symbols.close,
                                    label: 'Close',
                                    onTap: onClose!,
                                    light: light,
                                  ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Column(
                          children: [
                            const SizedBox(height: _artCentre - 50),
                            art,
                            const SizedBox(height: 20),
                            if (eyebrow != null) ...[
                              Text(
                                eyebrow!.toUpperCase(),
                                textAlign: TextAlign.center,
                                style: CnText.monoCustom(
                                  size: 10,
                                  line: 14,
                                  tracking: 0.22,
                                  color: light
                                      ? CnColors.tertiaryContainer
                                      : CnColors.secondaryContainer,
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],
                            Semantics(
                              header: true,
                              child: Text(
                                title.toUpperCase(),
                                textAlign: TextAlign.center,
                                style: CnText.antonCustom(
                                  size: 46,
                                  line: 44,
                                  color: ink,
                                ),
                              ),
                            ),
                            if (body != null) ...[
                              const SizedBox(height: 18),
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 320),
                                child: Text(
                                  body!,
                                  textAlign: TextAlign.center,
                                  style: CnText.custom(size: 15, line: 22, color: soft),
                                ),
                              ),
                            ],
                            if (extra != null) ...[
                              const SizedBox(height: CnSpace.md),
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 400),
                                child: extra!,
                              ),
                            ],
                            const SizedBox(height: CnSpace.lg),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (primary != null) primary!,
                          if (secondary != null) ...[
                            const SizedBox(height: 10),
                            secondary!,
                          ],
                          if (footnote != null) ...[
                            const SizedBox(height: 12),
                            Text(
                              footnote!,
                              textAlign: TextAlign.center,
                              style: CnText.labelMd.copyWith(color: soft, fontWeight: FontWeight.w400),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopIcon extends StatelessWidget {
  const _TopIcon({
    required this.icon,
    required this.label,
    required this.onTap,
    required this.light,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool light;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(
            width: 56,
            height: 48,
            child: Icon(
              icon,
              size: 24,
              color: light ? CnColors.primaryContainer : CnColors.inverseOnSurface,
            ),
          ),
        ),
      );
}

/// The round icon of a system page: Now Yellow with a Moringa icon on the
/// Moringa ground, Moringa with a yellow icon on the cream one. [badge] draws
/// a small Pepper dot (a pending notification).
class SystemArt extends StatelessWidget {
  const SystemArt({super.key, required this.icon, this.badge = false, this.size = 100});

  final IconData icon;
  final bool badge;

  /// Diameter of the circle.
  final double size;

  @override
  Widget build(BuildContext context) {
    final light = _SystemTone.lightOf(context);
    return ExcludeSemantics(
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: light ? CnColors.primaryContainer : CnColors.secondaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: size * 0.46,
                weight: 500,
                color: light ? CnColors.secondaryContainer : CnColors.primaryContainer,
              ),
            ),
            if (badge)
              Positioned(
                top: size * 0.04,
                right: size * 0.04,
                child: Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: CnColors.tertiaryContainer,
                    shape: BoxShape.circle,
                    border: Border.all(color: CnColors.forest, width: 3),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

Widget _yellow(String label, VoidCallback? onTap, {bool busy = false, bool light = false}) =>
    light
        ? CnButton.dark(label: label, loading: busy, onPressed: busy ? null : onTap)
        : CnButton.cta(label: label, trailing: Symbols.arrow_forward, loading: busy, onPressed: busy ? null : onTap);

Widget _creamButton(String label, VoidCallback? onTap) => CnButton.filled(
      label: label,
      background: CnColors.surfaceContainerLow,
      foreground: CnColors.primaryContainer,
      border: CnColors.outlineVariant,
      shadow: const [],
      onPressed: onTap,
    );

/// "You are offline".
class OfflineScreen extends StatelessWidget {
  const OfflineScreen({super.key, required this.onRetry, this.busy = false});

  final VoidCallback onRetry;
  final bool busy;

  @override
  Widget build(BuildContext context) => SystemPage(
        art: const SystemArt(icon: Symbols.close),
        eyebrow: 'Checking signal...',
        title: 'You are\noffline.',
        body: 'Check your connection and try again.',
        primary: _yellow(busy ? 'Checking signal...' : 'Try again', onRetry, busy: busy),
        footnote: 'This screen goes away on its own when your signal is back.',
      );
}

/// "We could not find that page".
class NotFoundScreen extends StatelessWidget {
  const NotFoundScreen({super.key, required this.onHome});

  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) => SystemPage(
        light: true,
        art: const SystemArt(icon: Symbols.map),
        eyebrow: '404',
        title: 'We could not\nfind that page.',
        body: 'The page may have moved or no longer exists.',
        primary: _yellow('Back to home', onHome, light: true),
      );
}

/// "Something went wrong".
class SomethingWentWrongScreen extends StatelessWidget {
  const SomethingWentWrongScreen({super.key, required this.onRetry, required this.onContact});

  final VoidCallback onRetry;
  final VoidCallback onContact;

  @override
  Widget build(BuildContext context) => SystemPage(
        light: true,
        art: const SystemArt(icon: Symbols.help),
        eyebrow: 'It is on our side',
        title: 'Something\nwent wrong.',
        body: 'Please try again in a moment.',
        primary: _yellow('Try again', onRetry, light: true),
        secondary: CnInlineLink(
          label: 'Contact support',
          style: CnText.bodySemibold.copyWith(decoration: TextDecoration.underline),
          onTap: onContact,
        ),
      );
}

/// "We are making ChopNow better".
class MaintenanceScreen extends StatelessWidget {
  const MaintenanceScreen({super.key, required this.onCheck, this.busy = false});

  final VoidCallback onCheck;
  final bool busy;

  @override
  Widget build(BuildContext context) => SystemPage(
        art: const SystemArt(icon: Symbols.light_mode),
        eyebrow: 'Back shortly',
        title: 'We are making\nChopNow better.',
        body: 'We will be back shortly.',
        primary: _yellow(busy ? 'Checking...' : 'Check again', onCheck, busy: busy),
      );
}

/// "Update ChopNow".
class UpdateRequiredScreen extends StatelessWidget {
  const UpdateRequiredScreen({super.key, required this.onUpdate});

  final VoidCallback onUpdate;

  @override
  Widget build(BuildContext context) => SystemPage(
        art: const SystemArt(icon: Symbols.trending_up),
        eyebrow: 'New version',
        title: 'Update\nChopNow.',
        body: 'A new version is needed to keep ordering.',
        primary: _yellow('Update now', onUpdate),
      );
}

/// "Please log in again".
class SessionExpiredScreen extends StatelessWidget {
  const SessionExpiredScreen({super.key, required this.onLogin});

  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) => SystemPage(
        art: const SystemArt(icon: Symbols.lock),
        eyebrow: 'For your security',
        title: 'Please log\nin again.',
        body: 'For your security you were signed out.',
        primary: _yellow('Log in', onLogin),
      );
}

/// "Find surplus food near you": asked before the phone's own prompt (K6).
class LocationAllowScreen extends StatelessWidget {
  const LocationAllowScreen({super.key, required this.onAllow, required this.onManual, this.busy = false, this.problem});

  final VoidCallback onAllow;
  final VoidCallback onManual;
  final bool busy;
  final String? problem;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: CnHeaderPanel.overlay(CnHeaderTone.yellow),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: Column(
          children: [
            SizedBox(
              height: top + 330,
              width: double.infinity,
              child: Stack(
                children: [
                  const Positioned.fill(child: ColoredBox(color: CnColors.secondaryContainer)),
                  Positioned.fill(
                    child: CnRings(
                      centerY: (top + 182) / (top + 330),
                      color: CnColors.primaryContainer,
                      rings: const [(37, 0.3), (62, 0.2), (94, 0.12)],
                    ),
                  ),
                  Positioned(
                    top: top + 14,
                    left: 0,
                    right: 0,
                    child: const Center(
                      child: CnLogoLockup(
                        fontSize: 22,
                        markColor: CnColors.primaryContainer,
                        textColor: CnColors.primaryContainer,
                      ),
                    ),
                  ),
                  Positioned(
                    top: top + 182 - 38,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: ExcludeSemantics(
                        child: Container(
                          width: 76,
                          height: 76,
                          decoration: const BoxDecoration(color: CnColors.primaryContainer, shape: BoxShape.circle),
                          child: const Icon(Symbols.location_on, size: 34, fill: 1, color: CnColors.secondaryContainer),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 23, 22, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('LOCATION',
                        style: CnText.monoCustom(size: 10, line: 14, tracking: 0.22, color: CnColors.tertiaryContainer)),
                    const SizedBox(height: 10),
                    Semantics(
                      header: true,
                      child: Text('FIND SURPLUS FOOD\nNEAR YOU.',
                          style: CnText.antonCustom(size: 44, line: 42, color: CnColors.primaryContainer)),
                    ),
                    const SizedBox(height: 14),
                    Text('ChopNow uses your location to show nearby vendors and for delivery.',
                        style: CnText.custom(size: 15, line: 22, color: CnColors.onSurfaceVariant)),
                    if (problem != null) ...[
                      const SizedBox(height: 14),
                      CnBanner.error(problem!),
                    ],
                  ],
                ),
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 8, 22, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _yellow('Allow location', onAllow, busy: busy, light: true),
                    const SizedBox(height: 10),
                    _creamButton('Enter address manually', busy ? null : onManual),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Location is off": the phone's location is off or refused, with a way to
/// type an address instead (K7).
class LocationOffScreen extends StatelessWidget {
  const LocationOffScreen({
    super.key,
    required this.controller,
    required this.onSearch,
    required this.onSettings,
    required this.onBack,
    this.busy = false,
    this.problem,
  });

  final TextEditingController controller;
  final VoidCallback onSearch;
  final VoidCallback onSettings;
  final VoidCallback onBack;
  final bool busy;
  final String? problem;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.white,
        body: Column(
          children: [
            CnTopBar(caption: 'Location', onBack: onBack),
            Expanded(
              child: SingleChildScrollView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(22, 32, 22, 12),
                child: Column(
                  children: [
                    ExcludeSemantics(
                      child: Container(
                        width: 84,
                        height: 84,
                        decoration: const BoxDecoration(color: CnColors.surfaceContainerLow, shape: BoxShape.circle),
                        child: const Icon(Symbols.location_on, size: 38, color: CnColors.primaryContainer),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Semantics(
                      header: true,
                      child: Text('LOCATION IS OFF.',
                          textAlign: TextAlign.center,
                          style: CnText.antonCustom(size: 44, line: 46, color: CnColors.primaryContainer)),
                    ),
                    const SizedBox(height: 10),
                    Text('Turn on location in your phone settings to see nearby vendors.',
                        textAlign: TextAlign.center,
                        style: CnText.custom(size: 15, line: 22, color: CnColors.onSurfaceVariant)),
                    const SizedBox(height: 20),
                    CnButton.dark(label: 'Open settings', onPressed: onSettings),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        const Expanded(child: Divider(height: 1, color: CnColors.outlineVariant)),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Text('Or search for an address',
                              style: CnText.labelMd.copyWith(
                                  color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                        ),
                        const Expanded(child: Divider(height: 1, color: CnColors.outlineVariant)),
                      ],
                    ),
                    const SizedBox(height: 16),
                    CnTextField(
                      label: 'Search for an address',
                      hideLabel: true,
                      controller: controller,
                      hint: 'Search for an address',
                      leadingIcon: Symbols.search,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => onSearch(),
                      errorText: problem,
                    ),
                  ],
                ),
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 8, 22, 16),
                child: CnButton.cta(
                  label: busy ? 'Searching...' : 'Use this address',
                  trailing: Symbols.arrow_forward,
                  onPressed: busy ? null : onSearch,
                ),
              ),
            ),
          ],
        ),
      );
}

/// "Stay in the loop": asked before the phone's own prompt.
class NotificationPrimerScreen extends StatelessWidget {
  const NotificationPrimerScreen({super.key, required this.onTurnOn, required this.onNotNow, this.busy = false});

  final VoidCallback onTurnOn;
  final VoidCallback onNotNow;
  final bool busy;

  @override
  Widget build(BuildContext context) => SystemPage(
        art: const SystemArt(icon: Symbols.notifications, badge: true, size: 108),
        eyebrow: 'Never miss a pickup',
        title: 'Stay in\nthe loop.',
        body: 'Get updates on your orders and pickups.',
        primary: _yellow('Turn on notifications', onTurnOn, busy: busy),
        secondary: CnInlineLink(
          label: 'Not now',
          color: CnColors.inverseOnSurface,
          style: CnText.bodySemibold.copyWith(decoration: TextDecoration.underline),
          onTap: busy ? null : onNotNow,
        ),
      );
}
