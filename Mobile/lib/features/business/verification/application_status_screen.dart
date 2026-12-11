import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/models/business_model.dart';
import '../../../core/providers/business_provider.dart';
import '../../../core/utils/vendor_verification.dart';
import '../../../ui/cn_tokens.dart';
import '../../../ui/widgets/cn_button.dart';
import '../../../ui/widgets/cn_header_panel.dart';
import '../../../ui/widgets/cn_logo.dart';
import '../../../ui/widgets/cn_rings.dart';
import 'verification_kit.dart';
import 'verification_state.dart';

/// Stitch flow 9A: what happens after the application is sent. Waiting
/// ("Application pending review") or not approved ("Action required").
class ApplicationStatusScreen extends ConsumerStatefulWidget {
  const ApplicationStatusScreen({
    super.key,
    this.clock = DateTime.now,
    this.refreshEvery = const Duration(seconds: 15),
  });

  final DateTime Function() clock;

  /// How often the shop is re-read while the application is being reviewed, so
  /// the screen moves on by itself when the team approves (or asks for more).
  final Duration refreshEvery;

  @override
  ConsumerState<ApplicationStatusScreen> createState() =>
      _ApplicationStatusScreenState();
}

class _ApplicationStatusScreenState
    extends ConsumerState<ApplicationStatusScreen>
    with WidgetsBindingObserver {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(widget.refreshEvery, (_) => _refresh());
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  void _refresh() {
    if (!mounted) return;
    ref.invalidate(myBusinessesProvider);
  }

  @override
  Widget build(BuildContext context) {
    final clock = widget.clock;
    final shop = ref.watch(myShopProvider);
    return Scaffold(
      backgroundColor: CnColors.surface,
      body: shop.when(
        loading: () => const Center(
            child: CircularProgressIndicator(color: CnColors.primaryContainer)),
        error: (_, __) => ListView(
          padding: const EdgeInsets.all(CnSpace.margin),
          children: [
            const SizedBox(height: 120),
            Text("We couldn't load your application",
                textAlign: TextAlign.center,
                style: CnText.headlineMd.copyWith(color: CnColors.primary)),
            const SizedBox(height: 24),
            Center(
              child: CnButton.filled(
                label: 'Try again',
                expand: false,
                onPressed: () => ref.invalidate(myBusinessesProvider),
              ),
            ),
          ],
        ),
        data: (b) {
          if (b == null) {
            WidgetsBinding.instance
                .addPostFrameCallback((_) => context.go('/business/verify'));
            return const SizedBox.shrink();
          }
          switch (stageOf(b)) {
            case VerificationStage.approved:
              WidgetsBinding.instance.addPostFrameCallback(
                  (_) => context.go('/business/dashboard'));
              return const SizedBox.shrink();
            case VerificationStage.details:
              WidgetsBinding.instance
                  .addPostFrameCallback((_) => context.go('/business/verify'));
              return const SizedBox.shrink();
            case VerificationStage.pending:
              return _Pending(shop: b, now: clock());
            case VerificationStage.needsAction:
              return _NeedsAction(shop: b);
          }
        },
      ),
    );
  }
}

class _Pending extends ConsumerWidget {
  const _Pending({required this.shop, required this.now});

  final Business shop;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sent = shop.submittedAt;
    return Column(
      children: [
        CnHeaderPanel(
          onBack: () => goToCustomerApp(context, ref),
          eyebrow: 'Application under review',
          headline: 'Application pending review.',
          headlineSize: 43,
          bottomPadding: 28,
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
                CnSpace.margin, CnSpace.lg, CnSpace.margin, CnSpace.xl),
            children: [
              _StatusCard(
                borderColor: CnColors.hairline,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: const BoxDecoration(
                              color: CnColors.secondaryContainer,
                              shape: BoxShape.circle),
                          child: const Icon(Symbols.schedule,
                              size: 28, color: CnColors.primaryContainer),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('REFERENCE ID',
                                  style: CnText.monoCustom(
                                      size: 11,
                                      line: 16,
                                      tracking: 0.2,
                                      color: CnColors.onSurfaceVariant)),
                              Text(applicationReference(shop.id),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: CnText.titleSm.copyWith(
                                      color: CnColors.primaryContainer,
                                      fontSize: 22,
                                      fontWeight: FontWeight.w700)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text('We will notify you in the app once reviewed.',
                        style: CnText.bodyMd
                            .copyWith(color: CnColors.onSurfaceVariant)),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        const Icon(Symbols.storefront,
                            size: 20, color: CnColors.primaryContainer),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(shop.name,
                              style: CnText.titleSm
                                  .copyWith(color: CnColors.onSurface)),
                        ),
                      ],
                    ),
                    if (shop.address != null && shop.address!.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(Symbols.location_on,
                              size: 16, color: CnColors.onSurfaceVariant),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(shop.address!,
                                style: CnText.bodyMd.copyWith(
                                    color: CnColors.onSurfaceVariant)),
                          ),
                        ],
                      ),
                    ],
                    if (sent != null) ...[
                      const SizedBox(height: 6),
                      Text(submittedLabel(sent, now),
                          style: CnText.labelMd.copyWith(
                              color: CnColors.onSurfaceVariant,
                              fontWeight: FontWeight.w400)),
                    ],
                    const SizedBox(height: 18),
                    CnButton.dark(
                      label: 'Back to home',
                      onPressed: () => goToCustomerApp(context, ref),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: CnSpace.md),
              const SupportLine(),
            ],
          ),
        ),
      ],
    );
  }
}

