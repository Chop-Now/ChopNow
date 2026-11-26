import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_banner.dart';
import '../../ui/widgets/cn_button.dart';
import '../../ui/widgets/cn_text_field.dart';

/// The calm full-screen states of Stitch flow 11: offline, not found, an
/// error, maintenance, update, session ended, and the location and
/// notification primers. Each is a plain widget that takes its actions, so
/// the same screen serves the app gate, a route, or a test.

/// The common layout: art on top, a title and a line, then the buttons.
class SystemPage extends StatelessWidget {
  const SystemPage({
    super.key,
    required this.art,
    required this.title,
    this.body,
    this.primary,
    this.secondary,
    this.footnote,
    this.extra,
    this.onClose,
    this.onBack,
  });

  final Widget art;
  final String title;
  final String? body;
  final Widget? primary;
  final Widget? secondary;
  final String? footnote;

  /// Anything between the text and the buttons (a search field, a card).
  final Widget? extra;
  final VoidCallback? onClose;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CnColors.surface,
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: 48,
              child: Row(
                children: [
                  if (onBack != null) _TopIcon(icon: Symbols.arrow_back, label: 'Go back', onTap: onBack!),
                  const Spacer(),
                  if (onClose != null) _TopIcon(icon: Symbols.close, label: 'Close', onTap: onClose!),
                ],
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, c) => SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: CnSpace.margin),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: c.maxHeight),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(height: CnSpace.md),
                        art,
                        const SizedBox(height: CnSpace.lg),
                        Text(title,
                            textAlign: TextAlign.center,
                            style: CnText.displayMd.copyWith(color: CnColors.primary, height: 1.2)),
                        if (body != null) ...[
                          const SizedBox(height: 10),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 320),
                            child: Text(body!,
                                textAlign: TextAlign.center,
                                style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant, height: 1.5)),
                          ),
                        ],
                        if (extra != null) ...[
                          const SizedBox(height: CnSpace.md),
                          ConstrainedBox(constraints: const BoxConstraints(maxWidth: 400), child: extra!),
                        ],
                        const SizedBox(height: CnSpace.lg),
                        if (primary != null) ConstrainedBox(constraints: const BoxConstraints(maxWidth: 400), child: primary!),
                        if (secondary != null) ...[
                          const SizedBox(height: 12),
                          ConstrainedBox(constraints: const BoxConstraints(maxWidth: 400), child: secondary!),
                        ],
                        if (footnote != null) ...[
                          const SizedBox(height: 12),
                          Text(footnote!,
                              textAlign: TextAlign.center,
                              style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                        ],
                        const SizedBox(height: CnSpace.md),
                      ],
                    ),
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

class _TopIcon extends StatelessWidget {
  const _TopIcon({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(width: 56, height: 48, child: Icon(icon, size: 24, color: CnColors.primary)),
        ),
      );
}

/// A big round badge with an icon, softly pulsing (still when the phone asks
/// for reduced motion).
class SystemArt extends StatefulWidget {
  const SystemArt({super.key, required this.icon, this.size = 176, this.badge});

  final IconData icon;
  final double size;

  /// A small icon on the corner (a slash for "off", a spark for "ok").
  final IconData? badge;

  @override
  State<SystemArt> createState() => _SystemArtState();
}

