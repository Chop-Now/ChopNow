import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_endpoints.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/providers/platform_settings_provider.dart';
import '../../../core/providers/rider_provider.dart';
import '../../../core/utils/app_links.dart';
import '../../../core/utils/order_helpers.dart' show Json;
import '../../../core/utils/rider_delivery.dart';
import '../../../core/utils/vendor_dashboard.dart' show groupedNumber;
import '../../../core/utils/vendor_order_view.dart' show packLines, customerNote;
import '../../../ui/cn_tokens.dart';
import '../../../ui/widgets/cn_banner.dart';
import '../../../ui/widgets/cn_button.dart';
import '../../profile/account_kit.dart';
import '../rider_kit.dart';

/// Takes the proof-of-delivery photo; returns its path or null. Replaceable in tests.
typedef ProofPicker = Future<String?> Function();

final riderProofPickerProvider = Provider<ProofPicker>((ref) {
  return () async => (await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 80, maxWidth: 1600))?.path;
});

/// Uploads the proof photo to a delivery. Replaceable in tests.
typedef ProofUploader = Future<void> Function(String deliveryId, String path);

final riderProofUploaderProvider = Provider<ProofUploader>((ref) {
  return (id, path) async {
    final form = FormData.fromMap({'photo': await MultipartFile.fromFile(path, filename: path.split(RegExp(r'[\\/]')).last)});
    await ApiClient.instance.post(AppEndpoints.deliveryProof(id), data: form);
  };
});

/// Stitch flow 10B: one delivery from "Navigate to Pickup" to "Delivery
/// complete". Which page shows follows the server's status plus the rider's
/// own "Arrived" taps.
class RiderDeliveryScreen extends ConsumerStatefulWidget {
  const RiderDeliveryScreen({super.key, required this.deliveryId, this.showTiles = true, this.trackEvery = const Duration(seconds: 15)});

  final String deliveryId;
  final bool showTiles;
  final Duration trackEvery;

  @override
  ConsumerState<RiderDeliveryScreen> createState() => _RiderDeliveryState();
}

class _RiderDeliveryState extends ConsumerState<RiderDeliveryScreen> {
  bool _arrivedPickup = false;
  bool _arrivedCustomer = false;
  final _checked = <int>{};
  String? _proofPath;
  bool _busy = false;
  String? _problem;
  bool _trackingFailed = false;
  ({double lat, double lng})? _pos;
  DateTime? _lastSent;
  StreamSubscription<({double lat, double lng})>? _sub;