class _NeedsAction extends ConsumerWidget {
  const _NeedsAction({required this.shop});

  final Business shop;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reason = reviewerMessage(shop);
    final asksForInfo = shop.infoRequestMessage != null;
    return Column(
      children: [
        CnHeaderPanel(
          onBack: () => goToCustomerApp(context, ref),
          eyebrow: 'Application status',
          bottomPadding: 20,
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
                CnSpace.margin, CnSpace.lg, CnSpace.margin, CnSpace.xl),
            children: [
              _StatusCard(
                borderColor: CnColors.tertiaryContainer,
                borderWidth: 2.5,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('ACTION REQUIRED',
                        style: CnText.monoCustom(
                            size: 11,
                            line: 16,
                            tracking: 0.2,
                            color: CnColors.tertiaryContainer)),
                    const SizedBox(height: 6),
                    Semantics(
                      header: true,
                      child: Text(
                        asksForInfo
                            ? 'WE NEED A LITTLE MORE'
                            : 'APPLICATION NOT APPROVED',
                        style: CnText.antonCustom(
                            size: 34,
                            line: 36,
                            color: CnColors.primaryContainer),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      asksForInfo
                          ? 'ChopNow needs more information before approving your business.'
                          : "We couldn't verify your business documents with the files provided.",
                      style: CnText.bodyMd
                          .copyWith(color: CnColors.onSurfaceVariant),
                    ),
                    if (reason != null) ...[
                      const SizedBox(height: 14),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: CnColors.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(CnRadius.base),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('MESSAGE FROM REVIEWER',
                                style: CnText.monoCustom(
                                    size: 11,
                                    line: 16,
                                    tracking: 0.2,
                                    color: CnColors.onSurfaceVariant)),
                            const SizedBox(height: 6),
                            Text(reason,
                                style: CnText.bodyLg.copyWith(
                                    color: CnColors.primaryContainer)),
                            const SizedBox(height: 8),
                            Text('Ref #${applicationReference(shop.id)}',
                                style: CnText.monoCustom(
                                    size: 11,
                                    line: 16,
                                    tracking: 0.1,
                                    color: CnColors.onSurfaceVariant)),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Symbols.check_circle,
                            size: 18,
                            color: CnColors.primaryContainer,
                            fill: 1),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Your business details and store information are saved. Only re-upload the requested document.',
                            style: CnText.bodyMd
                                .copyWith(color: CnColors.onSurfaceVariant),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    CnButton.cta(
                      label: 'Update my details',
                      trailing: Symbols.arrow_forward,
                      onPressed: () => context.go('/business/verify'),
                    ),
                    const SizedBox(height: CnSpace.sm),
                    const Center(
                        child: SupportLine(prefix: 'Need assistance?')),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The white rounded card of designs I5: a hairline (or Pepper) border.
class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.child,
    required this.borderColor,
    this.borderWidth = 1.5,
  });

  final Widget child;
  final Color borderColor;
  final double borderWidth;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(CnRadius.xl),
        border: Border.all(color: borderColor, width: borderWidth),
      ),
      child: child,
    );
  }
}

/// Design I6: "You are approved". Shown once, then on to the dashboard.
class VendorApprovedScreen extends ConsumerWidget {
  const VendorApprovedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shop = ref.watch(myShopProvider).valueOrNull;
    const steps = [
      (Symbols.sell, 'Set rescue prices, quantities and pickup windows'),
      (Symbols.schedule, 'Set up store hours and pickup location'),
      (Symbols.qr_code_2, 'Receive and verify customer orders'),
    ];

