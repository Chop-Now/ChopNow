import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_endpoints.dart';
import '../../core/api/api_exception.dart';
import '../../core/utils/password_rules.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_banner.dart';
import '../../ui/widgets/cn_button.dart';
import '../../ui/widgets/cn_code_input.dart';
import '../../ui/widgets/cn_form_page.dart';
import '../../ui/widgets/cn_password_widgets.dart';
import '../../ui/widgets/cn_text_field.dart';

/// Reset password in three steps (Stitch: "Forgot Password" steps 1-3, then
/// "Password Reset" success):
///
///  1. email -> the server emails a 6-digit code
///  2. the code, checked on the server before moving on
///  3. a new password, then back to log in
///
/// The server never says whether an email has an account, so step 1 always
/// moves on; a wrong address simply never receives a code.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key, this.initialEmail = ''});

  /// Filled in when the person typed their email on the login screen first.
  final String initialEmail;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  static const int _resendSeconds = 45;

  final _email = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  int _step = 0; // 0 email, 1 code, 2 new password
  bool _done = false;
  bool _busy = false;
  bool _emailTouched = false;
  bool _codeWrong = false;
  String? _problem;
  String? _notice;

  Timer? _timer;
  int _cooldown = 0;

  @override
  void initState() {
    super.initState();
    _email.text = widget.initialEmail;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _email.dispose();
    _code.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  // ── Helpers ──
  String get _emailValue => _email.text.trim();
  bool get _emailOk => isValidEmail(_emailValue);

  String _messageFor(Object e) {
    if (e is DioException) return ApiException.fromDioError(e).message;
    return 'Something went wrong. Please check your connection and try again.';
  }

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _cooldown = _resendSeconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _cooldown--);
      if (_cooldown <= 0) t.cancel();
    });
  }

  void _goTo(int step) {
    setState(() {
      _step = step;
      _problem = null;
      _codeWrong = false;
    });
  }

  void _back() {
    if (_done) {
      context.go('/auth/login');
    } else if (_step > 0) {
      _goTo(_step - 1);
    } else {
      context.canPop() ? context.pop() : context.go('/auth/login');
    }
  }

  // ── Step 1: send the code ──
  Future<void> _sendCode({bool resend = false}) async {
    if (_busy) return;
    setState(() {
      _emailTouched = true;
      _problem = null;
      _notice = null;
    });
    if (!_emailOk) return;
    HapticFeedback.mediumImpact();
    setState(() => _busy = true);
    try {
      await ApiClient.instance
          .post(AppEndpoints.forgotPassword, data: {'email': _emailValue});
      if (!mounted) return;
      _code.clear();
      setState(() {
        _step = 1;
        _codeWrong = false;
        _notice = resend
            ? 'A new code is on its way. Check your inbox.'
            : 'Code sent! Check your inbox for your 6-digit code.';
      });
      _startCooldown();
    } catch (e) {
      if (mounted) setState(() => _problem = _messageFor(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ── Step 2: check the code ──
  Future<void> _verifyCode() async {
    if (_busy) return;
    final code = _code.text.trim();
    if (code.length != 6) {
      setState(() {
        _codeWrong = true;
        _problem = 'Please enter the 6-digit code.';
        _notice = null;
      });
      return;
    }
    HapticFeedback.mediumImpact();
    setState(() {
      _busy = true;
      _problem = null;
      _codeWrong = false;
    });
    try {
      await ApiClient.instance.post(
        AppEndpoints.verifyResetOtp,
        data: {'email': _emailValue, 'otp': code},
      );
      if (!mounted) return;
      setState(() {
        _step = 2;
        _notice = null;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _codeWrong = true;
          _problem = _messageFor(e);
          _notice = null;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ── Step 3: save the new password ──
  String? get _confirmProblem =>
      _confirm.text.isNotEmpty && _confirm.text != _password.text
          ? 'Passwords do not match yet'
          : null;

  Future<void> _updatePassword() async {
    if (_busy) return;
    final problem = PasswordRules.problem(_password.text);
    if (problem != null) {
      setState(() => _problem = problem);
      return;
    }
    if (_confirm.text != _password.text) {
      setState(() => _problem = 'The passwords do not match.');
      return;
    }
    HapticFeedback.mediumImpact();
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      await ApiClient.instance.post(AppEndpoints.resetPassword, data: {
        'email': _emailValue,
        'otp': _code.text.trim(),
        'newPassword': _password.text,
      });
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      setState(() => _done = true);
    } catch (e) {
      if (mounted) setState(() => _problem = _messageFor(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_done) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) context.go('/auth/login');
        },
        child: const _ResetDoneView(),
      );
    }

    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: CnFormPage(
        onBack: _back,
        topGap: 12,
        // A key per step so each step starts with fresh field state. No
        // cross-fade: it would leave the previous step's text field in the
        // tree for a moment, and a field mid-fade can still take focus.
        child: KeyedSubtree(
          key: ValueKey(_step),
          child: switch (_step) {
            0 => _emailStep(),
            1 => _codeStep(),
            _ => _passwordStep(),
          },
        ),
      ),
    );
  }

  // ── Step views ──
  Widget _emailStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Segments(filled: 1),
        const SizedBox(height: CnSpace.lg),
        Text(
          'Reset your password',
          style: CnText.displayMd.copyWith(color: CnColors.primary),
        ),
        const SizedBox(height: CnSpace.sm),
        Text(
          'Enter the email linked to your account and we will send a code.',
          style: CnText.bodyLg.copyWith(color: CnColors.onSurface),
        ),
        const SizedBox(height: CnSpace.xl),
        CnTextField(
          label: 'Email address',
          controller: _email,
          hint: 'name@example.com',
          style: CnFieldStyle.pill,
          height: 56,
          horizontalPadding: 16,
          labelInset: 4,
          leadingIcon: Symbols.mail,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.email],
          showValidTick: _emailOk,
          errorText: _emailTouched && !_emailOk
              ? 'Please enter a valid email address.'
              : null,
          onChanged: (_) => setState(() {
            _problem = null;
          }),
          onSubmitted: (_) => _sendCode(),
        ),
        if (_problem != null) ...[
          const SizedBox(height: CnSpace.md),
          CnBanner.error(_problem!),
        ],
        const SizedBox(height: CnSpace.lg),
        CnButton.cta(
          label: 'Send code',
          trailing: Symbols.arrow_forward,
          loading: _busy,
          onPressed: _busy ? null : _sendCode,
          textStyle: CnText.labelLg,
        ),
        const SizedBox(height: CnSpace.lg),
        Center(
          child: CnInlineLink(
            label: 'Back to log in',
            style: CnText.labelLg,
            onTap: () => context.go('/auth/login'),
          ),
        ),
      ],
    );
  }

  Widget _codeStep() {
    final canResend = _cooldown <= 0 && !_busy;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Segments(filled: 2),
        const SizedBox(height: CnSpace.lg),
        Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: CnColors.secondaryContainer.withValues(alpha: 0.4),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Symbols.mark_email_read,
                size: 24,
                fill: 1,
                color: CnColors.primary,
              ),
            ),
            const SizedBox(width: CnSpace.sm),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: CnColors.surfaceContainer,
                borderRadius: BorderRadius.circular(CnRadius.full),
              ),
              child: Text(
                'Step 2 of 3',
                style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant),
              ),
            ),
          ],
        ),
        const SizedBox(height: CnSpace.md),
        Text(
          'Enter the code',
          style: CnText.displayMd.copyWith(color: CnColors.primary),
        ),
        const SizedBox(height: CnSpace.sm),
        Text.rich(
          TextSpan(
            style: CnText.bodyLg.copyWith(color: CnColors.onSurface),
            children: [
              const TextSpan(text: 'We sent a 6-digit code to '),
              TextSpan(
                text: _emailValue,
                style: CnText.bodyLg.copyWith(
                  color: CnColors.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const TextSpan(text: '.'),
            ],
          ),
        ),
        if (_notice != null) ...[
          const SizedBox(height: CnSpace.md),
          CnBanner.success(_notice!),
        ],
        const SizedBox(height: CnSpace.lg),
        CnCodeInput(
          controller: _code,
          hasError: _codeWrong,
          onChanged: (_) {
            if (_codeWrong || _problem != null) {
              setState(() {
                _codeWrong = false;
                _problem = null;
              });
            }
          },
          onCompleted: (_) => _verifyCode(),
        ),
        if (_problem != null) ...[
          const SizedBox(height: CnSpace.sm),
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(
                    Symbols.error,
                    size: 16,
                    fill: 1,
                    color: CnColors.orange,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _problem!,
                    style: CnText.labelMd.copyWith(color: CnColors.orange),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: CnSpace.lg),
        CnButton.cta(
          label: 'Verify code',
          loading: _busy,
          onPressed: _busy ? null : _verifyCode,
          textStyle: CnText.labelLg,
        ),
        const SizedBox(height: CnSpace.md),
        Center(
          child: canResend
              ? CnInlineLink(
                  label: 'Resend code',
                  onTap: () => _sendCode(resend: true),
                )
              : Text.rich(
                  TextSpan(
                    style: CnText.bodyMd
                        .copyWith(color: CnColors.onSurfaceVariant),
                    children: [
                      const TextSpan(text: 'Resend code in '),
                      TextSpan(
                        text: '0:${_cooldown.toString().padLeft(2, '0')}',
                        style: CnText.bodySemibold
                            .copyWith(color: CnColors.primary),
                      ),
                    ],
                  ),
                ),
        ),
        Center(
          child: CnInlineLink(
            label: 'Change email',
            onTap: () => _goTo(0),
          ),
        ),
      ],
    );
  }

  Widget _passwordStep() {
    final pw = _password.text;
    final okLength = PasswordRules.hasLength(pw);
    final okNumber = PasswordRules.hasNumber(pw);
    final okUpper = PasswordRules.hasUpper(pw);
    final okLower = PasswordRules.hasLower(pw);

    // Three bars. Nothing counts until the password is long enough, then one
    // bar each for: long enough, a number, both upper and lower case letters.
    final score = !okLength
        ? 0
        : 1 + (okNumber ? 1 : 0) + (okUpper && okLower ? 1 : 0);
    final label = switch (score) {
      3 => 'Strong',
      2 => 'Good',
      1 => 'Weak',
      _ => 'Too short',
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'STEP 3 OF 3',
              style: CnText.labelSm.copyWith(
                color: CnColors.primary,
                letterSpacing: 0.05 * 11,
              ),
            ),
            Text(
              'Almost there',
              style: CnText.labelSm.copyWith(
                color: CnColors.onSurfaceVariant,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
        const SizedBox(height: CnSpace.xs),
        const _Segments(filled: 3, bottomGap: 0),
        const SizedBox(height: CnSpace.lg),
        Text(
          'Create a new password',
          style: CnText.displayMd.copyWith(
            color: CnColors.primary,
            height: 1.2,
          ),
        ),
        const SizedBox(height: CnSpace.sm),
        Text(
          'Choose a strong password to keep your ChopNow account safe.',
          style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
        ),
        const SizedBox(height: CnSpace.lg),
        CnTextField(
          label: 'New password',
          controller: _password,
          hint: 'Enter new password',
          style: CnFieldStyle.pill,
          height: 56,
          horizontalPadding: 16,
          labelInset: 0,
          leadingIcon: Symbols.lock,
          password: true,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.newPassword],
          onChanged: (_) => setState(() => _problem = null),
        ),
        const SizedBox(height: CnSpace.sm + 4),
        CnStrengthMeter(
          score: score,
          segments: 3,
          gap: CnSpace.xs,
          label: 'Password strength',
          hint: label,
          labelColor: CnColors.onSurfaceVariant,
          fillColor: CnColors.primaryContainer,
          captionFirst: true,
        ),
        const SizedBox(height: CnSpace.sm + 4),
        Container(
          padding: const EdgeInsets.all(CnSpace.md),
          decoration: BoxDecoration(
            color: CnColors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(CnRadius.base),
          ),
          child: Column(
            children: [
              CnRuleRow(text: '8 or more characters', met: okLength),
              const SizedBox(height: CnSpace.sm),
              CnRuleRow(text: 'A number', met: okNumber),
              const SizedBox(height: CnSpace.sm),
              CnRuleRow(text: 'An uppercase letter', met: okUpper),
              const SizedBox(height: CnSpace.sm),
              CnRuleRow(text: 'A lowercase letter', met: okLower),
            ],
          ),
        ),
        const SizedBox(height: CnSpace.lg),
        CnTextField(
          label: 'Confirm new password',
          controller: _confirm,
          hint: 'Re-enter new password',
          style: CnFieldStyle.pill,
          height: 56,
          horizontalPadding: 16,
          labelInset: 0,
          leadingIcon: Symbols.lock_reset,
          password: true,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.newPassword],
          onChanged: (_) => setState(() => _problem = null),
          onSubmitted: (_) => _updatePassword(),
        ),
        if (_confirmProblem != null)
          Padding(
            padding: const EdgeInsets.only(left: 8, top: 6),
            child: Text(
              _confirmProblem!,
              style: CnText.labelSm.copyWith(
                color: CnColors.error,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        if (_problem != null) ...[
          const SizedBox(height: CnSpace.md),
          CnBanner.error(_problem!),
        ],
        const SizedBox(height: CnSpace.lg),
        // Faded and inactive until the password meets every rule and both
        // entries match (the design's disabled state); the checklist above
        // says what is still missing.
        CnButton.cta(
          label: 'Update password',
          loading: _busy,
          onPressed: (_busy ||
                  !PasswordRules.isValid(pw) ||
                  _confirm.text != pw)
              ? null
              : _updatePassword,
          textStyle: CnText.labelLg,
        ),
      ],
    );
  }
}