  @override
  void initState() {
    super.initState();
    _startTracking();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  void _startTracking() {
    try {
      _sub = ref.read(riderPositionStreamProvider)().listen(
        (p) {
          if (!mounted) return;
          setState(() {
            _pos = p;
            _trackingFailed = false;
          });
          final now = DateTime.now();
          if (_lastSent == null || now.difference(_lastSent!) >= widget.trackEvery) {
            _lastSent = now;
            ref.read(riderDeliveryServiceProvider).postLocation(widget.deliveryId, p.lat, p.lng).catchError((_) {});
          }
        },
        onError: (_) {
          if (mounted) setState(() => _trackingFailed = true);
        },
      );
    } catch (_) {
      _trackingFailed = true;
    }
  }

  void _leave() => context.canPop() ? context.pop() : context.go('/rider/dashboard');

  Future<void> _call(String? phone) async {
    if (phone != null) await AppLinks.open('tel:${phone.replaceAll(' ', '')}');
  }

  Future<void> _status(List<String> steps) async {
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      final svc = ref.read(riderDeliveryServiceProvider);
      for (final s in steps) {
        await svc.setStatus(widget.deliveryId, s);
      }
      HapticFeedback.mediumImpact();
      ref.invalidate(riderDeliveriesProvider);
      ref.invalidate(riderDeliveryProvider(widget.deliveryId));
    } on ApiException catch (e) {
      if (mounted) setState(() => _problem = e.message);
    } catch (_) {
      if (mounted) setState(() => _problem = "We couldn't update the delivery. Please check your connection and try again.");
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _complete(Json d) async {
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      // The proof photo is optional: a failed upload must never block the handover.
      final path = _proofPath;
      if (path != null) {
        try {
          await ref.read(riderProofUploaderProvider)(widget.deliveryId, path);
        } catch (_) {}
      }
      await ref.read(riderDeliveryServiceProvider).setStatus(widget.deliveryId, 'delivered');
      HapticFeedback.heavyImpact();
      ref.invalidate(riderDeliveriesProvider);
      ref.invalidate(riderDeliveryProvider(widget.deliveryId));
      ref.invalidate(riderEarningsProvider);
    } on ApiException catch (e) {
      if (mounted) setState(() => _problem = e.message);
    } catch (_) {
      if (mounted) setState(() => _problem = "We couldn't complete the delivery. Please try again.");
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _takeProof() async {
    try {
      final p = await ref.read(riderProofPickerProvider)();
      if (p != null && mounted) setState(() => _proofPath = p);
    } catch (_) {
      if (mounted) setState(() => _problem = "We couldn't open the camera. You can still complete the delivery without a photo.");
    }
  }

  Future<void> _pickedUp(Json d, List<PackLineLite> lines) async {
    if (_checked.length < lines.length) {
      final yes = await showDialog<bool>(
        context: context,
        useRootNavigator: false,
        builder: (ctx) => AlertDialog(
          backgroundColor: CnColors.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CnRadius.lg)),
          title: Text('CHECK EVERYTHING FIRST?', style: CnText.antonCustom(size: 26, line: 28, color: CnColors.primaryContainer)),
          content: Text('${lines.length - _checked.length} item${lines.length - _checked.length == 1 ? '' : 's'} not checked yet. Start the delivery anyway?',
              style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('Keep checking', style: CnText.labelLg.copyWith(color: CnColors.primary))),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text('Start delivery', style: CnText.labelLg.copyWith(color: CnColors.primaryContainer))),
          ],
        ),
      );
      if (yes != true) return;
    }
    // The server moves a delivery one step at a time: picked up, then on the way.
    await _status(statusOfDelivery(d) == 'assigned' ? ['picked_up', 'in_transit'] : ['in_transit']);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(riderDeliveryProvider(widget.deliveryId));
    return Scaffold(
      backgroundColor: CnColors.surface,
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator(color: CnColors.primaryContainer)),
        error: (_, __) => _Message(title: "We couldn't load this delivery", action: 'Try again', onAction: () => ref.invalidate(riderDeliveriesProvider), onBack: _leave),
        data: (d) => d == null
            ? _Message(title: "We couldn't find this delivery", action: 'Back to home', onAction: _leave, onBack: _leave)
            : _stage(d),
      ),
    );
  }

  Widget _stage(Json d) {
    final stage = stageOfDelivery(d, arrivedAtPickup: _arrivedPickup, arrivedAtCustomer: _arrivedCustomer);
    final order = ref.watch(riderOrderProvider(orderIdOf(d))).valueOrNull;
    final lines = [for (final l in order == null ? const [] : packLines(order)) PackLineLite(l.title, l.quantity, l.category)];
    final help = ref.watch(platformSettingsProvider).valueOrNull?.courierHelpPhone ?? '';
    final pickup = pickupPoint(d), drop = dropoffPoint(d);
    final here = _pos == null ? null : [_pos!.lng, _pos!.lat];

    String travel(List<double>? target) {
      final base = (here != null && target != null) ? haversineKm(here, target) : (d['distance'] is num ? (d['distance'] as num).toDouble() : null);
      if (base == null || base <= 0) return '';
      return '${minutesLabel(estimateMinutes(base))} • ${distanceLabel(base)}';
    }

    switch (stage) {
      case RiderStage.toPickup:
        return _Nav(
          title: 'Navigate to Pickup',
          heading: 'Navigating to Pickup',
          summary: travel(pickup),
          pins: [if (here != null) MapPin(here[0], here[1], Symbols.two_wheeler, color: CnColors.forest), if (pickup != null) MapPin(pickup[0], pickup[1], Symbols.storefront, color: CnColors.orange)],
          showTiles: widget.showTiles,
          help: help,
          banner: _trackingFailed,
          problem: _problem,
          onBack: _leave,
          target: pickup,
          cta: 'Arrived at pickup',
          onCta: () => setState(() => _arrivedPickup = true),
          busy: _busy,
          children: [
            _PlaceCard(icon: Symbols.storefront, badge: 'Verified Bakery', title: vendorName(d), address: pickupAddress(d), phone: vendorPhone(d), onCall: () => _call(vendorPhone(d)), mapTarget: pickup),
            const SizedBox(height: 12),
            AccountCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    const Icon(Symbols.shopping_bag, size: 22, color: CnColors.primaryContainer),
                    const SizedBox(width: 8),
                    Expanded(child: Text('Order ${orderNumberOfDelivery(d)}', style: CnText.titleSm.copyWith(color: CnColors.primary))),
                    if (lines.isNotEmpty) Text('${lines.fold<int>(0, (a, l) => a + l.quantity)} items', style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant)),
                  ]),
                  if (lines.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text([for (final l in lines) '${l.quantity}x ${l.title}'].join(', '), style: CnText.bodyMd.copyWith(color: CnColors.onSurface)),
                  ],
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Symbols.info, size: 18, color: CnColors.onSurfaceVariant),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text('Pickup Protocol: show order ${orderNumberOfDelivery(d)} to the staff at the counter.',
                            style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        );

      case RiderStage.atPickup:
        return _Page(
          title: 'Confirm Pickup',
          onBack: () => setState(() => _arrivedPickup = false),
          help: help,
          banner: _trackingFailed,
          children: [
            AccountCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Expanded(child: Text('Order ${orderNumberOfDelivery(d)}', style: CnText.headlineMd.copyWith(color: CnColors.primary))),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(color: CnColors.primaryFixed, borderRadius: BorderRadius.circular(CnRadius.full)),
                      child: Text('Ready Now', style: CnText.labelSm.copyWith(color: CnColors.onPrimaryFixedVariant)),
                    ),
                  ]),
                  const SizedBox(height: 8),
                  Text(vendorName(d), style: CnText.bodySemibold.copyWith(color: CnColors.primary)),
                  Text(pickupAddress(d), style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                  const SizedBox(height: 6),
                  Text('Customer: ${recipientName(d).split(' ').first}', style: CnText.labelMd.copyWith(color: CnColors.onSurface)),
                ],
              ),
            ),
            const SizedBox(height: CnSpace.md),
            Row(children: [
              Expanded(child: Text('Item Checklist', style: CnText.headlineMd.copyWith(color: CnColors.primary))),
              Text('${_checked.length} of ${lines.length} items checked', style: CnText.labelMd.copyWith(color: CnColors.secondary)),
            ]),
            Text('Tap to inspect and confirm', style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
            const SizedBox(height: 8),
            if (lines.isEmpty)
              AccountCard(color: CnColors.surfaceContainerLow, child: Text('Check the bag against the order, then start the delivery.', style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)))
            else
              for (final (i, l) in lines.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _Check(
                    line: l,
                    checked: _checked.contains(i),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _checked.contains(i) ? _checked.remove(i) : _checked.add(i));
                    },
                  ),
                ),
            if (_problem != null) ...[const SizedBox(height: 8), CnBanner.error(_problem!)],
            const SizedBox(height: CnSpace.md),
            CnButton.cta(label: 'Picked up & Start Delivery', trailing: Symbols.arrow_forward, loading: _busy, onPressed: _busy ? null : () => _pickedUp(d, lines)),
            const SizedBox(height: 8),
            Center(child: Text('Customer gets live GPS tracking immediately', style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400))),
          ],
        );

      case RiderStage.toCustomer:
        final note = order == null ? dropoffNote(d) : (customerNote(order) ?? dropoffNote(d));
        return _Nav(
          title: 'Navigate to Customer',
          heading: 'ON ROUTE TO CUSTOMER',
          summary: travel(drop),
          pins: [if (here != null) MapPin(here[0], here[1], Symbols.two_wheeler, color: CnColors.forest), if (drop != null) MapPin(drop[0], drop[1], Symbols.home_pin, color: CnColors.orange)],
          showTiles: widget.showTiles,
          help: help,
          banner: _trackingFailed,
          problem: _problem,
          onBack: _leave,
          target: drop,
          cta: 'Arrived at customer',
          onCta: () => setState(() => _arrivedCustomer = true),
          busy: _busy,
          children: [
            AccountCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Container(
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(color: CnColors.forest, shape: BoxShape.circle),
                      child: Text(recipientName(d).isEmpty ? '?' : recipientName(d)[0].toUpperCase(), style: CnText.titleSm.copyWith(color: CnColors.onPrimary)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(recipientName(d), style: CnText.titleSm.copyWith(color: CnColors.primary)),
                        Text('Customer', style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                      ]),
                    ),
                    if (recipientPhone(d) != null)
                      Semantics(
                        button: true,
                        label: 'Send SMS to customer',
                        excludeSemantics: true,
                        onTap: () => AppLinks.open('sms:${recipientPhone(d)!.replaceAll(' ', '')}'),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => AppLinks.open('sms:${recipientPhone(d)!.replaceAll(' ', '')}'),
                          child: const SizedBox(width: 48, height: 48, child: Icon(Symbols.chat, size: 22, color: CnColors.primaryContainer)),
                        ),
                      ),
                  ]),
                  const Divider(height: 24),
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Icon(Symbols.pin_drop, size: 22, color: CnColors.primaryContainer),
                    const SizedBox(width: 10),
                    Expanded(child: Text(dropoffAddress(d), style: CnText.bodyMd.copyWith(color: CnColors.onSurface))),
                  ]),
                  if (note != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: CnColors.secondaryFixed.withValues(alpha: 0.5), borderRadius: BorderRadius.circular(CnRadius.base)),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Icon(Symbols.sticky_note_2, size: 20, color: CnColors.primaryContainer),
                        const SizedBox(width: 8),
                        Expanded(child: Text('Customer Note: “$note”', style: CnText.labelMd.copyWith(color: CnColors.onSurface, fontWeight: FontWeight.w400))),
                      ]),
                    ),
                  ],
                  if (recipientPhone(d) != null) ...[
                    const SizedBox(height: 8),
                    CnButton.outlined(label: 'Call customer (${recipientPhone(d)})', leading: Symbols.phone_in_talk, height: 48, onPressed: () => _call(recipientPhone(d))),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: CnColors.primaryFixed.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(CnRadius.lg)),
              child: Row(children: [
                const Icon(Symbols.payments, size: 22, color: CnColors.primaryContainer),
                const SizedBox(width: 10),
                Expanded(child: Text('Delivery payout', style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant))),
                Flexible(
                  child: Text('Earn ${groupedNumber(feeOf(d))} RWF',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CnText.titleSm.copyWith(color: CnColors.primary)),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('upon completed dropoff', style: CnText.labelSm.copyWith(color: CnColors.onSurfaceVariant)),
            ),
          ],
        );

      case RiderStage.atCustomer:
        return _Page(
          title: 'Complete Delivery',
          onBack: () => setState(() => _arrivedCustomer = false),
          help: help,
          banner: _trackingFailed,
          children: [
            Row(children: [
              Expanded(child: Text('Deliver to ${recipientName(d).split(' ').first}', style: CnText.displayMd.copyWith(color: CnColors.primary))),
              if (recipientPhone(d) != null)
                CnButton.text(label: 'Call ${recipientName(d).split(' ').first}', leading: Symbols.call, expand: false, onPressed: () => _call(recipientPhone(d))),
            ]),
            const SizedBox(height: 8),
            Text('Hand the order to ${recipientName(d)} and check it is the right person, then confirm below.', style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
            const SizedBox(height: CnSpace.md),
            AccountCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    const Icon(Symbols.photo_camera, size: 22, color: CnColors.primaryContainer),
                    const SizedBox(width: 8),
                    Expanded(child: Text('Proof photo', style: CnText.titleSm.copyWith(color: CnColors.primary))),
                    Text('Optional', style: CnText.labelSm.copyWith(color: CnColors.onSurfaceVariant)),
                  ]),
                  const SizedBox(height: 6),
                  Text(_proofPath == null ? 'A photo of the delivered order protects you if there is a question.' : 'Photo ready to send with the delivery.',
                      style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                  const SizedBox(height: 8),
                  CnButton.outlined(label: _proofPath == null ? 'Add photo' : 'Retake photo', leading: Symbols.add_a_photo, height: 44, expand: false, onPressed: _takeProof),
                ],
              ),
            ),
            const SizedBox(height: 12),
            AccountCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Order Summary', style: CnText.titleSm.copyWith(color: CnColors.primary)),
                  Text('${orderNumberOfDelivery(d)} • ${vendorName(d)}', style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                  const SizedBox(height: 8),
                  if (lines.isEmpty)
                    Text('Check the order with the customer.', style: CnText.bodyMd.copyWith(color: CnColors.onSurface))
                  else
                    for (final l in lines)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Text('${l.quantity}  ${l.title}', style: CnText.bodyMd.copyWith(color: CnColors.onSurface)),
                      ),
                ],
              ),
            ),
            if (_problem != null) ...[const SizedBox(height: 12), CnBanner.error(_problem!)],
            const SizedBox(height: CnSpace.lg),
            CnButton.cta(label: 'Complete delivery', trailing: Symbols.arrow_forward, loading: _busy, onPressed: _busy ? null : () => _complete(d)),
            if (help.isNotEmpty) ...[
              const SizedBox(height: 8),
              Center(
                child: CnButton.text(
                  label: "Customer doesn't answer? Call Support ($help)",
                  leading: Symbols.contact_support,
                  expand: false,
                  onPressed: () => _call(help),
                ),
              ),
            ],
          ],
        );

      case RiderStage.done:
        return _Done(delivery: d, help: help, onNext: () => context.go('/rider/dashboard'), onReceipt: () => context.go('/rider/deliveries'), onBack: _leave);

      case RiderStage.closed:
        return _Message(
          title: statusOfDelivery(d) == 'cancelled' ? 'This delivery was cancelled' : 'This delivery could not be completed',
          action: 'Back to home',
          onAction: () => context.go('/rider/dashboard'),
          onBack: _leave,
        );
    }
  }
}

