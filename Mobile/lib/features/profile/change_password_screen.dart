import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/api/api_exception.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/utils/password_rules.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_banner.dart';
import '../../ui/widgets/cn_button.dart';
import '../../ui/widgets/cn_code_input.dart';
import '../../ui/widgets/cn_password_widgets.dart';
import '../../ui/widgets/cn_text_field.dart';
import 'account_kit.dart';

/// Stitch flow 8A: Change password.
///
/// Stitch drew one form (current, new, retype). The server also wants an
/// emailed 6-digit code before it accepts the change, so there is a second
/// step: type the code. When it succeeds the server signs the account out
/// everywhere, so this device signs out and sends the person to log in.
class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  ConsumerState<ChangePasswordScreen> createState() =>
      _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  final _code = TextEditingController();

  bool _codeStep = false;
  bool _busy = false;
  String? _problem;
  bool _codeWrong = false;
  String? _notice;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    _code.dispose();
    super.dispose();
  }

  String _email() {
    final a = ref.read(authProvider);
    return a is AuthAuthenticated ? a.user.email : 'your email';
  }

  bool get _formReady =>
      _current.text.isNotEmpty &&
      PasswordRules.isValid(_new.text) &&
      _confirm.text == _new.text;

  Future<void> _sendCode({bool resend = false}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _problem = null;
      _notice = null;
    });
    try {
      await ref
          .read(authProvider.notifier)
          .requestPasswordChangeCode(_current.text);
      if (!mounted) return;
      setState(() {
        _codeStep = true;
        if (resend) _notice = 'We sent you a new code.';
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _problem = e.message);
    } catch (_) {
      if (mounted) {
        setState(
            () => _problem = "We couldn't reach ChopNow. Please try again.");
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmCode() async {
    if (_busy || _code.text.length != 6) return;
    setState(() {
      _busy = true;
      _problem = null;
      _codeWrong = false;
    });
    try {
      // Show the notice first: signing out sends the person to the login screen.
      ref.read(loginNoticeProvider.notifier).state =
          'Password updated. Log in with your new password.';
      await ref
          .read(authProvider.notifier)
          .changePassword(code: _code.text, newPassword: _new.text);
    } on ApiException catch (e) {
      ref.read(loginNoticeProvider.notifier).state = null;
      if (mounted) {
        setState(() {
          _problem = e.message;
          _codeWrong = true;
        });
      }
    } catch (_) {
      ref.read(loginNoticeProvider.notifier).state = null;
      if (mounted) {
        setState(
            () => _problem = "We couldn't reach ChopNow. Please try again.");
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          AccountTopBar(
            title: 'Change Password',
            fallback: '/profile/settings',
            onBackOverride: _codeStep
                ? () => setState(() {
                      _codeStep = false;
                      _code.clear();
                      _problem = null;
                      _codeWrong = false;
                    })
                : null,
          ),
          Expanded(
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(
                  CnSpace.margin, CnSpace.lg, CnSpace.margin, CnSpace.xl),
              children: _codeStep ? _codeBody() : _formBody(),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _formBody() {
    final pw = _new.text;
    final score = PasswordRules.strength(pw);
    return [
      Text('CHANGE PASSWORD',
          style:
              CnText.displayMd.copyWith(color: CnColors.primary, height: 1.2)),
      const SizedBox(height: CnSpace.sm),
      Text(
        'Create a new strong password for your ChopNow account. For your '
        'security, please enter your current password to confirm the change.',
        style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
      ),
      const SizedBox(height: CnSpace.lg),
      CnTextField(
        label: 'Current password',
        controller: _current,
        hint: 'Your current password',
        style: CnFieldStyle.pill,
        height: 56,
        horizontalPadding: 16,
        leadingIcon: Symbols.lock,
        password: true,
        textInputAction: TextInputAction.next,
        autofillHints: const [AutofillHints.password],
        onChanged: (_) => setState(() => _problem = null),
      ),
      const SizedBox(height: CnSpace.md),
      CnTextField(
        label: 'New password',
        controller: _new,
        hint: 'Enter new password',
        style: CnFieldStyle.pill,
        height: 56,
        horizontalPadding: 16,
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
        hint: PasswordRules.strengthLabel(pw),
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
            CnRuleRow(
                text: '8 or more characters', met: PasswordRules.hasLength(pw)),
            const SizedBox(height: CnSpace.sm),
            CnRuleRow(text: 'A number', met: PasswordRules.hasNumber(pw)),
            const SizedBox(height: CnSpace.sm),
            CnRuleRow(
                text: 'An uppercase letter', met: PasswordRules.hasUpper(pw)),
            const SizedBox(height: CnSpace.sm),
            CnRuleRow(
                text: 'A lowercase letter', met: PasswordRules.hasLower(pw)),
          ],
        ),
      ),
      const SizedBox(height: CnSpace.md),
      CnTextField(
        label: 'Retype new password',
        controller: _confirm,
        hint: 'Retype new password',
        style: CnFieldStyle.pill,
        height: 56,
        horizontalPadding: 16,
        leadingIcon: Symbols.lock_reset,
        password: true,
        textInputAction: TextInputAction.done,
        autofillHints: const [AutofillHints.newPassword],
        onChanged: (_) => setState(() => _problem = null),
        onSubmitted: (_) => _formReady ? _sendCode() : null,
      ),
      if (_confirm.text.isNotEmpty && _confirm.text != pw)
        Padding(
          padding: const EdgeInsets.only(left: 8, top: 6),
          child: Text("The two passwords don't match.",
              style: CnText.labelSm.copyWith(
                  color: CnColors.error, fontWeight: FontWeight.w500)),
        ),
      if (_problem != null) ...[
        const SizedBox(height: CnSpace.md),
        CnBanner.error(_problem!),
      ],
      const SizedBox(height: CnSpace.lg),
      CnButton.cta(
        label: 'Update password',
        loading: _busy,
        onPressed: (_busy || !_formReady) ? null : _sendCode,
        textStyle: CnText.labelLg,
      ),
      const SizedBox(height: CnSpace.md),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Symbols.shield,
              size: 16, color: CnColors.onSurfaceVariant),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              "Next, we'll email you a 6-digit code to confirm it's you.",
              textAlign: TextAlign.center,
              style: CnText.labelMd.copyWith(
                  color: CnColors.onSurfaceVariant,
                  fontWeight: FontWeight.w400),
            ),
          ),
        ],
      ),
    ];
  }

  List<Widget> _codeBody() {
    return [
      Text('CHECK YOUR EMAIL',
          style:
              CnText.displayMd.copyWith(color: CnColors.primary, height: 1.2)),
      const SizedBox(height: CnSpace.sm),
      Text.rich(
        TextSpan(
          style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
          children: [
            const TextSpan(text: 'We sent a 6-digit code to '),
            TextSpan(
              text: _email(),
              style: CnText.bodySemibold.copyWith(color: CnColors.primary),
            ),
            const TextSpan(
                text: '. Enter it below to finish changing your password.'),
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
          } else {
            setState(() {});
          }
        },
        onCompleted: (_) => _confirmCode(),
      ),
      if (_problem != null) ...[
        const SizedBox(height: CnSpace.md),
        CnBanner.error(_problem!),
      ],
      const SizedBox(height: CnSpace.lg),
      CnButton.cta(
        label: 'Confirm and update',
        loading: _busy,
        onPressed: (_busy || _code.text.length != 6) ? null : _confirmCode,
        textStyle: CnText.labelLg,
      ),
      const SizedBox(height: CnSpace.sm),
      Center(
        child: CnButton.text(
          label: 'Send a new code',
          onPressed: _busy ? null : () => _sendCode(resend: true),
        ),
      ),
      const SizedBox(height: CnSpace.sm),
      Text(
        'When your password changes, ChopNow signs you out on every device. '
        'You will log in again with the new password.',
        textAlign: TextAlign.center,
        style: CnText.labelMd.copyWith(
            color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400),
      ),
    ];
  }
}

/// Where the change-password flow was opened from, for the Back arrow.
void openChangePassword(BuildContext context) =>
    context.push('/profile/password');
