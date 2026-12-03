import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/utils/app_features.dart';

import '../../core/providers/auth_provider.dart';
import '../../core/services/auth_service.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_logo.dart';
import '../../ui/widgets/cn_rings.dart';

/// Splash screen (Stitch: "Splash Screen").
///
/// Moringa ground with two thin concentric rings, the centred logo lockup,
/// one mono tagline and three loading dots that light up in turn. While it plays the app resolves the saved sign-in, then goes
/// to the right place: home for a signed-in person, onboarding for a first
/// launch, the welcome screen otherwise.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  static const Duration _minimumDuration = Duration(milliseconds: 1800);

  late final AnimationController _progress;
  bool _minimumElapsed = false;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _progress = AnimationController(vsync: this, duration: _minimumDuration)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          _minimumElapsed = true;
          _tryNavigate();
        }
      })
      ..forward();
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  Future<void> _tryNavigate() async {
    if (!mounted || !_minimumElapsed || _navigated) return;

    final auth = ref.read(authProvider);
    // Still checking the saved sign-in (slow network or cold server): wait.
    // The listener in build() calls this again as soon as it resolves.
    if (auth is AuthInitial || auth is AuthLoading) return;

    final onboardingDone = await AuthService.hasCompletedOnboarding();
    if (!mounted || _navigated) return;
    _navigated = true;

    if (auth is AuthAuthenticated) {
      // An account left on the rider role (the rider app is not in this build)
      // goes back to the customer role so the app has something to show.
      if (!AppFeatures.riderApp &&
          auth.activeRole == 'rider' &&
          auth.user.roles.contains('consumer')) {
        try {
          await ref.read(authProvider.notifier).switchRole('consumer');
        } catch (_) {
          // Still lands on the customer home below.
        }
        if (!mounted) return;
      }
      switch (auth.activeRole) {
        case 'business_owner':
          context.go('/business/dashboard');
        case 'rider':
          context.go(AppFeatures.riderApp ? '/rider/dashboard' : '/home');
        default:
          context.go('/home');
      }
    } else if (!onboardingDone) {
      context.go('/onboarding');
    } else {
      context.go('/welcome');
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AuthState>(authProvider, (previous, next) {
      if (next is! AuthInitial && next is! AuthLoading) _tryNavigate();
    });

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
                centerY: 0.5,
                rings: [(210.5, 0.2), (150.5, 0.28)],
              ),
            ),
            SafeArea(
              child: Stack(
                children: [
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const CnLogoLockup(
                            fontSize: 36,
                            textColor: Colors.white,
                          ),
                          const SizedBox(height: 22),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              'RESCUE DELICIOUS FOOD AT GREAT PRICES',
                              maxLines: 1,
                              textAlign: TextAlign.center,
                              style: CnText.monoCustom(
                                size: 11.5,
                                line: 16,
                                weight: FontWeight.w400,
                                tracking: 0.2,
                                color: CnColors.sunnyYellow,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 90,
                    child: Semantics(
                      label: 'Loading',
                      child: Center(
                        child: AnimatedBuilder(
                          animation: _progress,
                          builder: (_, __) => _LoadingDots(t: _progress.value),
                        ),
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

/// Three 9px dots: the first is always Now Yellow, the next two light up as
/// the minimum splash time passes (a finite animation, no endless loop).
class _LoadingDots extends StatelessWidget {
  const _LoadingDots({required this.t});

  final double t;

  @override
  Widget build(BuildContext context) {
    double alpha(int i) {
      if (i == 0) return 1;
      final start = i * 0.28;
      final k = ((t - start) / 0.2).clamp(0.0, 1.0);
      return 0.28 + (i == 1 ? 0.45 : 0.3) * k;
    }

    return ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 3; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: CnColors.sunnyYellow.withValues(alpha: alpha(i)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