/// A packing line, without depending on the vendor view type.
class PackLineLite {
  const PackLineLite(this.title, this.quantity, this.category);
  final String title;
  final int quantity;
  final String? category;
}

class _Message extends StatelessWidget {
  const _Message({required this.title, required this.action, required this.onAction, required this.onBack});

  final String title;
  final String action;
  final VoidCallback onAction;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton(tooltip: 'Go back', onPressed: onBack, icon: const Icon(Symbols.arrow_back, color: CnColors.primary)),
            ),
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(CnSpace.margin),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Symbols.local_shipping, size: 48, color: CnColors.outline),
                      const SizedBox(height: 12),
                      Text(title, textAlign: TextAlign.center, style: CnText.headlineMd.copyWith(color: CnColors.primary)),
                      const SizedBox(height: 16),
                      CnButton.filled(label: action, expand: false, onPressed: onAction),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      );
}

/// A plain page with a back arrow, a title, support, and a scrolling body.
class _Page extends StatelessWidget {
  const _Page({required this.title, required this.onBack, required this.help, required this.banner, required this.children});

  final String title;
  final VoidCallback onBack;
  final String help;
  final bool banner;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          DecoratedBox(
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
                    Expanded(child: Text(title, style: CnText.headlineMd.copyWith(color: CnColors.primary))),
                    if (help.isNotEmpty)
                      Semantics(
                        button: true,
                        label: 'Support',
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
          ),
          if (banner) const _TrackingBanner(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(CnSpace.margin, CnSpace.md, CnSpace.margin, CnSpace.xl),
              children: children,
            ),
          ),
        ],
      );
}

