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
import '../../ui/widgets/cn_logo.dart';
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
        tone: CnHeaderTone.yellow,
        bodyColor: CnColors.surface,
        eyebrow: 'Happens to everyone',
        headline: 'Reset your\npassword.',
        topGap: 22,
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
    return _StepCard(
      label: 'Step 1 of 3',
      children: [
        CnTextField(
          label: 'Email',
          controller: _email,
          hint: 'you@example.com',
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.email],
          errorText: _emailTouched && !_emailOk
              ? 'Please enter a valid email address.'
              : null,
          onChanged: (_) => setState(() {
            _problem = null;
          }),
          onSubmitted: (_) => _sendCode(),
        ),
        if (_problem != null) ...[
          const SizedBox(height: 12),
          CnBanner.error(_problem!),
        ],
        const SizedBox(height: 14),
        CnButton.dark(
          label: 'Send code',
          loading: _busy,
          onPressed: _busy ? null : _sendCode,
        ),
        const SizedBox(height: 4),
        Center(
          child: CnInlineLink(
            label: 'Back to log in',
            style: CnText.bodySemibold.copyWith(
              decoration: TextDecoration.underline,
            ),
            onTap: () => context.go('/auth/login'),
          ),
        ),
      ],
    );
  }

  Widget _codeStep() {
    final canResend = _cooldown <= 0 && !_busy;
    return _StepCard(
      label: 'Step 2 of 3 · Enter the code',
      children: [
        Text.rich(
          TextSpan(
            style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
            children: [
              const TextSpan(text: 'We sent a 6-digit code to '),
              TextSpan(
                text: _emailValue,
                style: CnText.bodySemibold.copyWith(color: CnColors.primary),
              ),
              const TextSpan(text: '.'),
            ],
          ),
        ),
        if (_notice != null) ...[
          const SizedBox(height: 12),
          CnBanner.success(_notice!),
        ],
        const SizedBox(height: 14),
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
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 2),
                child: Icon(
                  Symbols.error,
                  size: 16,
                  fill: 1,
                  color: CnColors.error,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _problem!,
                  style: CnText.labelMd.copyWith(color: CnColors.error),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: canResend
                  ? Align(
                      alignment: Alignment.centerLeft,
                      child: CnInlineLink(
                        label: 'Resend code',
                        style: CnText.labelMd.copyWith(
                          fontWeight: FontWeight.w700,
                          decoration: TextDecoration.underline,
                        ),
                        onTap: () => _sendCode(resend: true),
                      ),
                    )
                  : Text.rich(
                      TextSpan(
                        style: CnText.labelMd.copyWith(
                          color: CnColors.onSurfaceVariant,
                          fontWeight: FontWeight.w400,
                        ),
                        children: [
                          const TextSpan(text: 'Resend code in '),
                          TextSpan(
                            text: '0:${_cooldown.toString().padLeft(2, '0')}',
                            style: CnText.labelMd
                                .copyWith(color: CnColors.primary),
                          ),
                        ],
                      ),
                    ),
            ),
            CnInlineLink(
              label: 'Change email',
              style: CnText.labelMd.copyWith(
                fontWeight: FontWeight.w700,
                decoration: TextDecoration.underline,
              ),
              onTap: () => _goTo(0),
            ),
          ],
        ),
        const SizedBox(height: 6),
        CnButton.dark(
          label: 'Verify code',
          loading: _busy,
          onPressed: _busy ? null : _verifyCode,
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

    // Four bars, one per rule met (nothing counts until it is long enough).
    final score = !okLength
        ? 0
        : 1 + (okNumber ? 1 : 0) + (okUpper ? 1 : 0) + (okLower ? 1 : 0);

    return _StepCard(
      label: 'Step 3 of 3 · Create a new password',
      children: [
        CnTextField(
          label: 'New password',
          controller: _password,
          password: true,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.newPassword],
          onChanged: (_) => setState(() => _problem = null),
        ),
        const SizedBox(height: 10),
        CnStrengthMeter(
          score: score,
          segments: 4,
          gap: 6,
          label: '',
        ),
        const SizedBox(height: 10),
        CnRuleGrid(
          hasLength: okLength,
          hasNumber: okNumber,
          hasUpper: okUpper,
          hasLower: okLower,
        ),
        const SizedBox(height: 18),
        CnTextField(
          label: 'Confirm new password',
          controller: _confirm,
          password: true,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.newPassword],
          onChanged: (_) => setState(() => _problem = null),
          onSubmitted: (_) => _updatePassword(),
        ),
        if (_confirmProblem != null)
          Padding(
            padding: const EdgeInsets.only(left: 4, top: 6),
            child: Text(
              _confirmProblem!,
              style: CnText.labelMd.copyWith(color: CnColors.error),
            ),
          ),
        if (_problem != null) ...[
          const SizedBox(height: 12),
          CnBanner.error(_problem!),
        ],
        const SizedBox(height: 14),
        // Faded and inactive until the password meets every rule and both
        // entries match; the checklist above says what is still missing.
        CnButton.cta(
          label: 'Update password',
          trailing: Symbols.arrow_forward,
          loading: _busy,
          onPressed: (_busy ||
                  !PasswordRules.isValid(pw) ||
                  _confirm.text != pw)
              ? null
              : _updatePassword,
        ),
      ],
    );
  }
}

/// White card holding one reset step, with its mono "STEP n OF 3" line.
class _StepCard extends StatelessWidget {
  const _StepCard({required this.label, required this.children});

  final String label;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: CnColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(CnRadius.lg),
        border: Border.all(color: CnColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              label.toUpperCase(),
              style: CnText.monoCustom(
                size: 11,
                line: 16,
                tracking: 0.2,
                color: CnColors.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }
}

/// "Password reset" (design B8 success): a Now Yellow moment, then back to
/// log in.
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
        systemNavigationBarColor: CnColors.secondaryContainer,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: CnColors.secondaryContainer,
        body: SafeArea(
          child: CustomScrollView(
            physics: const ClampingScrollPhysics(),
            slivers: [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Center(
                        child: CnLogoLockup(
                          fontSize: 23,
                          markColor: CnColors.primaryContainer,
                          textColor: CnColors.primaryContainer,
                        ),
                      ),
                      const Spacer(flex: 3),
                      Center(
                        child: ExcludeSemantics(
                          child: Container(
                            width: 110,
                            height: 110,
                            decoration: const BoxDecoration(
                              color: CnColors.primaryContainer,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Symbols.check,
                              size: 60,
                              weight: 600,
                              color: CnColors.secondaryContainer,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'DONE',
                        textAlign: TextAlign.center,
                        style: CnText.monoCustom(
                          size: 11,
                          line: 16,
                          tracking: 0.2,
                          color: CnColors.primaryContainer,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'PASSWORD RESET.',
                        textAlign: TextAlign.center,
                        style: CnText.antonCustom(
                          size: 50,
                          line: 50,
                          color: CnColors.primaryContainer,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'You can now log in with your new password.',
                        textAlign: TextAlign.center,
                        style: CnText.custom(
                          size: 17,
                          line: 24,
                          color: CnColors.primaryContainer,
                        ),
                      ),
                      const Spacer(flex: 4),
                      const SizedBox(height: 24),
                      CnButton.dark(label: 'Back to log in', onPressed: toLogin),
                    ],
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
