import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/providers/platform_settings_provider.dart';
import '../../core/utils/app_links.dart';
import '../../core/utils/notification_display.dart' show notificationDetailTime;
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_button.dart';
import '../profile/account_kit.dart';

/// What the "message sent" screen shows about the message just sent.
class ContactReceipt {
  const ContactReceipt({this.reference, this.email, this.sentAt});

  /// The server's reference (also in the support email), e.g. "MSG-1A2B3C4D".
  final String? reference;
  final String? email;
  final DateTime? sentAt;
}

/// Stitch flow 8B: Message sent. Stitch's "Priority: Standard inquiry" row is
/// not built (there is no priority); the reference is the server's.
class MessageSentScreen extends ConsumerWidget {
  const MessageSentScreen({super.key, this.receipt, this.clock = DateTime.now});

  final ContactReceipt? receipt;
  final DateTime Function() clock;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(platformSettingsProvider).valueOrNull;
    final r = receipt;
    final sent = r?.sentAt;

    return Scaffold(
      backgroundColor: CnColors.surface,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
              CnSpace.margin, CnSpace.sm, CnSpace.margin, CnSpace.xl),
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: Semantics(
                button: true,
                label: 'Close',
                excludeSemantics: true,
                onTap: () => context.go('/home'),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => context.go('/home'),
                  child: const SizedBox(
                    width: 48,
                    height: 48,
                    child: Icon(Symbols.close, size: 24, color: CnColors.primary),
                  ),
                ),
              ),
            ),
            const SizedBox(height: CnSpace.sm),
            Center(
              child: Container(
                width: 96,
                height: 96,
                decoration: const BoxDecoration(
                  color: CnColors.secondaryContainer,
                  shape: BoxShape.circle,
                  boxShadow: CnShadow.md,
                ),
                child: const Icon(Symbols.check,
                    size: 52, color: CnColors.primary, weight: 700),
              ),
            ),
            const SizedBox(height: CnSpace.lg),
            Text('Thanks, your message has been sent!',
                textAlign: TextAlign.center,
                style: CnText.headlineLg.copyWith(color: CnColors.primary)),
            const SizedBox(height: 8),
            Text.rich(
              TextSpan(
                style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
                children: [
                  const TextSpan(text: "We've received your inquiry. We will reply by email"),
                  if (r?.email != null) ...[
                    const TextSpan(text: ' to '),
                    TextSpan(
                      text: r!.email,
                      style: CnText.bodySemibold.copyWith(color: CnColors.primary),
                    ),
                  ],
                  const TextSpan(text: '.'),
                ],
              ),
              textAlign: TextAlign.center,
            ),
            if (r?.reference != null || sent != null) ...[
              const SizedBox(height: CnSpace.lg),
              AccountCard(
                color: CnColors.surfaceContainerLow,
                child: Column(
                  children: [
                    if (r?.reference != null)
                      _Row(label: 'Reference ID', value: '#${r!.reference}'),
                    if (r?.reference != null && sent != null)
                      const SizedBox(height: CnSpace.sm),
                    if (sent != null)
                      _Row(
                        label: 'Sent',
                        value: notificationDetailTime(sent, clock()),
                      ),
                  ],
                ),
              ),
            ],
            if (settings?.supportEmail != null ||
                settings?.supportPhone != null) ...[
              const SizedBox(height: CnSpace.md),
              AccountCard(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: const BoxDecoration(
                        color: CnColors.primaryFixed,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Symbols.support_agent,
                          size: 22, color: CnColors.primaryContainer),
                    ),
                    const SizedBox(width: CnSpace.md - 4),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Need urgent assistance?',
                              style: CnText.titleSm
                                  .copyWith(color: CnColors.primary)),
                          const SizedBox(height: 2),
                          Text(
                            'Active order or delivery problem? Reach our '
                            'support team:',
                            style: CnText.bodyMd
                                .copyWith(color: CnColors.onSurfaceVariant),
                          ),
                          if (settings?.supportEmail != null)
                            _Link(
                              text: settings!.supportEmail!,
                              onTap: () => AppLinks.open(
                                  'mailto:${settings.supportEmail}'),
                            ),
                          if (settings?.supportPhone != null)
                            _Link(
                              text: settings!.supportPhone!,
                              onTap: () => AppLinks.open(
                                  'tel:${settings.supportPhone!.replaceAll(' ', '')}'),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: CnSpace.lg),
            CnButton.filled(
              label: 'Back to home',
              trailing: Symbols.arrow_forward,
              onPressed: () => context.go('/home'),
            ),
            const SizedBox(height: 4),
            Center(
              child: CnButton.text(
                label: 'View Help & FAQ',
                onPressed: () => context.go('/help'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: CnText.labelMd.copyWith(
                color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
        const SizedBox(width: 12),
        Expanded(
          child: Text(value,
              textAlign: TextAlign.end,
              style: CnText.bodySemibold.copyWith(color: CnColors.primary)),
        ),
      ],
    );
  }
}

class _Link extends StatelessWidget {
  const _Link({required this.text, required this.onTap});

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(text,
              style: CnText.labelMd.copyWith(
                  color: CnColors.primaryContainer,
                  decoration: TextDecoration.underline)),
        ),
      ),
    );
  }
}