class _TrackingBanner extends StatelessWidget {
  const _TrackingBanner();

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        color: CnColors.errorContainer,
        padding: const EdgeInsets.symmetric(horizontal: CnSpace.margin, vertical: 10),
        child: Row(
          children: [
            const Icon(Symbols.location_off, size: 20, color: CnColors.onErrorContainer),
            const SizedBox(width: 10),
            Expanded(
              child: Text("We can't see your location, so the customer can't follow your delivery. Check your location settings.",
                  style: CnText.labelMd.copyWith(color: CnColors.onErrorContainer, fontWeight: FontWeight.w400)),
            ),
          ],
        ),
      );
}

/// A navigation page: a map, a travel summary, details, and one big button.
class _Nav extends StatelessWidget {
  const _Nav({
    required this.title,
    required this.heading,
    required this.summary,
    required this.pins,
    required this.showTiles,
    required this.help,
    required this.banner,
    required this.problem,
    required this.onBack,
    required this.target,
    required this.cta,
    required this.onCta,
    required this.busy,
    required this.children,
  });

  final String title;
  final String heading;
  final String summary;
  final List<MapPin> pins;
  final bool showTiles;
  final String help;
  final bool banner;
  final String? problem;
  final VoidCallback onBack;
  final List<double>? target;
  final String cta;
  final VoidCallback onCta;
  final bool busy;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => _Page(
        title: title,
        onBack: onBack,
        help: help,
        banner: banner,
        children: [
          if (pins.isNotEmpty) RiderMap(pins: pins, line: pins.length > 1, height: 220, showTiles: showTiles, semanticLabel: 'Map for $title'),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: CnColors.forest, borderRadius: BorderRadius.circular(CnRadius.lg)),
            child: Row(
              children: [
                const Icon(Symbols.timer, size: 22, color: CnColors.sunnyYellow),
                const SizedBox(width: 10),
                Expanded(child: Text(heading, style: CnText.labelMd.copyWith(color: CnColors.sunnyYellow))),
                if (summary.isNotEmpty) Flexible(child: Text(summary, textAlign: TextAlign.right, style: CnText.titleSm.copyWith(color: CnColors.onPrimary))),
              ],
            ),
          ),
          if (target != null)
            Align(
              alignment: Alignment.centerRight,
              child: CnButton.text(label: 'External Map', leading: Symbols.open_in_new, expand: false, onPressed: () => AppLinks.open(directionsUri(target!).toString())),
            ),
          const SizedBox(height: 8),
          ...children,
          if (problem != null) ...[const SizedBox(height: 12), CnBanner.error(problem!)],
          const SizedBox(height: CnSpace.lg),
          CnButton.cta(label: cta, trailing: Symbols.arrow_forward, loading: busy, onPressed: busy ? null : onCta),
        ],
      );
}

