import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/models/business_model.dart';
import '../../../core/providers/business_provider.dart';
import '../../../core/utils/vendor_verification.dart';
import '../../../ui/cn_tokens.dart';
import '../../../ui/widgets/cn_button.dart';
import '../../profile/account_kit.dart';
import 'verification_kit.dart';
import 'verification_state.dart';

/// Stitch flow 9A: what happens after the application is sent. Waiting
/// ("Application pending review") or not approved ("Action required").
class ApplicationStatusScreen extends ConsumerWidget {
  const ApplicationStatusScreen({super.key, this.clock = DateTime.now});

  final DateTime Function() clock;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shop = ref.watch(myShopProvider);
    return Scaffold(
      backgroundColor: CnColors.surface,
      body: shop.when(
        loading: () => const Center(child: CircularProgressIndicator(color: CnColors.primaryContainer)),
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
            WidgetsBinding.instance.addPostFrameCallback((_) => context.go('/business/verify'));
            return const SizedBox.shrink();
          }
          switch (stageOf(b)) {
            case VerificationStage.approved:
              WidgetsBinding.instance.addPostFrameCallback((_) => context.go('/business/dashboard'));
              return const SizedBox.shrink();
            case VerificationStage.details:
              WidgetsBinding.instance.addPostFrameCallback((_) => context.go('/business/verify'));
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
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(CnSpace.margin, CnSpace.sm, CnSpace.margin, CnSpace.xl),
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Application Status',
                    style: CnText.titleSm.copyWith(color: CnColors.primary)),
              ),
              Semantics(
                button: true,
                label: 'Close and return to home',
                excludeSemantics: true,
                onTap: () => goToCustomerApp(context, ref),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => goToCustomerApp(context, ref),
                  child: const SizedBox(
                    width: 48,
                    height: 48,
                    child: Icon(Symbols.close, size: 24, color: CnColors.primary),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: CnSpace.lg),
          const Center(
            child: _PulseIcon(icon: Symbols.hourglass_top),
          ),
          const SizedBox(height: CnSpace.lg),
          Center(
            child: Text('APPLICATION UNDER REVIEW',
                style: CnText.labelSm.copyWith(color: CnColors.secondary)),
          ),
          const SizedBox(height: 6),
          Text('APPLICATION PENDING REVIEW',
              textAlign: TextAlign.center,
              style: CnText.headlineLg.copyWith(color: CnColors.primary)),
          const SizedBox(height: 8),
          Text('We will notify you in the app once reviewed.',
              textAlign: TextAlign.center,
              style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
          const SizedBox(height: CnSpace.lg),
          AccountCard(
            color: CnColors.surfaceContainerLow,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('Reference ID',
                        style: CnText.labelMd.copyWith(
                            color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text('#${applicationReference(shop.id)}',
                          textAlign: TextAlign.end,
                          style: CnText.bodySemibold.copyWith(color: CnColors.primary)),
                    ),
                  ],
                ),
                const Divider(height: 24),
                Row(
                  children: [
                    const Icon(Symbols.storefront, size: 20, color: CnColors.primaryContainer),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(shop.name,
                          style: CnText.titleSm.copyWith(color: CnColors.onSurface)),
                    ),
                  ],
                ),
                if (shop.address != null && shop.address!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Symbols.location_on, size: 16, color: CnColors.onSurfaceVariant),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(shop.address!,
                            style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
                      ),
                    ],
                  ),
                ],
                if (sent != null) ...[
                  const SizedBox(height: 6),
                  Text(submittedLabel(sent, now),
                      style: CnText.labelMd.copyWith(
                          color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                ],
              ],
            ),
          ),
          const SizedBox(height: CnSpace.lg),
          CnButton.filled(
            label: 'Back to home',
            onPressed: () => goToCustomerApp(context, ref),
          ),
          const SizedBox(height: CnSpace.md),
          const SupportLine(),
        ],
      ),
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
        const AccountTopBar(title: 'Application Status', fallback: '/home'),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(CnSpace.margin, CnSpace.lg, CnSpace.margin, CnSpace.xl),
            children: [
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: CnColors.errorContainer,
                    borderRadius: BorderRadius.circular(CnRadius.full),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Symbols.warning, size: 16, color: CnColors.onErrorContainer),
                      const SizedBox(width: 6),
                      Text('ACTION REQUIRED',
                          style: CnText.labelSm.copyWith(color: CnColors.onErrorContainer)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: CnSpace.md),
              Text(asksForInfo ? 'We need a little more' : 'Application not approved',
                  textAlign: TextAlign.center,
                  style: CnText.headlineLg.copyWith(color: CnColors.primary)),
              const SizedBox(height: 8),
              Text(
                asksForInfo
                    ? 'ChopNow needs more information before approving your business.'
                    : "We couldn't verify your business documents with the files provided.",
                textAlign: TextAlign.center,
                style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
              ),
              if (reason != null) ...[
                const SizedBox(height: CnSpace.lg),
                AccountCard(
                  color: CnColors.surfaceContainerLow,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            alignment: Alignment.center,
                            decoration: const BoxDecoration(
                                color: CnColors.forest, shape: BoxShape.circle),
                            child: Text('CK',
                                style: CnText.labelMd.copyWith(color: CnColors.sunnyYellow)),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Message from reviewer',
                                    style: CnText.labelMd.copyWith(color: CnColors.primary)),
                                Text('ChopNow Compliance • Ref #${applicationReference(shop.id)}',
                                    style: CnText.labelSm.copyWith(
                                        color: CnColors.onSurfaceVariant,
                                        fontWeight: FontWeight.w500)),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text('“$reason”',
                          style: CnText.bodyMd.copyWith(
                              color: CnColors.onSurface, fontStyle: FontStyle.italic)),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: CnSpace.md),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Symbols.check_circle, size: 18, color: CnColors.primaryContainer, fill: 1),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Your business details and store information are saved. Only re-upload the requested document.',
                      style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: CnSpace.lg),
              CnButton.filled(
                label: 'Update my details',
                trailing: Symbols.arrow_forward,
                onPressed: () => context.go('/business/verify'),
              ),
              const SizedBox(height: CnSpace.md),
              const SupportLine(prefix: 'Need assistance?'),
            ],
          ),
        ),
      ],
    );
  }
}

