import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/providers/auth_provider.dart';
import '../../core/providers/orders_provider.dart';
import '../../core/utils/app_links.dart';
import '../../core/utils/listing_display.dart';
import '../../core/utils/rwanda_phone.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_logo.dart';
import '../../ui/widgets/cn_rings.dart';
import '../../ui/widgets/cn_banner.dart';
import '../../ui/widgets/cn_button.dart';
import '../../ui/widgets/cn_phone_input.dart';
import 'payment_session.dart';

/// "880 123 456" from any Rwandan number, for the field that already shows
/// "+250"; empty when it is not a Rwandan mobile.
String nationalNumber(String? input) {
  final canonical = normalizeRwandaMobile(input);
  if (canonical == null) return '';
  final n = canonical.substring(3);
  return '${n.substring(0, 3)} ${n.substring(3, 6)} ${n.substring(6)}';
}

/// One line of the money summary shown in the number sheet.
class SummaryLine {
  const SummaryLine(this.label, this.value);
  final String label;
  final String value;
}

/// Asks for the Mobile Money number (Stitch: "Enter your Mobile Money
/// number"), then starts the payment through [session]. Returns true once the
/// prompt is on the person's phone; false if they closed the sheet first.
///
/// Uses the local navigator (see Mobile/CLAUDE.md on the GoRouter dialog
/// crash).
Future<bool> showMomoNumberSheet(
  BuildContext context, {
  required PaymentSession session,
  required MomoProvider provider,
  required List<SummaryLine> summary,
  String? initialPhone,
}) async {
  final started = await showModalBottomSheet<bool>(
    context: context,
    useRootNavigator: false,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0xA600281C),
    builder: (_) => _NumberSheet(
      session: session,
      provider: provider,
      summary: summary,
      initialPhone: initialPhone,
    ),
  );
  return started == true;
}

class _NumberSheet extends ConsumerStatefulWidget {
  const _NumberSheet({
    required this.session,
    required this.provider,
    required this.summary,
    required this.initialPhone,
  });

  final PaymentSession session;
  final MomoProvider provider;
  final List<SummaryLine> summary;
  final String? initialPhone;

  @override
  ConsumerState<_NumberSheet> createState() => _NumberSheetState();
}

class _NumberSheetState extends ConsumerState<_NumberSheet> {
  late final TextEditingController _phone;
  bool _busy = false;
  String? _problem;