class _PlaceCard extends StatelessWidget {
  const _PlaceCard({required this.icon, required this.badge, required this.title, required this.address, required this.phone, required this.onCall, required this.mapTarget});

  final IconData icon;
  final String badge;
  final String title;
  final String address;
  final String? phone;
  final VoidCallback onCall;
  final List<double>? mapTarget;

  @override
  Widget build(BuildContext context) => AccountCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(color: CnColors.primaryFixed, borderRadius: BorderRadius.circular(CnRadius.full)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Symbols.verified, size: 14, fill: 1, color: CnColors.primaryContainer),
                  const SizedBox(width: 4),
                  Text(badge, style: CnText.labelSm.copyWith(color: CnColors.onPrimaryFixedVariant)),
                ]),
              ),
            ]),
            const SizedBox(height: 8),
            Text(title, style: CnText.headlineMd.copyWith(color: CnColors.primary)),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Symbols.location_on, size: 18, color: CnColors.onSurfaceVariant),
              const SizedBox(width: 6),
              Expanded(child: Text(address, style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400))),
            ]),
            if (phone != null) ...[
              const SizedBox(height: 8),
              CnButton.outlined(label: 'Call Vendor', leading: Symbols.call, height: 44, expand: false, onPressed: onCall),
            ],
          ],
        ),
      );
}

