import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_endpoints.dart';
import '../../core/api/api_exception.dart';
import '../../core/providers/auth_provider.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_banner.dart';
import '../../ui/widgets/cn_button.dart';
import '../../ui/widgets/cn_form_page.dart';

/// What the verify screen needs: the address the link was sent to, and where
/// to go afterwards.
class VerifyEmailArgs {
  const VerifyEmailArgs({required this.email, this.next = '/home'});

  final String email;
  final String next;
}

/// "Verify your email" (Stitch: "Verify Your Email").
///
/// ChopNow verifies an address with a link sent by email (not a typed code),
/// so this screen tells the person to open that link, lets them resend it,
/// and checks their status when they come back.
class VerifyEmailScreen extends ConsumerStatefulWidget {
  const VerifyEmailScreen({super.key, required this.args});

  final VerifyEmailArgs args;

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen> {
  static const int _cooldownSeconds = 45;

  Timer? _timer;
  int _cooldown = 0;
  bool _resending = false;
  bool _checking = false;
  String? _notice;
  String? _problem;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  bool get _signedIn => ref.read(authProvider) is AuthAuthenticated;

  /// The address to resend to. The route's own copy can be lost when the page
  /// rebuilds after the profile is re-read, so fall back to the signed-in
  /// account's address.
  String get _email {
    if (widget.args.email.trim().isNotEmpty) return widget.args.email.trim();
    final state = ref.read(authProvider);
    return state is AuthAuthenticated ? state.user.email : '';
  }

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _cooldown = _cooldownSeconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _cooldown--);
      if (_cooldown <= 0) t.cancel();
    });
  }

  Future<void> _resend() async {
    if (_resending || _cooldown > 0) return;
    if (_email.isEmpty) {
      setState(() => _problem =
          'We could not find your email address. Please log in again.');
      return;
    }
    setState(() {
      _resending = true;
      _problem = null;
      _notice = null;
    });
    try {
      await ApiClient.instance.post(
        AppEndpoints.resendVerification,
        data: {'email': _email},
      );
      if (!mounted) return;
      setState(() => _notice = 'A new link is on its way. Check your inbox.');
      _startCooldown();
    } on DioException catch (e) {
      if (mounted) {
        setState(() => _problem = ApiException.fromDioError(e).message);
      }
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  Future<void> _checkVerified() async {
    if (!_signedIn) {
      context.go('/auth/login');
      return;
    }
    setState(() {
      _checking = true;
      _problem = null;
      _notice = null;
    });
    await ref.read(authProvider.notifier).refreshProfile();
    if (!mounted) return;
    final state = ref.read(authProvider);
    final verified = state is AuthAuthenticated && state.user.isEmailVerified;
    if (verified) {
      context.go('/auth/email-verified', extra: widget.args.next);
    } else {
      setState(() {
        _checking = false;
        _problem = 'We cannot see your verification yet. Open the link in '
            'your email, then tap this button again.';
      });
    }
  }

  void _skip() => context.go(widget.args.next);

  @override
  Widget build(BuildContext context) {
    final signedIn = ref.watch(authProvider) is AuthAuthenticated;

    return CnFormPage(
      fillBody: true,
      onBack: signedIn ? _skip : () => context.go('/auth/login'),
      eyebrow: 'One last step',
      headline: 'Verify your\nemail.',
      topGap: 28,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(child: _MailBadge()),
          const SizedBox(height: 20),
          Text.rich(
            TextSpan(
              style: CnText.bodyLg.copyWith(color: CnColors.primary),
              children: [
                const TextSpan(text: 'We sent a verification link to\n'),
                TextSpan(
                  text: _email,
                  style: CnText.titleSm.copyWith(color: CnColors.primary),
                ),
              ],
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 14),
          Text(
            'Can not find it? Check your spam folder.',
            textAlign: TextAlign.center,
            style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
          ),
          if (_notice != null) ...[
            const SizedBox(height: 20),
            CnBanner.success(_notice!),
          ],
          if (_problem != null) ...[
            const SizedBox(height: 20),
            CnBanner.info(_problem!),
          ],
          const Spacer(),
          const SizedBox(height: 28),
          CnButton.dark(
            label: signedIn ? 'I have verified my email' : 'Back to log in',
            loading: _checking,
            onPressed: _checking ? null : _checkVerified,
          ),
          const SizedBox(height: 12),
          _cooldown > 0
              ? Container(
                  height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: CnColors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(CnRadius.md),
                    border: Border.all(color: CnColors.outlineVariant),
                  ),
                  child: Text(
                    'Resend link in 0:${_cooldown.toString().padLeft(2, '0')}',
                    style: CnText.labelLg.copyWith(
                      color: CnColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                )
              : CnButton.outlined(
                  label: _resending ? 'Sending...' : 'Resend link now',
                  height: 48,
                  onPressed: _resending ? null : _resend,
                ),
          const SizedBox(height: 4),
          if (signedIn)
            Center(
              child: CnInlineLink(
                label: 'Skip for now',
                style: CnText.bodySemibold.copyWith(
                  decoration: TextDecoration.underline,
                ),
                onTap: _skip,
              ),
            ),
          Center(
            child: CnInlineLink(
              label: 'Back to log in',
              color: CnColors.onSurfaceVariant,
              style: CnText.bodySemibold.copyWith(
                decoration: TextDecoration.underline,
              ),
              onTap: () => context.go('/auth/login'),
            ),
          ),
        ],
      ),
    );
  }
}

/// The yellow mail badge at the top of the screen.
class _MailBadge extends StatelessWidget {
  const _MailBadge();

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: 96,
        height: 96,
        decoration: const BoxDecoration(
          color: CnColors.secondaryContainer,
          shape: BoxShape.circle,
        ),
        child: const Icon(
          Symbols.mail,
          size: 44,
          fill: 1,
          color: CnColors.primaryContainer,
        ),
      ),
    );
  }
}