  @override
  void initState() {
    super.initState();
    final start = widget.initialPhone ?? ref.read(currentUserProvider)?.phone;
    _phone = TextEditingController(text: nationalNumber(start));
  }

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _pay() async {
    if (_busy) return;
    HapticFeedback.mediumImpact();
    setState(() {
      _busy = true;
      _problem = null;
    });
    final error = await widget.session.start(
      phone: _phone.text,
      provider: widget.provider,
    );
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _busy = false;
        _problem = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = widget.provider;
    final lines = widget.summary;
    final total = widget.session.total;
    final inset = MediaQuery.viewInsetsOf(context).bottom;

    return PopScope(
      canPop: !_busy,
      child: Padding(
        padding: EdgeInsets.only(bottom: inset),
        child: SafeArea(
          top: false,
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 448),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                decoration: const BoxDecoration(
                  color: CnColors.surfaceContainerLowest,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(CnRadius.lg)),
                  boxShadow: CnShadow.md,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 6,
                          decoration: BoxDecoration(
                            color: CnColors.surfaceVariant,
                            borderRadius: BorderRadius.circular(CnRadius.full),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: CnColors.surfaceContainer,
                            borderRadius: BorderRadius.circular(CnRadius.full),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Symbols.account_balance_wallet, size: 18, color: CnColors.onSurfaceVariant),
                              const SizedBox(width: 10),
                              Text(provider.label, style: CnText.labelMd.copyWith(color: CnColors.onSurface)),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'ENTER YOUR MOBILE MONEY NUMBER',
                        style: CnText.headlineLg.copyWith(color: CnColors.primary),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'You will get a prompt on your phone to approve.',
                        style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400),
                      ),
                      const SizedBox(height: 20),
                      CnPhoneInput(
                        controller: _phone,
                        autofocus: true,
                        semanticLabel: 'Mobile Money phone number',
                        errorText: _problem,
                        onChanged: (_) {
                          if (_problem != null) setState(() => _problem = null);
                        },
                        onSubmitted: (_) => _pay(),
                      ),
                      const SizedBox(height: 20),
                      Container(
                        padding: const EdgeInsets.all(CnSpace.md),
                        decoration: BoxDecoration(
                          color: CnColors.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(CnRadius.base),
                        ),
                        child: Column(
                          children: [
                            for (final l in lines)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(l.label, style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                                    ),
                                    Text(l.value, style: CnText.bodySemibold.copyWith(color: CnColors.onSurface)),
                                  ],
                                ),
                              ),
                            Row(
                              children: [
                                Expanded(
                                  child: Text('Total', style: CnText.bodySemibold.copyWith(color: CnColors.onSurface)),
                                ),
                                Text(formatRwf(total), style: CnText.priceDisplay.copyWith(color: CnColors.primary)),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      CnButton.cta(
                        label: 'Pay ${formatRwf(total)}',
                        loading: _busy,
                        shadow: CnShadow.sm,
                        onPressed: _busy ? null : _pay,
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

/// Picks MTN or Airtel (used by "Choose another method").
Future<MomoProvider?> showProviderPicker(
  BuildContext context, {
  required MomoProvider current,
}) {
  return showModalBottomSheet<MomoProvider>(
    context: context,
    useRootNavigator: false,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0xA600281C),
    builder: (ctx) => SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        decoration: const BoxDecoration(
          color: CnColors.surfaceContainerLowest,
          borderRadius: BorderRadius.vertical(top: Radius.circular(CnRadius.lg)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Choose how to pay', style: CnText.headlineMd.copyWith(color: CnColors.primary)),
            const SizedBox(height: 12),
            for (final p in MomoProvider.values) ...[
              Semantics(
                button: true,
                selected: p == current,
                label: p.label,
                excludeSemantics: true,
                onTap: () => Navigator.of(ctx).pop(p),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => Navigator.of(ctx).pop(p),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 64),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      color: CnColors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(CnRadius.base),
                      border: p == current ? Border.all(color: CnColors.primary, width: 2) : null,
                    ),
                    child: Row(
                      children: [
                        const Icon(Symbols.account_balance_wallet, size: 22, color: CnColors.primary),
                        const SizedBox(width: 12),
                        Expanded(child: Text(p.label, style: CnText.titleSm.copyWith(color: CnColors.onSurface))),
                        if (p == current) const Icon(Symbols.check_circle, size: 22, fill: 1, color: CnColors.primary),
                      ],
                    ),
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

/// "Check your phone" while waiting, then the failure screen if it does not
/// go through. On success it hands over to the order confirmation.
class PaymentWaitingScreen extends ConsumerStatefulWidget {
  const PaymentWaitingScreen({super.key, required this.session});

  final PaymentSession session;

  @override
  ConsumerState<PaymentWaitingScreen> createState() => _PaymentWaitingScreenState();
}

class _PaymentWaitingScreenState extends ConsumerState<PaymentWaitingScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat();
  bool _left = false;
  String? _retryProblem;
  bool _retrying = false;

  PaymentSession get s => widget.session;

  @override
  void initState() {
    super.initState();
    s.addListener(_changed);
    WidgetsBinding.instance.addPostFrameCallback((_) => _changed());
  }

  @override
  void dispose() {
    s.removeListener(_changed);
    _pulse.dispose();
    s.dispose();
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    if (s.phase == MomoPhase.paid && !_left) {
      _left = true;
      HapticFeedback.heavyImpact();
      ref.invalidate(ordersProvider);
      for (final id in s.orderIds) {
        ref.invalidate(orderDetailProvider(id));
      }
      final id = s.firstOrderId;
      if (s.orderIds.length == 1 && id != null) {
        context.pushReplacement('/orders/$id/confirmation');
      } else {
        context.pushReplacement('/orders');
      }
      return;
    }
    setState(() {});
  }

  Future<void> _retry({MomoProvider? provider}) async {
    setState(() {
      _retrying = true;
      _retryProblem = null;
    });
    final error = await s.start(phone: s.phone, provider: provider ?? s.provider);
    if (!mounted) return;
    setState(() {
      _retrying = false;
      _retryProblem = error;
    });
  }

  Future<void> _chooseAnother() async {
    final picked = await showProviderPicker(context, current: s.provider);
    if (picked == null || !mounted) return;
    final summary = [SummaryLine('Order', formatRwf(s.total))];
    final started = await showMomoNumberSheet(
      context,
      session: s,
      provider: picked,
      summary: summary,
      initialPhone: s.phone,
    );
    if (!started && mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final failed = s.phase == MomoPhase.failed;
    return PopScope(
      // Going back from here would leave a live request behind; the screen's
      // own buttons are the way out.
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && failed) context.go('/orders');
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
        ),
        child: Scaffold(
          backgroundColor: CnColors.surface,
          body: failed
              ? SafeArea(child: _failed(context))
              : _waiting(context),
        ),
      ),
    );
  }

  Widget _waiting(BuildContext context) {
    final starting = s.phase == MomoPhase.starting;
    final insetTop = MediaQuery.of(context).padding.top;
    return Column(
      children: [
        Expanded(
          flex: 11,
          child: ColoredBox(
            color: CnColors.forest,
            child: Stack(
              children: [
                const Positioned.fill(
                  child: CnRings(
                    centerX: 0.5,
                    centerY: 0.36,
                    rings: [(150, 0.22), (112, 0.2), (76, 0.18)],
                  ),
                ),
                SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(22, insetTop + 14, 22, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Align(
                          alignment: Alignment.centerRight,
                          child: CnLogoLockup(fontSize: 22, textColor: Colors.white),
                        ),
                        const SizedBox(height: 18),
                        Center(
                          child: ExcludeSemantics(
                            child: AnimatedBuilder(
                              animation: _pulse,
                              builder: (_, __) => Transform.scale(
                                scale: 1 + 0.015 * _pulse.value,
                                child: _PhoneArt(amount: formatRwf(s.total)),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 22),
                        Text(
                          starting
                              ? 'SENDING THE REQUEST'
                              : 'SENDING THE REQUEST · ${formatCountdown(s.remaining)} LEFT',
                          textAlign: TextAlign.center,
                          style: CnText.monoCustom(
                            size: 11,
                            line: 16,
                            tracking: 0.2,
                            color: CnColors.secondaryContainer,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          starting ? 'ONE MOMENT.' : 'CHECK YOUR\nPHONE.',
                          textAlign: TextAlign.center,
                          style: CnText.antonCustom(
                            size: 52,
                            line: 50,
                            color: CnColors.inverseOnSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          flex: 8,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  starting
                      ? 'One moment, we are asking ${s.provider.label}.'
                      : 'Approve the payment of ${formatRwf(s.total)} with your Mobile Money PIN.',
                  textAlign: TextAlign.center,
                  style: CnText.bodyLg.copyWith(color: CnColors.primaryContainer),
                ),
                const SizedBox(height: 14),
                Center(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                    decoration: BoxDecoration(
                      color: CnColors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(CnRadius.full),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Symbols.timer,
                            size: 18, color: CnColors.primaryContainer),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            '${formatCountdown(s.remaining)} remaining',
                            style: CnText.labelLg
                                .copyWith(color: CnColors.primaryContainer),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Center(
                  child: CnInlineLink(
                    label: 'Cancel payment',
                    style: CnText.bodySemibold.copyWith(
                      decoration: TextDecoration.underline,
                    ),
                    onTap: starting ? null : s.cancel,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _failed(BuildContext context) {
    final why = s.failure;
    final timedOut = why == MomoFailure.timedOut;
    final subtitle = switch (why) {
      MomoFailure.timedOut => 'The request timed out.',
      MomoFailure.cancelled => 'You cancelled the request.',
      _ => 'The request timed out or was declined.',
    };
    final saved = timedOut
        ? 'If you approved it on your phone, your order will update on its own.'
        : 'No amount was charged to your account.';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: CnSpace.margin),
      child: Column(
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: Semantics(
              button: true,
              label: 'Close',
              excludeSemantics: true,
              onTap: () => context.go('/orders'),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => context.go('/orders'),
                child: SizedBox(
                  width: 48,
                  height: 48,
                  child: Center(
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: const BoxDecoration(color: CnColors.surfaceContainer, shape: BoxShape.circle),
                      child: const Icon(Symbols.close, size: 20, color: CnColors.onSurfaceVariant),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ExcludeSemantics(
                      child: Center(
                        child: Container(
                          width: 112,
                          height: 112,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: CnColors.tertiaryContainer.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: Container(
                            width: 80,
                            height: 80,
                            decoration: const BoxDecoration(color: CnColors.tertiaryContainer, shape: BoxShape.circle),
                            child: const Icon(Symbols.priority_high, size: 44, weight: 700, color: CnColors.onPrimary),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: CnSpace.lg),
                    Text(
                      'PAYMENT NOT COMPLETED',
                      textAlign: TextAlign.center,
                      style: CnText.displayMd.copyWith(color: CnColors.primary),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      subtitle,
                      textAlign: TextAlign.center,
                      style: CnText.bodyLg.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400),
                    ),
                    const SizedBox(height: CnSpace.lg),
                    Container(
                      padding: const EdgeInsets.all(CnSpace.md),
                      decoration: BoxDecoration(
                        color: CnColors.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(CnRadius.base),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Symbols.shopping_bag, size: 24, color: CnColors.primary),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Your ChopNow order is saved', style: CnText.labelLg.copyWith(color: CnColors.primary)),
                                Text(
                                  saved,
                                  style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_retryProblem != null) ...[
                      const SizedBox(height: 12),
                      CnBanner.error(_retryProblem!),
                    ],
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CnButton.cta(
                  label: 'Try again',
                  leading: Symbols.refresh,
                  loading: _retrying,
                  onPressed: _retrying ? null : () => _retry(),
                ),
                const SizedBox(height: 12),
                CnButton.filled(
                  label: 'Choose another method',
                  height: 56,
                  background: CnColors.surfaceContainer,
                  foreground: CnColors.primary,
                  shadow: const [],
                  onPressed: _retrying ? null : _chooseAnother,
                ),
                const SizedBox(height: 4),
                CnInlineLink(
                  label: 'Contact support',
                  leading: Symbols.support_agent,
                  style: CnText.labelMd,
                  onTap: () => AppLinks.open(AppLinks.contact),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}


/// The drawn phone with the amount on its screen.
class _PhoneArt extends StatelessWidget {
  const _PhoneArt({required this.amount});

  final String amount;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 124,
      height: 158,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: CnColors.secondaryContainer,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Container(
        decoration: BoxDecoration(
          color: CnColors.inverseOnSurface,
          borderRadius: BorderRadius.circular(17),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'MoMo',
              style: CnText.custom(
                size: 11,
                line: 14,
                weight: FontWeight.w700,
                color: CnColors.primaryContainer,
              ),
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                amount,
                style: CnText.antonCustom(
                  size: 22,
                  line: 24,
                  color: CnColors.primaryContainer,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Container(
              width: 34,
              height: 12,
              decoration: BoxDecoration(
                color: CnColors.secondaryContainer,
                borderRadius: BorderRadius.circular(CnRadius.full),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
