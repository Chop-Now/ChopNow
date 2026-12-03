import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/providers/platform_settings_provider.dart';
import '../../../core/providers/rider_provider.dart';
import '../../../core/utils/app_links.dart';
import '../../../core/utils/order_helpers.dart' show Json;
import '../../../core/utils/rider_delivery.dart';
import '../../../core/utils/vendor_dashboard.dart' show groupedNumber;
import '../../../ui/cn_tokens.dart';
import '../../../ui/widgets/cn_banner.dart';
import '../../../ui/widgets/cn_button.dart';
import '../../profile/account_kit.dart';
import '../rider_kit.dart';

/// Stitch flow 10B: "New Delivery Request". A countdown, what it pays, where
/// from and to, then Accept or Decline.
class RiderRequestScreen extends ConsumerStatefulWidget {
  const RiderRequestScreen({super.key, required this.deliveryId, this.showTiles = true, this.seconds = kRequestSeconds});

  final String deliveryId;
  final bool showTiles;
  final int seconds;

  @override
  ConsumerState<RiderRequestScreen> createState() => _RiderRequestState();
}

class _RiderRequestState extends ConsumerState<RiderRequestScreen> {
  late int _left = widget.seconds;
  Timer? _timer;
  bool _busy = false;
  String? _problem;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _left--);
      if (_left <= 0) _let(go: true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// Lets the request go (declined or timed out) and returns to the rider home.
  void _let({bool go = true}) {
    _timer?.cancel();
    ref.read(declinedRequestsProvider.notifier).update((s) => {...s, widget.deliveryId});
    if (go && mounted) context.canPop() ? context.pop() : context.go('/rider/dashboard');
  }

  Future<void> _accept() async {
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      await ref.read(riderDeliveryServiceProvider).assign(widget.deliveryId);
      _timer?.cancel();
      HapticFeedback.heavyImpact();
      ref.invalidate(riderDeliveriesProvider);
      ref.invalidate(availableDeliveriesProvider);
      if (mounted) context.go('/rider/deliveries/${widget.deliveryId}');
    } on ApiException catch (e) {
      // Someone else was quicker, or the order was cancelled: say so plainly.
      if (mounted) {
        setState(() => _problem = e.message);
        ref.invalidate(availableDeliveriesProvider);
      }
    } catch (_) {
      if (mounted) setState(() => _problem = "We couldn't accept this request. Please try again.");
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(availableDeliveriesProvider);
    Json? d;
    for (final x in list.valueOrNull ?? const <Json>[]) {
      if (idOf(x) == widget.deliveryId) d = x;
    }
    final help = ref.watch(platformSettingsProvider).valueOrNull?.courierHelpPhone ?? '';

    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          _Bar(onBack: () => _let(), help: help),
          Expanded(
            child: list.isLoading && d == null
                ? const Center(child: CircularProgressIndicator(color: CnColors.primaryContainer))
                : d == null
                    ? _Gone(onBack: () => context.canPop() ? context.pop() : context.go('/rider/dashboard'))
                    : _Body(delivery: d, left: _left, total: widget.seconds, busy: _busy, problem: _problem, showTiles: widget.showTiles, onAccept: _accept, onDecline: () => _let()),
          ),
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.onBack, required this.help});

  final VoidCallback onBack;
  final String help;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(color: CnColors.surface, boxShadow: [BoxShadow(color: Color(0x0A000000), offset: Offset(0, 1), blurRadius: 8)]),
        child: SafeArea(
          bottom: false,
          child: SizedBox(
            height: 56,
            child: Row(
              children: [
                Semantics(
                  button: true,
                  label: 'Go back',
                  excludeSemantics: true,
                  onTap: onBack,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onBack,
                    child: const SizedBox(width: 56, height: 56, child: Icon(Symbols.arrow_back, size: 24, color: CnColors.primary)),
                  ),
                ),
                Expanded(child: Text('New Delivery Request', style: CnText.headlineMd.copyWith(color: CnColors.primary))),
                if (help.isNotEmpty)
                  Semantics(
                    button: true,
                    label: 'Helpline',
                    excludeSemantics: true,
                    onTap: () => AppLinks.open('tel:${help.replaceAll(' ', '')}'),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => AppLinks.open('tel:${help.replaceAll(' ', '')}'),
                      child: const SizedBox(width: 56, height: 56, child: Icon(Symbols.support_agent, size: 24, color: CnColors.primary)),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
}

class _Gone extends StatelessWidget {
  const _Gone({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(CnSpace.margin),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Symbols.person_off, size: 48, color: CnColors.outline),
              const SizedBox(height: 12),
              Text('This request is no longer available', textAlign: TextAlign.center, style: CnText.headlineMd.copyWith(color: CnColors.primary)),
              const SizedBox(height: 6),
              Text('Another rider may have taken it.', textAlign: TextAlign.center, style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
              const SizedBox(height: 16),
              CnButton.filled(label: 'Back to home', expand: false, onPressed: onBack),
            ],
          ),
        ),
      );
}

class _Body extends StatelessWidget {
  const _Body({
    required this.delivery,
    required this.left,
    required this.total,
    required this.busy,
    required this.problem,
    required this.showTiles,
    required this.onAccept,
    required this.onDecline,
  });

  final Json delivery;
  final int left;
  final int total;
  final bool busy;
  final String? problem;
  final bool showTiles;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    final a = pickupPoint(delivery), b = dropoffPoint(delivery);
    final km = delivery['distance'] is num && (delivery['distance'] as num) > 0
        ? delivery['distance'] as num
        : (a != null && b != null ? haversineKm(a, b) : null);
    final secs = left.clamp(0, total);
    return ListView(
      padding: const EdgeInsets.fromLTRB(CnSpace.margin, CnSpace.md, CnSpace.margin, CnSpace.xl),
      children: [
        if (a != null || b != null)
          RiderMap(
            pins: [
              if (a != null) MapPin(a[0], a[1], Symbols.storefront, color: CnColors.forest),
              if (b != null) MapPin(b[0], b[1], Symbols.home_pin, color: CnColors.orange),
            ],
            line: true,
            height: 180,
            showTiles: showTiles,
            semanticLabel: 'Map from pickup to drop-off',
          ),
        const SizedBox(height: CnSpace.md),
        AccountCard(
          color: CnColors.forest,
          radius: CnRadius.lg,
          padding: const EdgeInsets.all(CnSpace.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text('New Request!', style: CnText.headlineMd.copyWith(color: CnColors.sunnyYellow))),
                  Semantics(
                    label: '$secs seconds left to answer',
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: CnColors.primaryContainer, borderRadius: BorderRadius.circular(CnRadius.full)),
                      child: Text('$secs sec', style: CnText.labelMd.copyWith(color: CnColors.onPrimary)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(CnRadius.full),
                child: LinearProgressIndicator(
                  value: total == 0 ? 0 : secs / total,
                  minHeight: 6,
                  backgroundColor: CnColors.primaryContainer,
                  valueColor: const AlwaysStoppedAnimation(CnColors.sunnyYellow),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Flexible(child: Text(groupedNumber(feeOf(delivery)), maxLines: 1, overflow: TextOverflow.ellipsis, style: CnText.displayLg.copyWith(color: CnColors.onPrimary))),
                  const SizedBox(width: 8),
                  Padding(padding: const EdgeInsets.only(bottom: 6), child: Text('RWF', style: CnText.labelLg.copyWith(color: CnColors.onPrimaryContainer))),
                ],
              ),
              Text('Estimated Earnings', style: CnText.labelMd.copyWith(color: CnColors.onPrimaryContainer, fontWeight: FontWeight.w400)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        AccountCard(
          padding: const EdgeInsets.all(CnSpace.md),
          child: Column(
            children: [
              _Point(icon: Symbols.storefront, label: 'Pickup Vendor', title: vendorName(delivery), sub: pickupAddress(delivery)),
              const Divider(height: 24),
              _Point(icon: Symbols.location_on, label: 'Delivery Area', title: areaOf(dropoffAddress(delivery)), sub: dropoffAddress(delivery)),
              if (km != null) ...[
                const Divider(height: 24),
                _Point(icon: Symbols.route, label: 'Distance', title: distanceLabel(km), sub: minutesLabel(delivery['estimatedDuration'] is num ? delivery['estimatedDuration'] as num : estimateMinutes(km.toDouble()))),
              ],
            ],
          ),
        ),
        if (problem != null) ...[
          const SizedBox(height: 12),
          CnBanner.error(problem!),
        ],
        const SizedBox(height: CnSpace.lg),
        CnButton.cta(label: 'Accept', trailing: Symbols.arrow_forward, loading: busy, onPressed: busy ? null : onAccept),
        const SizedBox(height: 4),
        Center(child: CnButton.text(label: 'Decline', color: CnColors.error, expand: false, onPressed: busy ? null : onDecline)),
      ],
    );
  }
}

class _Point extends StatelessWidget {
  const _Point({required this.icon, required this.label, required this.title, required this.sub});

  final IconData icon;
  final String label;
  final String title;
  final String sub;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22, color: CnColors.primaryContainer),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant)),
                Text(title, style: CnText.bodySemibold.copyWith(color: CnColors.primary)),
                if (sub.isNotEmpty && sub != title)
                  Text(sub, style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
              ],
            ),
          ),
        ],
      );
}
