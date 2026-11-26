import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/providers/auth_provider.dart';
import '../../core/services/apple_auth_service.dart';
import '../../core/services/google_auth_service.dart';
import '../../core/utils/app_links.dart';
import '../../core/utils/password_rules.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_banner.dart';
import '../../ui/widgets/cn_button.dart';
import '../../ui/widgets/cn_form_page.dart';
import '../../ui/widgets/cn_password_widgets.dart';
import '../../ui/widgets/cn_social_button.dart';
import '../../ui/widgets/cn_text_field.dart';
import 'verify_email_screen.dart';

/// Personal account sign-up (Stitch: "Customer Account Creation"), used for
/// customers and for riders (a rider signs up as a person first, then adds
/// the rider role and submits their documents).
class CustomerAccountScreen extends ConsumerStatefulWidget {
  const CustomerAccountScreen({super.key, this.role = 'customer'});

  /// `customer` or `rider`.
  final String role;

  @override
  ConsumerState<CustomerAccountScreen> createState() =>
      _CustomerAccountScreenState();
}

class _CustomerAccountScreenState
    extends ConsumerState<CustomerAccountScreen> {
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  bool _agreed = false;
  bool _submitted = false;
  bool _googleBusy = false;
  bool _appleBusy = false;
  bool _handled = false;
  String? _socialError;

  late final TapGestureRecognizer _termsTap;
  late final TapGestureRecognizer _privacyTap;

  bool get _isRider => widget.role == 'rider';

  @override
  void initState() {
    super.initState();
    _termsTap = TapGestureRecognizer()
      ..onTap = () => AppLinks.open(AppLinks.termsOfService);
    _privacyTap = TapGestureRecognizer()
      ..onTap = () => AppLinks.open(AppLinks.privacyPolicy);
  }

  @override
  void dispose() {
    _termsTap.dispose();
    _privacyTap.dispose();
    _first.dispose();
    _last.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  // ── Validation ──
  String? get _firstError => _submitted && _first.text.trim().length < 2
      ? 'Please enter your first name.'
      : null;
  String? get _lastError => _submitted && _last.text.trim().length < 2
      ? 'Please enter your last name.'
      : null;
  String? get _emailError {
    if (!_submitted) return null;
    if (_email.text.trim().isEmpty) return 'Please enter your email address.';
    if (!isValidEmail(_email.text)) return 'Enter a valid email, like name@example.com.';
    return null;
  }

  String? get _passwordError =>
      _submitted ? PasswordRules.problem(_password.text) : null;
  String? get _confirmError =>
      _submitted && _confirm.text != _password.text
          ? 'The passwords do not match.'
          : null;

  bool get _formValid =>
      _first.text.trim().length >= 2 &&
      _last.text.trim().length >= 2 &&
      isValidEmail(_email.text) &&
      PasswordRules.isValid(_password.text) &&
      _confirm.text == _password.text;

  // ── Actions ──
  Future<void> _submit() async {
    setState(() {
      _submitted = true;
      _socialError = null;
    });
    if (!_formValid || !_agreed) return;
    HapticFeedback.mediumImpact();
    await ref.read(authProvider.notifier).register(
          firstName: _first.text.trim(),
          lastName: _last.text.trim(),
          email: _email.text.trim(),
          password: _password.text,
        );
  }

  Future<void> _google() async {
    HapticFeedback.mediumImpact();
    setState(() {
      _googleBusy = true;
      _socialError = null;
    });
    try {
      final idToken = await GoogleAuthService.signIn();
      if (idToken == null) return; // cancelled
      await ref
          .read(authProvider.notifier)
          .loginWithGoogle(idToken, preferredRole: 'consumer');
    } finally {
      if (mounted) setState(() => _googleBusy = false);
    }
  }

  Future<void> _apple() async {
    HapticFeedback.mediumImpact();
    setState(() {
      _appleBusy = true;
      _socialError = null;
    });
    try {
      final result = await AppleAuthService.signIn();
      if (result == null) return; // cancelled
      await ref.read(authProvider.notifier).loginWithApple(
            identityToken: result.identityToken,
            rawNonce: result.rawNonce,
            firstName: result.firstName,
            lastName: result.lastName,
            preferredRole: 'consumer',
          );
    } catch (_) {
      if (mounted) {
        setState(() => _socialError = 'Apple sign-up failed. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _appleBusy = false);
    }
  }

  Future<void> _onSignedIn(AuthAuthenticated auth) async {
    if (_handled) return;
    _handled = true;
    HapticFeedback.heavyImpact();

    var next = '/home';
    if (_isRider) {
      try {
        await ref.read(authProvider.notifier).addRiderRole();
        next = '/become-rider';
      } catch (_) {
        // The account exists; they can add the rider role from their profile.
        next = '/home';
      }
    }
    if (!mounted) return;

    final verified = auth.user.isEmailVerified;
    if (verified) {
      context.go(next);
    } else {
      context.go(
        '/auth/verify-email',
        extra: VerifyEmailArgs(email: auth.user.email, next: next),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final busy = auth is AuthLoading;
    final serverError = _socialError ?? (auth is AuthError ? auth.message : null);

    ref.listen<AuthState>(authProvider, (_, next) {
      if (next is AuthAuthenticated) _onSignedIn(next);
    });

    final score = PasswordRules.strength(_password.text);
    final termsError = _submitted && !_agreed;

    return CnFormPage(
      onBack: () => context.canPop() ? context.pop() : context.go('/auth/register'),
      topGap: 8,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Heading
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: const BoxDecoration(
                  color: CnColors.secondary,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                _isRider ? 'JOIN AS A RIDER' : 'JOIN THE MOVEMENT',
                style: CnText.labelSm.copyWith(
                  color: CnColors.secondary,
                  letterSpacing: 0.05 * 11,
                ),
              ),
            ],
          ),
          const SizedBox(height: CnSpace.sm),
          Text(
            'Create your account',
            style: CnText.displayMd.copyWith(
              color: CnColors.primary,
              letterSpacing: -0.025 * 28,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _isRider
                ? 'Start with your details. You will add your vehicle and documents next.'
                : 'Join ChopNow to rescue delicious food across Kigali.',
            style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
          ),
          const SizedBox(height: CnSpace.lg),

          // Social sign-up (new accounts through Google or Apple)
          CnGoogleButton(
            height: 52,
            onPressed: (_googleBusy || _appleBusy || busy) ? null : _google,
            loading: _googleBusy,
          ),
          if (AppleAuthService.isSupported) ...[
            const SizedBox(height: 10),
            CnAppleButton(
              height: 52,
              label: 'Sign up with Apple',
              onPressed: (_googleBusy || _appleBusy || busy) ? null : _apple,
              loading: _appleBusy,
            ),
          ],
          const CnOrDivider(),

          // Form
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: CnTextField(
                  label: 'First name',
                  controller: _first,
                  hint: 'e.g. Keza',
                  autofillHints: const [AutofillHints.givenName],
                  textInputAction: TextInputAction.next,
                  capitalization: TextCapitalization.words,
                  errorText: _firstError,
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: CnTextField(
                  label: 'Last name',
                  controller: _last,
                  hint: 'e.g. Kalisa',
                  autofillHints: const [AutofillHints.familyName],
                  textInputAction: TextInputAction.next,
                  capitalization: TextCapitalization.words,
                  errorText: _lastError,
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          CnTextField(
            label: 'Email address',
            controller: _email,
            hint: 'name@example.com',
            leadingIcon: Symbols.mail,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email],
            errorText: _emailError,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 18),
          const _CountryField(),
          const SizedBox(height: 18),
          CnTextField(
            label: 'Password',
            controller: _password,
            leadingIcon: Symbols.lock,
            password: true,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.newPassword],
            errorText: _passwordError,
            onChanged: (_) => setState(() {}),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
            child: CnStrengthMeter(
              score: score,
              label: PasswordRules.strengthLabel(_password.text),
              hint: _password.text.isEmpty ? null : 'Min. 8 characters',
              labelWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 18),
          CnTextField(
            label: 'Confirm password',
            controller: _confirm,
            leadingIcon: Symbols.lock_reset,
            password: true,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.newPassword],
            errorText: _confirmError,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 6),

          // Terms
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              CnCheckBox(
                checked: _agreed,
                onChanged: (v) => setState(() => _agreed = v),
              ),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    style: CnText.bodyMd.copyWith(
                      color: CnColors.onSurface,
                      height: 1.25,
                    ),
                    children: [
                      const TextSpan(text: 'I agree to the '),
                      TextSpan(
                        text: 'Terms of Service',
                        recognizer: _termsTap,
                        style: CnText.bodySemibold.copyWith(
                          color: CnColors.primary,
                          decoration: TextDecoration.underline,
                          decorationColor: CnColors.secondary,
                        ),
                      ),
                      const TextSpan(text: ' and '),
                      TextSpan(
                        text: 'Privacy Policy',
                        recognizer: _privacyTap,
                        style: CnText.bodySemibold.copyWith(
                          color: CnColors.primary,
                          decoration: TextDecoration.underline,
                          decorationColor: CnColors.secondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (termsError)
            Padding(
              padding: const EdgeInsets.only(left: 4, top: 2),
              child: Text(
                'Please agree to the terms to continue.',
                style: CnText.labelMd.copyWith(color: CnColors.orange),
              ),
            ),
          if (serverError != null) ...[
            const SizedBox(height: 12),
            CnBanner.error(serverError),
          ],
          const SizedBox(height: CnSpace.md),
          CnButton.cta(
            label: 'Create account',
            loading: busy,
            onPressed: busy ? null : _submit,
          ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Already have an account?',
                style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
              ),
              const SizedBox(width: 6),
              CnInlineLink(
                label: 'Log in',
                onTap: () => context.go('/auth/login'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Rwanda is the only supported country for now, so this is a fixed display.
class _CountryField extends StatelessWidget {
  const _CountryField();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Country',
          style: CnText.labelMd.copyWith(color: CnColors.primary),
        ),
        const SizedBox(height: 6),
        Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: CnColors.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(CnRadius.base),
            boxShadow: CnShadow.sm,
          ),
          child: Row(
            children: [
              const Text('🇷🇼', style: TextStyle(fontSize: 20, height: 1)),
              const SizedBox(width: 10),
              Text(
                'Rwanda',
                style: CnText.bodyMd.copyWith(color: CnColors.onSurface),
              ),
              const SizedBox(width: 10),
              Text(
                '(+250)',
                style: CnText.labelMd.copyWith(
                  color: CnColors.onSurfaceVariant,
                  fontWeight: FontWeight.w400,
                ),
              ),
              const Spacer(),
              const Icon(Symbols.expand_more, size: 20, color: CnColors.outline),
            ],
          ),
        ),
      ],
    );
  }
}
