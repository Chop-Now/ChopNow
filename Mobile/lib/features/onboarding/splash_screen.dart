import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/auth_provider.dart';
import '../../core/services/auth_service.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_logo.dart';

/// Splash screen (Stitch: "Splash Screen").
///
/// Forest-green ground, centred logo lockup, one tagline and a thin yellow
/// progress bar. While it plays the app resolves the saved sign-in, then goes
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
      switch (auth.activeRole) {
        case 'business_owner':
          context.go('/business/dashboard');
        case 'rider':
          context.go('/rider/dashboard');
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
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: Padding(
                  // The design nudges the lockup 16px above true centre.
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CnLogoLockup(fontSize: 29),
                        const SizedBox(height: 20),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 280),
                          child: Text(
                            'Rescue Delicious Food\nat Great Prices',
                            textAlign: TextAlign.center,
                            style: CnText.custom(
                              size: 16,
                              line: 26,
                              weight: FontWeight.w500,
                              color: CnColors.cream,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 32),
                child: Semantics(
                  label: 'Loading',
                  child: SizedBox(
                    width: 150,
                    height: 3,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(CnRadius.full),
                      child: AnimatedBuilder(
                        animation: _progress,
                        builder: (_, __) => Stack(
                          children: [
                            const Positioned.fill(
                              child: ColoredBox(color: CnColors.forestLight),
                            ),
                            FractionallySizedBox(
                              widthFactor: 0.32 +
                                  0.68 *
                                      Curves.easeOut.transform(_progress.value),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: CnColors.sunnyYellow,
                                  borderRadius:
                                      BorderRadius.circular(CnRadius.full),
                                ),
                                child: const SizedBox.expand(),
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
          ),
        ),
      ),
    );
  }
}
