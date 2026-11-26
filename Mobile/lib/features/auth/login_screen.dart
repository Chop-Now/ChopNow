import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/providers/auth_provider.dart';
import '../../core/services/apple_auth_service.dart';
import '../../core/services/biometric_service.dart';
import '../../core/services/google_auth_service.dart';
import '../../core/utils/password_rules.dart';
import '../../core/utils/role_routes.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_banner.dart';
import '../../ui/widgets/cn_button.dart';
import '../../ui/widgets/cn_form_page.dart';
import '../../ui/widgets/cn_logo.dart';
import '../../ui/widgets/cn_social_button.dart';
import '../../ui/widgets/cn_text_field.dart';
import 'verify_email_screen.dart';

/// What the server says for a wrong email or password; the screen shows the
/// design's own wording for it.
const String _wrongCredentialsStart = 'Invalid email or password';

/// Log in (Stitch: "Log In" and "Log In - Error State").
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();

  bool _submitted = false;
  bool _googleBusy = false;
  bool _appleBusy = false;
  bool _handled = false;
  String? _localError;

  bool _biometricReady = false;
  IconData _biometricIcon = Symbols.fingerprint;

  @override
  void initState() {
    super.initState();
    // Anything left over from another screen's failed attempt is not news here.
    Future.microtask(() {
      if (mounted) ref.read(authProvider.notifier).clearError();
    });
    _checkBiometrics();
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _checkBiometrics() async {
    try {
      final available = await BiometricService.isAvailable;
      final enabled = await BiometricService.isEnabled;
      if (!available || !enabled) return;
      final icon = await BiometricService.biometricIcon;
      if (!mounted) return;
      setState(() {
        _biometricReady = true;
        _biometricIcon = icon;
      });
    } catch (_) {
      // No biometric button; the password form still works.
    }
  }

  // ── Validation ──
  String? get _emailError {
    if (!_submitted) return null;
    final v = _email.text.trim();
    if (v.isEmpty) return 'Please enter your email address.';
    if (!isValidEmail(v)) return 'Enter a valid email, like name@example.com.';
    return null;
  }

  String? get _passwordError =>
      _submitted && _password.text.isEmpty ? 'Please enter your password.' : null;

  void _edited() {
    // Typing again dismisses the last failure.
    if (_localError != null) _localError = null;
    ref.read(authProvider.notifier).clearError();
    setState(() {});
  }

  // ── Actions ──
  void _submit() {
    ref.read(loginNoticeProvider.notifier).state = null;
    setState(() {
      _submitted = true;
      _localError = null;
    });
    if (_emailError != null || _passwordError != null) return;
    HapticFeedback.mediumImpact();
    ref.read(authProvider.notifier).login(
          email: _email.text.trim(),
          password: _password.text,
        );
  }

  Future<void> _google() async {
    HapticFeedback.mediumImpact();
    setState(() {
      _googleBusy = true;
      _localError = null;
    });
    try {
      final idToken = await GoogleAuthService.signIn();
      if (idToken == null) return; // cancelled
      await ref.read(authProvider.notifier).loginWithGoogle(idToken);
    } catch (_) {
      if (mounted) {
        setState(() => _localError = 'Google sign-in failed. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _googleBusy = false);
    }
  }

  Future<void> _apple() async {
    HapticFeedback.mediumImpact();
    setState(() {
      _appleBusy = true;
      _localError = null;
    });
    try {
      final result = await AppleAuthService.signIn();
      if (result == null) return; // cancelled
      await ref.read(authProvider.notifier).loginWithApple(
            identityToken: result.identityToken,
            rawNonce: result.rawNonce,
            firstName: result.firstName,
            lastName: result.lastName,
          );
    } catch (_) {
      if (mounted) {
        setState(() => _localError = 'Apple sign-in failed. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _appleBusy = false);
    }
  }

  Future<void> _biometric() async {
    HapticFeedback.mediumImpact();
    setState(() => _localError = null);
    final ok = await BiometricService.authenticate(
      reason: 'Authenticate to log in to ChopNow',
    );
    if (!ok) return;
    final signedIn =
        await ref.read(authProvider.notifier).loginWithBiometrics();
    if (!signedIn && mounted && ref.read(authProvider) is! AuthError) {
      setState(() => _localError =
          'No saved biometric login. Please log in with your password first.');
    }
  }

  void _onAuthChange(AuthState? _, AuthState next) {
    if (next is AuthAuthenticated && !_handled) {
      _handled = true;
      HapticFeedback.heavyImpact();
      if (mounted) context.go(homePathForRole(next.activeRole));
    } else if (next is AuthError && next.code == 'EMAIL_NOT_VERIFIED') {
      ref.read(authProvider.notifier).clearError();
      if (mounted) {
        context.go(
          '/auth/verify-email',
          extra: VerifyEmailArgs(email: _email.text.trim()),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AuthState>(authProvider, _onAuthChange);

    final auth = ref.watch(authProvider);
    final busy = auth is AuthLoading;
    final anyBusy = busy || _googleBusy || _appleBusy;

    final serverMessage = auth is AuthError ? auth.message : null;
    final wrongCredentials =
        serverMessage != null && serverMessage.startsWith(_wrongCredentialsStart);
    // Anything other than wrong credentials (no network, too many tries...) is
    // not about the fields, so it is shown as a notice above the button.
    final notice =
        _localError ?? (wrongCredentials ? null : serverMessage);
    final info = ref.watch(loginNoticeProvider);

    return CnFormPage(
      onBack: () => context.canPop() ? context.pop() : context.go('/welcome'),
      topGap: 12,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Align(
            alignment: Alignment.centerLeft,
            child: CnAppIconBadge(size: 40),
          ),
          const SizedBox(height: CnSpace.sm + 4),
          Text(
            'Welcome back',
            style: CnText.displayMd.copyWith(
              color: CnColors.primary,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Log in to rescue fresh surplus food across Kigali.',
            style: CnText.bodyMd.copyWith(color: CnColors.onSurface),
          ),
          const SizedBox(height: CnSpace.lg),
          CnGoogleButton(
            onPressed: anyBusy ? null : _google,
            loading: _googleBusy,
          ),
          if (AppleAuthService.isSupported) ...[
            const SizedBox(height: 10),
            CnAppleButton(
              onPressed: anyBusy ? null : _apple,
              loading: _appleBusy,
            ),
          ],
          const CnOrDivider(vertical: 20),
          CnTextField(
            label: 'Email address',
            controller: _email,
            hint: 'name@example.com',
            style: CnFieldStyle.pill,
            height: 56,
            horizontalPadding: 20,
            leadingIcon: Symbols.mail,
            focusFill: CnColors.surfaceContainerLow,
            labelInset: 8,
            labelStyle: CnText.labelMd.copyWith(color: CnColors.onSurface),
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email],
            errorText: _emailError,
            errorRing: wrongCredentials,
            onChanged: (_) => _edited(),
          ),
          const SizedBox(height: CnSpace.md),
          CnTextField(
            label: 'Password',
            controller: _password,
            hint: 'Enter your password',
            style: CnFieldStyle.pill,
            height: 56,
            horizontalPadding: 20,
            leadingIcon: Symbols.lock,
            focusFill: CnColors.surfaceContainerLow,
            labelInset: 8,
            labelStyle: CnText.labelMd.copyWith(color: CnColors.onSurface),
            password: true,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.password],
            errorText: _passwordError ??
                (wrongCredentials
                    ? 'Incorrect email or password. Please try again. '
                        'If you signed up with Google, use Continue with Google.'
                    : null),
            onChanged: (_) => _edited(),
            onSubmitted: (_) => anyBusy ? null : _submit(),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: CnInlineLink(
              label: 'Forgot password?',
              style: CnText.labelMd,
              onTap: () => context.push(
                '/auth/forgot-password',
                extra: _email.text.trim(),
              ),
            ),
          ),
          if (info != null && notice == null) ...[
            CnBanner.success(info),
            const SizedBox(height: CnSpace.sm),
          ],
          if (notice != null) ...[
            CnBanner.error(notice),
            const SizedBox(height: CnSpace.sm),
          ],
          CnButton.cta(
            label: 'Log in',
            loading: busy,
            onPressed: anyBusy ? null : _submit,
            textStyle: CnText.labelLg,
          ),
          if (_biometricReady) ...[
            const SizedBox(height: CnSpace.sm),
            CnButton.outlined(
              label: 'Log in with biometrics',
              leading: _biometricIcon,
              height: 52,
              onPressed: anyBusy ? null : _biometric,
            ),
          ],
          const SizedBox(height: CnSpace.md),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Do not have an account?',
                style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
              ),
              const SizedBox(width: 6),
              CnInlineLink(
                label: 'Create account',
                onTap: () => context.go('/auth/register'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
