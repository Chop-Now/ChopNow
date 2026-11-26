import 'dart:async';
import 'dart:ui' show ImageFilter;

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
    setState(() {
      _resending = true;
      _problem = null;
      _notice = null;
    });
    try {
      await ApiClient.instance.post(
        AppEndpoints.resendVerification,
        data: {'email': widget.args.email},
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
      onBack: signedIn ? _skip : () => context.go('/auth/login'),
      topGap: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(child: _MailBadge()),
          const SizedBox(height: CnSpace.md),
          Text(
            'Verify your email',
            textAlign: TextAlign.center,
            style: CnText.displayMd.copyWith(
              color: CnColors.primary,
              fontWeight: FontWeight.w800,
              height: 1.2,
            ),
          ),
          const SizedBox(height: CnSpace.xs),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 300),
              child: Text.rich(
                TextSpan(
                  style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
                  children: [
                    const TextSpan(text: 'We sent a verification link to '),
                    TextSpan(
                      text: widget.args.email,
                      style: CnText.bodySemibold
                          .copyWith(color: CnColors.primary),
                    ),
                    const TextSpan(text: '. Open it to confirm your account.'),
                  ],
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),
          const SizedBox(height: CnSpace.lg),
          Container(
            padding: const EdgeInsets.all(CnSpace.md),
            decoration: BoxDecoration(
              color: CnColors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(CnRadius.base),
            ),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: CnColors.primary.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Symbols.mail,
                    size: 20,
                    color: CnColors.primary,
                  ),
                ),
                const SizedBox(width: CnSpace.sm),
                Expanded(
                  child: Text(
                    'Check your inbox or spam folder.',
                    style: CnText.labelMd
                        .copyWith(color: CnColors.onSurfaceVariant),
                  ),
                ),
              ],
            ),
          ),
          if (_notice != null) ...[
            const SizedBox(height: 12),
            CnBanner.success(_notice!),
          ],
          if (_problem != null) ...[
            const SizedBox(height: 12),
            CnBanner.error(_problem!),
          ],
          const SizedBox(height: CnSpace.xl),
          CnButton.cta(
            label: signedIn ? 'I have verified my email' : 'Back to log in',
            trailing: Symbols.arrow_forward,
            loading: _checking,
            onPressed: _checking ? null : _checkVerified,
          ),
          const SizedBox(height: CnSpace.md),
          Center(
            child: _cooldown > 0
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Symbols.schedule,
                        size: 18,
                        color: CnColors.outline,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Resend link in 0:${_cooldown.toString().padLeft(2, '0')}',
                        style:
                            CnText.labelMd.copyWith(color: CnColors.onSurface),
                      ),
                    ],
                  )
                : CnInlineLink(
                    label: _resending ? 'Sending...' : 'Resend link now',
                    leading: Symbols.schedule,
                    color: CnColors.secondary,
                    style: CnText.labelMd.copyWith(fontWeight: FontWeight.w600),
                    onTap: _resending ? null : _resend,
                  ),
          ),
          if (signedIn)
            Center(
              child: CnInlineLink(
                label: 'Skip for now',
                style: CnText.labelMd.copyWith(fontWeight: FontWeight.w600),
                onTap: _skip,
              ),
            ),
        ],
      ),
    );
  }
}

/// Mail icon cluster at the top of the screen.
class _MailBadge extends StatelessWidget {
  const _MailBadge();

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        width: 112,
        height: 112,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
              child: Container(
                width: 112,
                height: 112,
                decoration: BoxDecoration(
                  color: CnColors.secondaryFixed.withValues(alpha: 0.5),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Container(
              width: 96,
              height: 96,
              decoration: const BoxDecoration(
                color: CnColors.surfaceContainer,
                shape: BoxShape.circle,
                boxShadow: CnShadow.sm,
              ),
              child: Center(
                child: Container(
                  width: 64,
                  height: 64,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: CnColors.primary,
                    borderRadius: BorderRadius.circular(CnRadius.base),
                    boxShadow: CnShadow.md,
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Positioned(
                        top: -12,
                        right: -12,
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: CnColors.secondaryContainer
                                .withValues(alpha: 0.4),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                      // Stitch tints this dark gold (#785900), which almost
                      // vanishes on the forest tile; Now Yellow reads clearly.
                      const Icon(
                        Symbols.mark_email_unread,
                        size: 36,
                        fill: 1,
                        color: CnColors.secondaryContainer,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              right: 4,
              bottom: 4,
              child: Container(
                width: 32,
                height: 32,
                decoration: const BoxDecoration(
                  color: CnColors.secondaryContainer,
                  shape: BoxShape.circle,
                  boxShadow: CnShadow.sm,
                ),
                child: const Icon(
                  Symbols.lock_open,
                  size: 18,
                  fill: 1,
                  color: CnColors.primary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
