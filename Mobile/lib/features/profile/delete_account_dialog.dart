import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/api/api_exception.dart';
import '../../core/providers/auth_provider.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_banner.dart';
import '../../ui/widgets/cn_sheet.dart';

/// Stitch flow 8A: "Delete your account?".
///
/// The wording says what the server really does (`DELETE /users/profile`):
/// the profile, cart, favourites and notifications are deleted; past orders
/// and payments stay on record for the shops and payment partners; and the
/// server refuses while an order is in progress. (Stitch said all order
/// history is erased and listed pickup codes and refunds, which is not what
/// happens.)
///
/// Signing out after a successful delete sends the person to the welcome screen.
Future<void> showDeleteAccountDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    useRootNavigator: false,
    barrierDismissible: false,
    barrierColor: kCnScrim,
    builder: (_) => const _DeleteAccountDialog(),
  );
}

class _DeleteAccountDialog extends ConsumerStatefulWidget {
  const _DeleteAccountDialog();

  @override
  ConsumerState<_DeleteAccountDialog> createState() =>
      _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends ConsumerState<_DeleteAccountDialog> {
  bool _busy = false;
  String? _problem;

  Future<void> _delete() async {
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      await ref.read(authProvider.notifier).deleteAccount();
      if (mounted) Navigator.of(context).pop();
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

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final isVendor =
        auth is AuthAuthenticated && auth.user.roles.contains('business_owner');

    final message = [
      'Your profile, saved favourites, cart and notifications are permanently deleted.',
      'Your impact totals and badges go with the account.',
      'Past orders and payment records stay with the shops and payment '
          "partners for their records, but you won't be able to see them.",
      if (isVendor)
        'Your shop stops showing to customers. You must request any balance '
            'owed to you as a payout first.',
    ].join(' ');

    return CnDialog(
      title: 'Delete your account?',
      message: message,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: CnColors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(CnRadius.base),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Symbols.help,
                    size: 22, color: CnColors.primaryContainer),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'You can only delete the account when no order is in progress. '
                    "If you're waiting on a refund, contact support first.",
                    style: CnText.bodyMd
                        .copyWith(color: CnColors.primaryContainer),
                  ),
                ),
              ],
            ),
          ),
          if (_problem != null) ...[
            const SizedBox(height: 12),
            CnBanner.error(_problem!),
          ],
        ],
      ),
      actions: [
        CnDialogButton(
          label: 'Keep my account',
          onTap: _busy ? null : () => Navigator.of(context).pop(),
        ),
        CnDialogButton(
          label: 'Delete my account',
          kind: CnDialogKind.danger,
          busy: _busy,
          onTap: _busy ? null : _delete,
        ),
      ],
    );
  }
}