    Future<void> done() async {
      if (shop != null) await markApprovalSeen(shop.id);
      if (context.mounted) context.go('/business/dashboard');
    }

    final top = MediaQuery.of(context).padding.top;
    return Scaffold(
      backgroundColor: Colors.white,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: CnHeaderPanel.overlay(CnHeaderTone.yellow),
        child: Column(
          children: [
            Stack(
              children: [
                const Positioned.fill(
                  child: ColoredBox(
                    color: CnColors.secondaryContainer,
                    child: CnRings(
                      centerX: 0.13,
                      centerY: 0.9,
                      color: CnColors.primaryContainer,
                      rings: [(105, 0.2)],
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                      22, top + (top > 0 ? 12 : 24), 22, 28),
                  child: SizedBox(
                    width: double.infinity,
                    child: Column(
                      children: [
                        const CnLogoLockup(
                          fontSize: 23,
                          markColor: CnColors.primaryContainer,
                          textColor: CnColors.primaryContainer,
                        ),
                        const SizedBox(height: 28),
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0.6, end: 1),
                          duration: const Duration(milliseconds: 500),
                          curve: Curves.elasticOut,
                          builder: (context, v, child) =>
                              Transform.scale(scale: v, child: child),
                          child: Container(
                            width: 90,
                            height: 90,
                            decoration: const BoxDecoration(
                                color: CnColors.primaryContainer,
                                shape: BoxShape.circle),
                            child: const Icon(Symbols.shield,
                                size: 44, color: CnColors.secondaryContainer),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text('VERIFIED VENDOR',
                            style: CnText.monoCustom(
                                size: 11,
                                line: 16,
                                tracking: 0.24,
                                color: CnColors.primaryContainer)),
                        const SizedBox(height: 6),
                        Semantics(
                          header: true,
                          child: Text('YOU ARE\nAPPROVED.',
                              textAlign: TextAlign.center,
                              style: CnText.antonCustom(
                                  size: 56,
                                  line: 54,
                                  color: CnColors.primaryContainer)),
                        ),
                        const SizedBox(height: 10),
                        Text('You can now list surplus food.',
                            textAlign: TextAlign.center,
                            style: CnText.titleSm.copyWith(
                                color: CnColors.primaryContainer,
                                fontWeight: FontWeight.w600)),
                        if (shop != null) ...[
                          const SizedBox(height: 4),
                          Text(shop.name,
                              textAlign: TextAlign.center,
                              style: CnText.labelMd.copyWith(
                                  color: CnColors.primaryContainer,
                                  fontWeight: FontWeight.w400)),
                        ],
                        if (shop?.approvalMessage != null) ...[
                          const SizedBox(height: 6),
                          Text(shop!.approvalMessage!,
                              textAlign: TextAlign.center,
                              style: CnText.bodyMd
                                  .copyWith(color: CnColors.primaryContainer)),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                    CnSpace.margin, CnSpace.lg, CnSpace.margin, CnSpace.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text('WHAT YOU CAN DO RIGHT NOW',
                          style: CnText.antonCustom(
                              size: 26,
                              line: 30,
                              color: CnColors.primaryContainer)),
                    ),
                    const SizedBox(height: CnSpace.md),
                    for (var i = 0; i < steps.length; i++)
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: 1),
                        duration: Duration(milliseconds: 350 + i * 120),
                        curve: Curves.easeOut,
                        builder: (context, v, child) => Opacity(
                          opacity: v,
                          child: Transform.translate(
                              offset: Offset(0, 12 * (1 - v)), child: child),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: Row(
                            children: [
                              Container(
                                width: 46,
                                height: 46,
                                decoration: const BoxDecoration(
                                    color: CnColors.surfaceContainerLow,
                                    shape: BoxShape.circle),
                                child: Icon(steps[i].$1,
                                    size: 24, color: CnColors.primaryContainer),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Text(steps[i].$2,
                                    style: CnText.bodyLg.copyWith(
                                        color: CnColors.primaryContainer,
                                        fontWeight: FontWeight.w500)),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                    CnSpace.margin, 0, CnSpace.margin, CnSpace.md),
                child: CnButton.dark(
                  label: 'Go to my dashboard',
                  onPressed: done,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