/// The hourglass in a softly pulsing ring.
class _PulseIcon extends StatefulWidget {
  const _PulseIcon({required this.icon});

  final IconData icon;

  @override
  State<_PulseIcon> createState() => _PulseIconState();
}

class _PulseIconState extends State<_PulseIcon> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.of(context).disableAnimations;
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        final t = reduce ? 0.0 : _c.value;
        return Container(
          width: 112 + 8 * t,
          height: 112 + 8 * t,
          decoration: BoxDecoration(
            color: CnColors.secondaryContainer.withValues(alpha: 0.25 + 0.1 * t),
            shape: BoxShape.circle,
          ),
          child: child,
        );
      },
      child: Center(
        child: Container(
          width: 80,
          height: 80,
          decoration: const BoxDecoration(color: CnColors.forest, shape: BoxShape.circle),
          child: Icon(widget.icon, size: 40, color: CnColors.sunnyYellow),
        ),
      ),
    );
  }
}

/// Stitch flow 9A: "You are approved". Shown once, then on to the dashboard.
class VendorApprovedScreen extends ConsumerWidget {
  const VendorApprovedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shop = ref.watch(myShopProvider).valueOrNull;
    final type = shopTypeLabelFor(shop?.type);
    final area = shop?.address?.split(',').first.trim();
    const steps = [
      ('Create your first surplus batch', 'Set rescue prices, quantities, and daily pickup windows.'),
      ('Set up your store hours & pickup location', 'Confirm where customers can collect surplus orders.'),
      ('Receive and verify customer orders', 'Simply hand over reserved items to customers on arrival.'),
    ];

    Future<void> done() async {
      if (shop != null) await markApprovalSeen(shop.id);
      if (context.mounted) context.go('/business/dashboard');
    }