class _SystemArtState extends State<SystemArt> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2200))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.of(context).disableAnimations;
    return ExcludeSemantics(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = still ? 0.0 : Curves.easeInOut.transform(_c.value);
            return Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: widget.size * (0.92 + 0.08 * t),
                  height: widget.size * (0.92 + 0.08 * t),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: CnColors.secondaryContainer.withValues(alpha: 0.18 + 0.12 * (1 - t)),
                  ),
                ),
                Container(
                  width: widget.size * 0.72,
                  height: widget.size * 0.72,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: CnColors.surfaceContainerLowest,
                    boxShadow: CnShadow.md,
                  ),
                  child: Icon(widget.icon, size: widget.size * 0.34, color: CnColors.primaryContainer),
                ),
                if (widget.badge != null)
                  Positioned(
                    right: widget.size * 0.14,
                    bottom: widget.size * 0.14,
                    child: Container(
                      width: widget.size * 0.26,
                      height: widget.size * 0.26,
                      decoration: BoxDecoration(
                        color: CnColors.secondaryContainer,
                        shape: BoxShape.circle,
                        border: Border.all(color: CnColors.surface, width: 3),
                      ),
                      child: Icon(widget.badge, size: widget.size * 0.14, color: CnColors.primary),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

Widget _yellow(String label, VoidCallback? onTap, {IconData? icon, bool busy = false}) =>
    CnButton.cta(label: label, leading: icon, loading: busy, onPressed: busy ? null : onTap);

Widget _outline(String label, VoidCallback? onTap, {IconData? icon}) =>
    CnButton.outlined(label: label, leading: icon, height: 52, onPressed: onTap);

/// "You are offline".
class OfflineScreen extends StatelessWidget {
  const OfflineScreen({super.key, required this.onRetry, this.busy = false});

  final VoidCallback onRetry;
  final bool busy;

  @override
  Widget build(BuildContext context) => SystemPage(
        art: const SystemArt(icon: Symbols.wifi_off),
        title: 'You are offline',
        body: 'Check your connection and try again.',
        primary: _yellow(busy ? 'Checking signal...' : 'Try again', onRetry, icon: Symbols.sync, busy: busy),
        footnote: 'Saved items are still available to view.',
      );
}

/// "We could not find that page".
class NotFoundScreen extends StatelessWidget {
  const NotFoundScreen({super.key, required this.onHome});

  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) => SystemPage(
        art: const SystemArt(icon: Symbols.search, badge: Symbols.question_mark),
        title: 'We could not find that page',
        body: 'The page may have moved or no longer exists.',
        primary: _yellow('Back to home', onHome, icon: Symbols.home),
      );
}

/// "Something went wrong".
class SomethingWentWrongScreen extends StatelessWidget {
  const SomethingWentWrongScreen({super.key, required this.onRetry, required this.onContact});

  final VoidCallback onRetry;
  final VoidCallback onContact;

  @override
  Widget build(BuildContext context) => SystemPage(
        art: const SystemArt(icon: Symbols.refresh, badge: Symbols.build),
        title: 'Something went wrong',
        body: 'It is on our side. Please try again in a moment.',
        primary: _yellow('Try again', onRetry, icon: Symbols.refresh),
        secondary: _outline('Contact support', onContact, icon: Symbols.chat_bubble_outline),
      );
}

/// "We are making ChopNow better".
class MaintenanceScreen extends StatelessWidget {
  const MaintenanceScreen({super.key, required this.onCheck, this.busy = false});

  final VoidCallback onCheck;
  final bool busy;

  @override
  Widget build(BuildContext context) => SystemPage(
        art: const SystemArt(icon: Symbols.construction),
        title: 'We are making ChopNow better',
        body: 'We will be back shortly.',
        primary: _yellow(busy ? 'Checking...' : 'Check again', onCheck, icon: Symbols.refresh, busy: busy),
      );
}

/// "Update ChopNow".
class UpdateRequiredScreen extends StatelessWidget {
  const UpdateRequiredScreen({super.key, required this.onUpdate});

  final VoidCallback onUpdate;

  @override
  Widget build(BuildContext context) => SystemPage(
        art: const SystemArt(icon: Symbols.system_update),
        title: 'Update ChopNow',
        body: 'A new version is needed to keep ordering.',
        primary: _yellow('Update now', onUpdate, icon: Symbols.system_update),
      );
}

/// "Please log in again".
class SessionExpiredScreen extends StatelessWidget {
  const SessionExpiredScreen({super.key, required this.onLogin});

  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) => SystemPage(
        art: const SystemArt(icon: Symbols.lock),
        title: 'Please log in again',
        body: 'For your security you were signed out.',
        primary: _yellow('Log in', onLogin),
      );
}

/// "Find surplus food near you": asked before the phone's own prompt.
class LocationAllowScreen extends StatelessWidget {
  const LocationAllowScreen({super.key, required this.onAllow, required this.onManual, this.busy = false, this.problem});

  final VoidCallback onAllow;
  final VoidCallback onManual;
  final bool busy;
  final String? problem;

  @override
  Widget build(BuildContext context) => SystemPage(
        art: const SystemArt(icon: Symbols.location_on, size: 232),
        title: 'Find surplus food near you',
        body: 'ChopNow uses your location to show nearby vendors and for delivery.',
        extra: problem == null ? null : CnBanner.error(problem!),
        primary: _yellow('Allow location', onAllow, busy: busy),
        secondary: _outline('Enter address manually', busy ? null : onManual),
      );
}

/// "Location is off": the phone's location is off or refused, with a way to
/// type an address instead.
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
  Widget build(BuildContext context) => SystemPage(
        onBack: onBack,
        art: const SystemArt(icon: Symbols.location_off, size: 168),
        title: 'Location is off',
        body: 'Turn on location in your phone settings to see nearby vendors.',
        extra: Column(
          children: [
            CnTextField(
              label: 'Or search for an address',
              controller: controller,
              hint: 'Search for an address',
              style: CnFieldStyle.card,
              height: 56,
              leadingIcon: Symbols.search,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => onSearch(),
              errorText: problem,
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: CnButton.text(label: busy ? 'Searching...' : 'Use this address', expand: false, onPressed: busy ? null : onSearch),
            ),
          ],
        ),
        primary: _outline('Open settings', onSettings, icon: Symbols.settings),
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
        onClose: onNotNow,
        art: const SystemArt(icon: Symbols.notifications_active, badge: Symbols.eco),
        title: 'Stay in the loop',
        body: 'Get updates on your orders and pickups.',
        primary: _yellow('Turn on notifications', onTurnOn, icon: Symbols.notifications_active, busy: busy),
        secondary: CnButton.text(label: 'Not now', onPressed: busy ? null : onNotNow),
      );
}
