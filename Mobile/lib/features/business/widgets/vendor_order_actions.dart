import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/providers/vendor_provider.dart';
import '../../../core/utils/order_helpers.dart';
import '../../../ui/cn_tokens.dart';
import '../../../ui/widgets/cn_sheet.dart';
import '../../../ui/widgets/cn_text_field.dart';

/// Does what a shop asks of an order (accept, prepare, ready, send out,
/// decline, cancel, verify) with the confirmations the actions need, and says
/// what happened. Shared by the dashboard and the order list.
/// Returns whether the action was carried out.
Future<bool> runVendorAction(
  BuildContext context,
  WidgetRef ref,
  Map<String, dynamic> order,
  VendorAction action,
) async {
  final id = '${order['_id'] ?? order['id']}';
  final service = ref.read(vendorOrderServiceProvider);
  final messenger = ScaffoldMessenger.of(context);
  // Kept from the start: booking a rider can take two minutes, and the screen
  // (with its `ref`) may be gone by the time the courier answers.
  final container = ProviderScope.containerOf(context, listen: false);

  void say(String text, {bool error = false}) {
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(
      content: Text(text),
      behavior: SnackBarBehavior.floating,
      backgroundColor: error ? CnColors.error : CnColors.primaryContainer,
      duration: const Duration(seconds: 3),
    ));
  }

  Future<bool> confirm(String title, String body, String yes) async {
    final r = await showCnConfirm(
      context,
      title: title,
      message: body,
      cancelLabel: 'Not yet',
      confirmLabel: yes,
      destructive: false,
    );
    return r == true;
  }

  try {
    switch (action) {
      case VendorAction.verifyPickup:
        context.push('/business/orders/$id/verify');
        return false;
      case VendorAction.decline:
      case VendorAction.cancel:
        final decline = action == VendorAction.decline;
        final reason = await showDialog<String>(
          context: context,
          useRootNavigator: false,
          builder: (_) => CancelReasonDialog(decline: decline),
        );
        if (reason == null) return false;
        HapticFeedback.mediumImpact();
        await service.cancel(id, reason: reason);
        say(decline ? 'Order declined' : 'Order cancelled');
      case VendorAction.sendOut:
        if (!await confirm(
          'Send this order out?',
          'This books a courier rider to collect it from you. Only do it when the food is ready to hand over. Once a rider is booked, the order can no longer be cancelled.',
          'Book the rider',
        )) {
          return false;
        }
        if (!context.mounted) return false;
        HapticFeedback.mediumImpact();
        await _whileBooking(
          context,
          () => service.setStatus(id, VendorOrderService.statusFor(action)),
        );
        say('Sent out: a courier rider has been booked');
      case VendorAction.markDelivered:
        if (!await confirm('Mark as delivered?', 'Only do this once the customer has received the food.', 'Delivered')) {
          return false;
        }
        HapticFeedback.mediumImpact();
        await service.setStatus(id, VendorOrderService.statusFor(action));
        say('Order completed');
      case VendorAction.accept:
      case VendorAction.startPreparing:
      case VendorAction.markReady:
        HapticFeedback.mediumImpact();
        await service.setStatus(id, VendorOrderService.statusFor(action));
        say(switch (action) {
          VendorAction.accept => 'Order accepted',
          VendorAction.startPreparing => 'Marked as preparing',
          _ => 'Marked as ready for pickup',
        });
    }
    container.invalidate(vendorOrdersProvider);
    return true;
  } on ApiException catch (e) {
    if (action != VendorAction.sendOut) {
      say(e.message, error: true);
      return false;
    }
    // Without an answer in the server's own words, nobody knows whether the
    // rider was booked: never tell the shop it failed. Read the order again.
    final noAnswer =
        e.code == null && (e.statusCode == null || e.statusCode! >= 500);
    final words = noAnswer
        ? 'We lost touch while booking, so a rider may still be on the way. Check this order again in a minute before you try again.'
        : e.message;
    container.invalidate(vendorOrdersProvider);
    if (context.mounted) {
      // Stays until it is read: the shop may have put the phone down meanwhile.
      await showDialog<void>(
        context: context,
        useRootNavigator: false,
        builder: (dialog) => CnDialog(
          title: 'Rider not confirmed',
          message: words,
          actions: [
            CnDialogButton(
              label: 'OK',
              kind: CnDialogKind.primary,
              onTap: () => Navigator.pop(dialog),
            ),
          ],
        ),
      );
    } else {
      say(words, error: true);
    }
    return false;
  } catch (_) {
    say("We couldn't update the order. Please try again.", error: true);
    return false;
  }
}

/// Runs [book] behind a notice that stays until it is done: the shop sees that
/// something is happening, and cannot send the order twice or cancel it halfway.
Future<void> _whileBooking(BuildContext context, Future<void> Function() book) async {
  final navigator = Navigator.of(context);
  final notice = DialogRoute<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const PopScope(
      canPop: false,
      child: CnDialog(
        title: 'Booking a rider',
        message:
            'We are asking the courier for a rider. This can take up to two minutes. Please keep ChopNow open.',
        content: Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: LinearProgressIndicator(
            color: CnColors.primaryContainer,
            backgroundColor: CnColors.surfaceContainerLow,
          ),
        ),
      ),
    ),
  );
  navigator.push(notice);
  try {
    await book();
  } finally {
    if (notice.isActive) navigator.removeRoute(notice);
  }
}

/// Asks why an order is being declined or cancelled. The reason is optional
/// and shown to the customer. Pops the reason ('' when none) or null to keep
/// the order.
class CancelReasonDialog extends StatefulWidget {
  const CancelReasonDialog({super.key, required this.decline});

  final bool decline;

  @override
  State<CancelReasonDialog> createState() => _CancelReasonDialogState();
}

class _CancelReasonDialogState extends State<CancelReasonDialog> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final decline = widget.decline;
    return CnDialog(
      title: decline ? 'Decline this order?' : 'Cancel this order?',
      message: 'The customer is told and any payment is refunded. This cannot be undone.',
      content: CnTextField(
        label: 'Reason (shown to the customer)',
        controller: _c,
        maxLength: 200,
        hint: 'Sold out earlier than expected',
      ),
      actions: [
        CnDialogButton(
          label: 'Keep order',
          onTap: () => Navigator.pop(context),
        ),
        CnDialogButton(
          label: decline ? 'Decline order' : 'Cancel order',
          kind: CnDialogKind.danger,
          onTap: () => Navigator.pop(context, _c.text.trim()),
        ),
      ],
    );
  }
}