class _Check extends StatelessWidget {
  const _Check({required this.line, required this.checked, required this.onTap});

  final PackLineLite line;
  final bool checked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        checked: checked,
        label: '${line.quantity}x ${line.title}',
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            constraints: const BoxConstraints(minHeight: 64),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: checked ? CnColors.primaryFixed.withValues(alpha: 0.7) : CnColors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(CnRadius.lg),
              boxShadow: CnShadow.sm,
            ),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: checked ? CnColors.primaryContainer : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: checked ? CnColors.primaryContainer : CnColors.outline, width: 2),
                  ),
                  child: checked ? const Icon(Symbols.check, size: 18, color: CnColors.onPrimary) : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text('${line.quantity}x ${line.title}',
                      style: CnText.bodySemibold.copyWith(color: CnColors.primary, decoration: checked ? TextDecoration.lineThrough : null)),
                ),
              ],
            ),
          ),
        ),
      );
}

class _Done extends StatelessWidget {
  const _Done({required this.delivery, required this.help, required this.onNext, required this.onReceipt, required this.onBack});

  final Json delivery;
  final String help;
  final VoidCallback onNext;
  final VoidCallback onReceipt;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(CnSpace.margin, CnSpace.xl, CnSpace.margin, CnSpace.xl),
          children: [
            Center(
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.4, end: 1),
                duration: const Duration(milliseconds: 700),
                curve: Curves.elasticOut,
                builder: (context, v, child) => Transform.scale(scale: v, child: child),
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: const BoxDecoration(color: CnColors.primaryFixed, shape: BoxShape.circle),
                  child: Container(
                    margin: const EdgeInsets.all(14),
                    decoration: const BoxDecoration(color: CnColors.primaryContainer, shape: BoxShape.circle),
                    child: const Icon(Symbols.check, size: 40, color: CnColors.onPrimary),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text('DELIVERY COMPLETE!', textAlign: TextAlign.center, style: CnText.displayMd.copyWith(color: CnColors.primary)),
            const SizedBox(height: 6),
            Text('Order ${orderNumberOfDelivery(delivery)} handed over to ${recipientName(delivery)} in ${areaOf(dropoffAddress(delivery)).split(',').first}.',
                textAlign: TextAlign.center, style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
            const SizedBox(height: CnSpace.lg),
            AccountCard(
              color: CnColors.forest,
              radius: CnRadius.lg,
              padding: const EdgeInsets.all(CnSpace.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    const Icon(Symbols.account_balance_wallet, size: 18, color: CnColors.sunnyYellow),
                    const SizedBox(width: 8),
                    Expanded(child: Text('EARNINGS CREDITED TO YOUR BALANCE', style: CnText.labelSm.copyWith(color: CnColors.sunnyYellow))),
                  ]),
                  const SizedBox(height: 6),
                  Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Flexible(child: Text('+${groupedNumber(feeOf(delivery))}', maxLines: 1, overflow: TextOverflow.ellipsis, style: CnText.displayLg.copyWith(color: CnColors.onPrimary))),
                    const SizedBox(width: 8),
                    Padding(padding: const EdgeInsets.only(bottom: 6), child: Text('RWF', style: CnText.labelLg.copyWith(color: CnColors.onPrimaryContainer))),
                  ]),
                ],
              ),
            ),
            const SizedBox(height: 12),
            AccountCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  _Row('Customer', recipientName(delivery)),
                  if (help.isNotEmpty) ...[const Divider(height: 20), _Row('Support', help)],
                ],
              ),
            ),
            const SizedBox(height: CnSpace.lg),
            CnButton.cta(label: 'Back to online / Next delivery', trailing: Symbols.arrow_forward, onPressed: onNext),
            const SizedBox(height: 4),
            Center(child: CnButton.text(label: 'View delivery receipt', expand: false, onPressed: onReceipt)),
          ],
        ),
      );
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(child: Text(label, style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant))),
          Flexible(child: Text(value, textAlign: TextAlign.right, style: CnText.bodySemibold.copyWith(color: CnColors.primary))),
        ],
      );
}
