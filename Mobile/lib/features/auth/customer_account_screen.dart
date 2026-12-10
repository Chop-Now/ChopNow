import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/providers/auth_provider.dart';
import '../../core/services/apple_auth_service.dart';
import '../../core/services/google_auth_service.dart';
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

class _CustomerAccountScreenState extends ConsumerState<CustomerAccountScreen> {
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
      ..onTap = () => context.push('/legal/terms');
    _privacyTap = TapGestureRecognizer()
      ..onTap = () => context.push('/legal/privacy');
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
    if (!isValidEmail(_email.text)) {
      return 'Enter a valid email, like name@example.com.';
    }
    return null;
  }

  String? get _passwordError =>
      _submitted ? PasswordRules.problem(_password.text) : null;
  String? get _confirmError => _submitted && _confirm.text != _password.text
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
    } catch (e) {
      if (mounted) {
        setState(() => _socialError = e is GoogleSignInProblem
            ? e.message
            : 'Google sign-up failed. Please try again.');
      }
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
        setState(
            () => _socialError = 'Apple sign-up failed. Please try again.');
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
    final serverError =
        _socialError ?? (auth is AuthError ? auth.message : null);

    ref.listen<AuthState>(authProvider, (_, next) {
      if (next is AuthAuthenticated) _onSignedIn(next);
    });

    final termsError = _submitted && !_agreed;

    return CnFormPage(
      onBack: () =>
          context.canPop() ? context.pop() : context.go('/auth/register'),
      eyebrow: _isRider ? 'Rider' : 'Customer',
      headline: _isRider ? 'Join as a\nrider.' : 'Create your\naccount.',
      headlineSize: 42,
      topGap: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: CnTextField(
                  label: 'First name',
                  controller: _first,
                  hint: 'Keza',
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
                  hint: 'Uwase',
                  autofillHints: const [AutofillHints.familyName],
                  textInputAction: TextInputAction.next,
                  capitalization: TextCapitalization.words,
                  errorText: _lastError,
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          CnTextField(
            label: 'Email address',
            controller: _email,
            hint: 'you@example.com',
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email],
            errorText: _emailError,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 22),
          CnTextField(
            label: 'Password',
            controller: _password,
            hint: 'Min. 8 characters',
            password: true,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.newPassword],
            errorText: _passwordError,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          CnRuleGrid(
            hasLength: PasswordRules.hasLength(_password.text),
            hasNumber: PasswordRules.hasNumber(_password.text),
            hasUpper: PasswordRules.hasUpper(_password.text),
            hasLower: PasswordRules.hasLower(_password.text),
          ),
          const SizedBox(height: 22),
          CnTextField(
            label: 'Confirm password',
            controller: _confirm,
            hint: 'Type it again',
            password: true,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.newPassword],
            errorText: _confirmError,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 22),
          const _CountryField(),
          const SizedBox(height: 12),

          // Terms
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              CnCheckBox(
                checked: _agreed,
                onChanged: (v) => setState(() => _agreed = v),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    style: CnText.bodyMd.copyWith(
                      color: CnColors.onSurface,
                      height: 1.4,
                    ),
                    children: [
                      const TextSpan(text: 'I agree to the '),
                      TextSpan(
                        text: 'Terms of Service',
                        recognizer: _termsTap,
                        style: CnText.bodyMd.copyWith(
                          color: CnColors.primary,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                      const TextSpan(text: ' and '),
                      TextSpan(
                        text: 'Privacy Policy',
                        recognizer: _privacyTap,
                        style: CnText.bodyMd.copyWith(
                          color: CnColors.primary,
                          decoration: TextDecoration.underline,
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
                style: CnText.labelMd.copyWith(color: CnColors.error),
              ),
            ),
          if (serverError != null) ...[
            const SizedBox(height: 12),
            CnBanner.error(serverError),
          ],
          const SizedBox(height: 14),
          CnButton.dark(
            label: 'Create account',
            loading: busy,
            onPressed: busy ? null : _submit,
          ),
          const SizedBox(height: 12),

          // Social sign-up (new accounts through Google or Apple)
          Row(
            children: [
              Expanded(
                child: CnGoogleButton(
                  label: 'Google',
                  onPressed:
                      (_googleBusy || _appleBusy || busy) ? null : _google,
                  loading: _googleBusy,
                ),
              ),
              if (AppleAuthService.isSupported) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: CnAppleButton(
                    label: 'Apple',
                    onPressed:
                        (_googleBusy || _appleBusy || busy) ? null : _apple,
                    loading: _appleBusy,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Already have an account?',
                style: CnText.bodyLg.copyWith(color: CnColors.primary),
              ),
              const SizedBox(width: 6),
              CnInlineLink(
                label: 'Log in',
                style: CnText.bodyLg.copyWith(
                  fontWeight: FontWeight.w700,
                  decoration: TextDecoration.underline,
                ),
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
          style: CnText.bodySemibold.copyWith(color: CnColors.primary),
        ),
        const SizedBox(height: 8),
        Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: CnColors.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(CnRadius.md),
            border: Border.all(color: CnColors.outlineVariant),
          ),
          child: Row(
            children: [
              Text(
                'Rwanda',
                style: CnText.bodyLg.copyWith(color: CnColors.onSurface),
              ),
              const Spacer(),
              const Icon(
                Symbols.expand_more,
                size: 22,
                color: CnColors.primaryContainer,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
