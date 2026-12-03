import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/providers/platform_settings_provider.dart';
import '../../core/utils/notification_display.dart' show notificationDetailTime;
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_button.dart';
import '../../ui/widgets/cn_logo.dart';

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

    final email = settings?.supportEmail;
    final phone = settings?.supportPhone;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: CnColors.secondaryContainer,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, c) => SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(CnSpace.margin, 14, CnSpace.margin, 24),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: c.maxHeight - 38),
                child: IntrinsicHeight(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Center(
                        child: CnLogoLockup(
                          fontSize: 24,
                          markColor: CnColors.primaryContainer,
                          textColor: CnColors.primaryContainer,
                        ),
                      ),
                      const Spacer(),
                      Center(
                        child: Container(
                          width: 104,
                          height: 104,
                          decoration: const BoxDecoration(
                            color: CnColors.primaryContainer,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Symbols.check,
                              size: 60, weight: 700, color: CnColors.secondaryContainer),
                        ),
                      ),
                      const SizedBox(height: 18),
                      if (r?.reference != null)
                        Text('REFERENCE ${r!.reference}',
                            textAlign: TextAlign.center,
                            style: CnText.monoCustom(
                                size: 11,
                                line: 16,
                                tracking: 0.2,
                                color: CnColors.primaryContainer)),
                      const SizedBox(height: 8),
                      Semantics(
                        header: true,
                        child: Text('THANKS, YOUR MESSAGE HAS BEEN SENT!',
                            textAlign: TextAlign.center,
                            style: CnText.antonCustom(
                                size: 46, line: 46, color: CnColors.primaryContainer)),
                      ),
                      const SizedBox(height: 14),
                      Text.rich(
                        TextSpan(
                          style: CnText.bodyLg.copyWith(color: CnColors.primaryContainer),
                          children: [
                            const TextSpan(text: "We've received your inquiry. We will reply by email"),
                            if (r?.email != null) ...[
                              const TextSpan(text: ' to '),
                              TextSpan(
                                text: r!.email,
                                style: CnText.bodySemibold
                                    .copyWith(color: CnColors.primaryContainer),
                              ),
                            ],
                            const TextSpan(text: '.'),
                          ],
                        ),
                        textAlign: TextAlign.center,
                      ),
                      if (sent != null) ...[
                        const SizedBox(height: 6),
                        Text(notificationDetailTime(sent, clock()),
                            textAlign: TextAlign.center,
                            style: CnText.bodyMd.copyWith(color: CnColors.primaryContainer)),
                      ],
                      if (phone != null || email != null) ...[
                        const SizedBox(height: 14),
                        Text.rich(
                          TextSpan(
                            style: CnText.bodyMd.copyWith(color: CnColors.primaryContainer),
                            children: [
                              const TextSpan(text: 'Urgent? '),
                              if (phone != null)
                                TextSpan(
                                  text: 'Call $phone',
                                  style: const TextStyle(fontWeight: FontWeight.w700),
                                ),
                              if (phone != null && email != null) const TextSpan(text: ' or '),
                              if (email != null)
                                TextSpan(
                                  text: email,
                                  style: const TextStyle(fontWeight: FontWeight.w700),
                                ),
                              const TextSpan(text: '.'),
                            ],
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                      const Spacer(),
                      const SizedBox(height: 20),
                      CnButton.dark(
                        label: 'Back to home',
                        onPressed: () => context.go('/home'),
                      ),
                      const SizedBox(height: 12),
                      Center(
                        child: CnInlineLink(
                          label: 'View Help & FAQ',
                          style: CnText.bodySemibold.copyWith(
                            color: CnColors.primaryContainer,
                            decoration: TextDecoration.underline,
                          ),
                          onTap: () => context.go('/help'),
                        ),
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