    return Scaffold(
      backgroundColor: CnColors.forest,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(CnSpace.margin, CnSpace.lg, CnSpace.margin, CnSpace.xl),
          children: [
            Text('ChopNow Vendor',
                textAlign: TextAlign.center,
                style: CnText.titleSm.copyWith(color: CnColors.sunnyYellow)),
            const SizedBox(height: CnSpace.lg),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.6, end: 1),
              duration: const Duration(milliseconds: 500),
              curve: Curves.elasticOut,
              builder: (context, v, child) => Transform.scale(scale: v, child: child),
              child: Center(
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: const BoxDecoration(
                      color: CnColors.secondaryContainer, shape: BoxShape.circle),
                  child: const Icon(Symbols.check_circle, size: 56, color: CnColors.primary, fill: 1),
                ),
              ),
            ),
            const SizedBox(height: CnSpace.md),
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: CnColors.onPrimary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(CnRadius.full),
                ),
                child: Text('VERIFIED VENDOR',
                    style: CnText.labelSm.copyWith(color: CnColors.sunnyYellow)),
              ),
            ),
            const SizedBox(height: CnSpace.md),
            Text('YOU ARE APPROVED',
                textAlign: TextAlign.center,
                style: CnText.displayMd.copyWith(color: CnColors.onPrimary)),
            const SizedBox(height: 4),
            Text('You can now list surplus food',
                textAlign: TextAlign.center,
                style: CnText.bodyLg.copyWith(color: CnColors.onPrimaryContainer)),
            if (shop?.approvalMessage != null) ...[
              const SizedBox(height: 8),
              Text(shop!.approvalMessage!,
                  textAlign: TextAlign.center,
                  style: CnText.bodyMd.copyWith(color: CnColors.onPrimaryContainer)),
            ],
            const SizedBox(height: CnSpace.lg),
            AccountCard(
              color: CnColors.onPrimary.withValues(alpha: 0.08),
              shadow: const [],
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: const BoxDecoration(
                        color: CnColors.secondaryContainer, shape: BoxShape.circle),
                    child: Icon(shopTypeIcon(shop?.type ?? ''), size: 24, color: CnColors.primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Ready to rescue',
                            style: CnText.labelSm.copyWith(color: CnColors.sunnyYellow)),
                        Text(shop?.name ?? 'Your business',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: CnText.titleSm.copyWith(color: CnColors.onPrimary)),
                        Text(area == null || area.isEmpty ? type : '$type • $area',
                            style: CnText.labelMd.copyWith(
                                color: CnColors.onPrimaryContainer, fontWeight: FontWeight.w400)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: CnSpace.lg),
            Row(
              children: [
                const Icon(Symbols.bolt, size: 20, color: CnColors.sunnyYellow),
                const SizedBox(width: 6),
                Expanded(
                  child: Text('What you can do right now:',
                      style: CnText.titleSm.copyWith(color: CnColors.onPrimary)),
                ),
              ],
            ),
            const SizedBox(height: CnSpace.sm),
            for (var i = 0; i < steps.length; i++)
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: Duration(milliseconds: 350 + i * 120),
                curve: Curves.easeOut,
                builder: (context, v, child) => Opacity(
                  opacity: v,
                  child: Transform.translate(offset: Offset(0, 12 * (1 - v)), child: child),
                ),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                            color: CnColors.sunnyYellow, shape: BoxShape.circle),
                        child: Text('${i + 1}',
                            style: CnText.labelMd.copyWith(color: CnColors.ink)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(steps[i].$1,
                                style: CnText.bodySemibold.copyWith(color: CnColors.onPrimary)),
                            Text(steps[i].$2,
                                style: CnText.bodyMd.copyWith(color: CnColors.onPrimaryContainer)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: CnSpace.md),
            CnButton.filled(
              label: 'Go to my dashboard',
              trailing: Symbols.arrow_forward,
              onPressed: done,
            ),
          ],
        ),
      ),
    );
  }
}
