import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/api/api_exception.dart';
import '../../core/providers/auth_provider.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_banner.dart';
import '../../ui/widgets/cn_button.dart';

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

    final consequences = <({IconData icon, String text})>[
      (
        icon: Symbols.remove_circle_outline,
        text: 'Your profile, saved favourites, cart and notifications are '
            'permanently deleted.',
      ),
      (
        icon: Symbols.eco,
        text: 'Your impact totals and badges go with the account.',
      ),
      (
        icon: Symbols.receipt_long,
        text: 'Past orders and payment records stay with the shops and payment '
            "partners for their records, but you won't be able to see them.",
      ),
      if (isVendor)
        (
          icon: Symbols.storefront,
          text: 'Your shop stops showing to customers. You must request any '
              'balance owed to you as a payout first.',
        ),
      (
        icon: Symbols.account_balance_wallet,
        text: 'You can only delete the account when no order is in progress. '
            "If you're waiting on a refund, contact support first.",
      ),
    ];

    return Dialog(
      backgroundColor: CnColors.surface,
      insetPadding: const EdgeInsets.all(CnSpace.margin),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CnRadius.lg)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.9,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(CnSpace.lg - 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: const BoxDecoration(
                    color: CnColors.errorContainer,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Symbols.report,
                      size: 30, color: CnColors.error, fill: 1),
                ),
              ),
              const SizedBox(height: CnSpace.md),
              Center(
                child: Text('DELETE YOUR ACCOUNT?',
                    textAlign: TextAlign.center,
                    style: CnText.headlineLg.copyWith(color: CnColors.primary)),
              ),
              const SizedBox(height: 4),
              Center(
                child: Text('This action is permanent and cannot be undone.',
                    textAlign: TextAlign.center,
                    style: CnText.bodyMd
                        .copyWith(color: CnColors.onSurfaceVariant)),
              ),
              const SizedBox(height: CnSpace.md),
              Text('If you delete your ChopNow account:',
                  style: CnText.bodySemibold.copyWith(color: CnColors.primary)),
              const SizedBox(height: CnSpace.sm),
              for (final c in consequences)
                Padding(
                  padding: const EdgeInsets.only(bottom: CnSpace.sm + 2),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(c.icon, size: 20, color: CnColors.onSurfaceVariant),
                      const SizedBox(width: CnSpace.sm + 4),
                      Expanded(
                        child: Text(c.text,
                            style: CnText.bodyMd
                                .copyWith(color: CnColors.onSurface)),
                      ),
                    ],
                  ),
                ),
              if (_problem != null) ...[
                const SizedBox(height: CnSpace.sm),
                CnBanner.error(_problem!),
              ],
              const SizedBox(height: CnSpace.md),
              CnButton.filled(
                label: 'Delete my account',
                leading: Symbols.delete_forever,
                background: CnColors.error,
                foreground: CnColors.onError,
                shadow: const [],
                loading: _busy,
                onPressed: _busy ? null : _delete,
              ),
              const SizedBox(height: CnSpace.sm),
              CnButton.outlined(
                label: 'Keep my account',
                onPressed: _busy ? null : () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