/// The three progress bars at the top of each reset step.
class _Segments extends StatelessWidget {
  const _Segments({required this.filled, this.bottomGap = 0});

  final int filled;
  final double bottomGap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Step $filled of 3',
      child: ExcludeSemantics(
        child: Padding(
          padding: EdgeInsets.only(bottom: bottomGap),
          child: Row(
            children: [
              for (var i = 0; i < 3; i++) ...[
                if (i > 0) const SizedBox(width: CnSpace.sm),
                Expanded(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    height: 6,
                    decoration: BoxDecoration(
                      color: i < filled
                          ? CnColors.primary
                          : CnColors.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(CnRadius.full),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// "Password reset" (Stitch: "Password Reset Success").
class _ResetDoneView extends StatelessWidget {
  const _ResetDoneView();

  @override
  Widget build(BuildContext context) {
    void toLogin() => context.go('/auth/login');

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
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: CnSpace.margin),
            child: Center(
              child: SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 384),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ExcludeSemantics(
                        child: Container(
                          width: 112,
                          height: 112,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: CnColors.primaryFixed.withValues(alpha: 0.4),
                            shape: BoxShape.circle,
                          ),
                          child: Container(
                            width: 80,
                            height: 80,
                            decoration: const BoxDecoration(
                              color: CnColors.primary,
                              shape: BoxShape.circle,
                              boxShadow: CnShadow.md,
                            ),
                            child: const Icon(
                              Symbols.check,
                              size: 44,
                              weight: 700,
                              fill: 1,
                              color: CnColors.secondaryContainer,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: CnSpace.lg),
                      Text(
                        'Password reset',
                        textAlign: TextAlign.center,
                        style: CnText.displayMd.copyWith(
                          color: CnColors.primary,
                        ),
                      ),
                      const SizedBox(height: CnSpace.sm),
                      Text(
                        'You can now log in with your new password.',
                        textAlign: TextAlign.center,
                        style: CnText.bodyLg.copyWith(color: CnColors.onSurface),
                      ),
                      const SizedBox(height: CnSpace.xl),
                      CnButton.cta(
                        label: 'Back to log in',
                        onPressed: toLogin,
                        textStyle: CnText.labelLg,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
