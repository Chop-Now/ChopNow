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
import '../../../ui/widgets/cn_button.dart';
import '../../home/discovery_providers.dart' show currentPositionProvider;
import '../../profile/account_kit.dart';
import '../rider_kit.dart';

/// Stitch flow 10B: the rider's home. Online or offline, the day's earnings,
/// the job in progress, and requests waiting to be taken.
class RiderDashboardScreen extends ConsumerStatefulWidget {
  const RiderDashboardScreen(
      {super.key, this.clock = DateTime.now, this.showTiles = true});

  final DateTime Function() clock;
  final bool showTiles;

  @override
  ConsumerState<RiderDashboardScreen> createState() => _RiderDashboardState();
}

class _RiderDashboardState extends ConsumerState<RiderDashboardScreen> {
  bool _busy = false;
  String? _message;

  Future<void> _set(bool online, Json? active) async {
    if (!online && active != null) {
      setState(() => _message = 'Finish your delivery before going offline.');
      HapticFeedback.mediumImpact();
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await ref.read(riderOnlineProvider.notifier).set(online);
      if (online) {
        ref.invalidate(availableDeliveriesProvider);
        ref.invalidate(currentPositionProvider);
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _message = e.message);
    } catch (_) {
      if (mounted) {
        setState(() =>
            _message = "We couldn't change your status. Please try again.");
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _refresh() async {
    ref.invalidate(riderDeliveriesProvider);
    ref.invalidate(availableDeliveriesProvider);
    await ref.read(riderDeliveriesProvider.future);
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(riderFeedProvider(15));
    final onlineAsync = ref.watch(riderOnlineProvider);
    final online = onlineAsync.valueOrNull == true;
    final mine =
        ref.watch(riderDeliveriesProvider).valueOrNull ?? const <Json>[];
    final active = activeDelivery(mine);
    final today = todayOf(mine, widget.clock());
    final declined = ref.watch(declinedRequestsProvider);
    final requests = online && active == null
        ? [
            for (final d
                in ref.watch(availableDeliveriesProvider).valueOrNull ??
                    const <Json>[])
              if (!declined.contains(idOf(d))) d
          ]
        : const <Json>[];
    final pos = ref.watch(currentPositionProvider).valueOrNull;
    final help =
        ref.watch(platformSettingsProvider).valueOrNull?.courierHelpPhone ?? '';

    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          const RiderTopBar(),
          Expanded(
            child: RefreshIndicator(
              color: CnColors.primaryContainer,
              onRefresh: _refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(
                    CnSpace.margin, CnSpace.md, CnSpace.margin, CnSpace.xl),
                children: [
                  if (onlineAsync.hasError && !onlineAsync.hasValue)
                    AccountCard(
                      color: CnColors.errorContainer.withValues(alpha: 0.4),
                      child: Row(
                        children: [
                          Expanded(
                              child: Text("We couldn't load your status",
                                  style: CnText.bodyMd.copyWith(
                                      color: CnColors.onErrorContainer))),
                          CnButton.text(
                              label: 'Try again',
                              expand: false,
                              onPressed: () => ref
                                  .read(riderOnlineProvider.notifier)
                                  .load()),
                        ],
                      ),
                    )
                  else
                    _StatusCard(
                      online: online,
                      busy: _busy || onlineAsync.isLoading,
                      onChange: (v) => _set(v, active),
                    ),
                  if (_message != null) ...[
                    const SizedBox(height: 10),
                    Text(_message!,
                        style: CnText.labelMd.copyWith(color: CnColors.error)),
                  ],
                  const SizedBox(height: CnSpace.md),
                  if (pos != null)
                    RiderMap(
                      pins: [
                        MapPin(pos.lng, pos.lat, Symbols.two_wheeler,
                            color: CnColors.forest)
                      ],
                      height: 200,
                      showTiles: widget.showTiles,
                      semanticLabel: 'Map of where you are',
                    )
                  else
                    Semantics(
                        button: true,
                        child: GestureDetector(
                          onTap: () => context.push('/location/off'),
                          child: Container(
                            height: 120,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                                color: CnColors.surfaceContainerHigh,
                                borderRadius:
                                    BorderRadius.circular(CnRadius.lg)),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Symbols.location_off,
                                    size: 28, color: CnColors.onSurfaceVariant),
                                const SizedBox(height: 6),
                                Text('Location is off. Tap to fix it.',
                                    style: CnText.labelMd.copyWith(
                                        color: CnColors.onSurfaceVariant)),
                              ],
                            ),
                          ),
                        )),
                  const SizedBox(height: CnSpace.md),
                  if (active != null)
                    _ActiveCard(
                        delivery: active,
                        onOpen: () =>
                            context.push('/rider/deliveries/${idOf(active)}'))
                  else if (online && requests.isNotEmpty) ...[
                    Text('New requests',
                        style: CnText.headlineMd
                            .copyWith(color: CnColors.primary)),
                    const SizedBox(height: 8),
                    for (final r in requests)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _RequestCard(
                            delivery: r,
                            onOpen: () =>
                                context.push('/rider/requests/${idOf(r)}')),
                      ),
                  ] else if (online)
                    const _Waiting(),
                  const SizedBox(height: CnSpace.md),
                  Row(
                    children: [
                      Expanded(
                          child: Text('Today',
                              style: CnText.headlineMd
                                  .copyWith(color: CnColors.primary))),
                      Text('Updated just now',
                          style: CnText.labelSm
                              .copyWith(color: CnColors.onSurfaceVariant)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                            child: RiderStat(
                                icon: Symbols.payments,
                                value: groupedNumber(today.earned),
                                unit: 'RWF',
                                label: 'Delivery Earnings')),
                        const SizedBox(width: 12),
                        Expanded(
                            child: RiderStat(
                                icon: Symbols.moped,
                                value: '${today.count}',
                                label: today.count == 1
                                    ? 'Delivery'
                                    : 'Deliveries')),
                      ],
                    ),
                  ),
                  if (help.isNotEmpty) ...[
                    const SizedBox(height: CnSpace.md),
                    RiderSupportBar(
                        phone: help,
                        onCall: () =>
                            AppLinks.open('tel:${help.replaceAll(' ', '')}')),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard(
      {required this.online, required this.busy, required this.onChange});

  final bool online;
  final bool busy;
  final ValueChanged<bool> onChange;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        padding: const EdgeInsets.all(CnSpace.md),
        decoration: BoxDecoration(
          color: online ? CnColors.forest : CnColors.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(CnRadius.lg),
          boxShadow: CnShadow.sm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                      color: online
                          ? CnColors.sunnyYellow
                          : CnColors.surfaceContainer,
                      shape: BoxShape.circle),
                  child: Icon(online ? Symbols.bolt : Symbols.moped,
                      size: 22,
                      color: online
                          ? CnColors.primary
                          : CnColors.onSurfaceVariant),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(online ? 'Online & Active' : 'Offline Mode',
                          style: CnText.labelMd.copyWith(
                              color: online
                                  ? CnColors.sunnyYellow
                                  : CnColors.onSurfaceVariant)),
                      Text(online ? 'You are online' : 'You are offline',
                          style: CnText.headlineMd.copyWith(
                              color: online
                                  ? CnColors.onPrimary
                                  : CnColors.primary)),
                    ],
                  ),
                ),
                if (online)
                  Semantics(
                    label: 'Toggle Online Status',
                    toggled: true,
                    child: Switch.adaptive(
                      value: true,
                      onChanged: busy ? null : (_) => onChange(false),
                      activeThumbColor: CnColors.sunnyYellow,
                      activeTrackColor: CnColors.primaryContainer,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            if (online)
              Text('Ready for orders',
                  style: CnText.bodyMd
                      .copyWith(color: CnColors.onPrimaryContainer))
            else ...[
              Text(
                  'Go online to start receiving delivery requests across Nyarutarama, Kimironko & Kacyiru.',
                  style:
                      CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
              const SizedBox(height: 12),
              SlideToConfirm(
                  label: 'Slide to go online',
                  busy: busy,
                  onConfirmed: () => onChange(true)),
            ],
          ],
        ),
      );
}

class _Waiting extends StatelessWidget {
  const _Waiting();

  @override
  Widget build(BuildContext context) => AccountCard(
        color: CnColors.surfaceContainerLow,
        child: Row(
          children: [
            const Icon(Symbols.radar,
                size: 28, color: CnColors.primaryContainer),
            const SizedBox(width: 12),
            Expanded(
                child: Text('Waiting for delivery requests...',
                    style: CnText.bodyMd
                        .copyWith(color: CnColors.onSurfaceVariant))),
          ],
        ),
      );
}

class _ActiveCard extends StatelessWidget {
  const _ActiveCard({required this.delivery, required this.onOpen});

  final Json delivery;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final stage = stageOfDelivery(delivery);
    final word = stage == RiderStage.toPickup
        ? 'Heading to pickup'
        : 'On the way to the customer';
    return Semantics(
      button: true,
      label: 'Continue delivery, $word',
      excludeSemantics: true,
      onTap: onOpen,
      child: GestureDetector(
        onTap: onOpen,
        child: Container(
          padding: const EdgeInsets.all(CnSpace.md),
          decoration: BoxDecoration(
              color: CnColors.secondaryFixed.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(CnRadius.lg)),
          child: Row(
            children: [
              const Icon(Symbols.local_shipping,
                  size: 28, color: CnColors.primaryContainer),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Delivery in progress',
                        style:
                            CnText.titleSm.copyWith(color: CnColors.primary)),
                    Text('${orderNumberOfDelivery(delivery)} • $word',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: CnText.labelMd.copyWith(
                            color: CnColors.onSurface,
                            fontWeight: FontWeight.w400)),
                  ],
                ),
              ),
              const Icon(Symbols.arrow_forward,
                  size: 22, color: CnColors.primary),
            ],
          ),
        ),
      ),
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({required this.delivery, required this.onOpen});

  final Json delivery;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final km = delivery['distance'] is num ? delivery['distance'] as num : null;
    return Semantics(
      button: true,
      label: 'New request, ${vendorName(delivery)}, ${feeOf(delivery)} RWF',
      excludeSemantics: true,
      onTap: onOpen,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onOpen,
        child: AccountCard(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                    color: CnColors.primaryFixed, shape: BoxShape.circle),
                child: const Icon(Symbols.storefront,
                    size: 22, color: CnColors.primaryContainer),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(vendorName(delivery),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                            CnText.titleSm.copyWith(color: CnColors.primary)),
                    Text(
                      [
                        areaOf(dropoffAddress(delivery)),
                        if (distanceLabel(km).isNotEmpty) distanceLabel(km)
                      ].join(' • '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: CnText.labelMd.copyWith(
                          color: CnColors.onSurfaceVariant,
                          fontWeight: FontWeight.w400),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('${groupedNumber(feeOf(delivery))} RWF',
                      style:
                          CnText.titleSm.copyWith(color: CnColors.secondary)),
                  Text('View',
                      style: CnText.labelSm
                          .copyWith(color: CnColors.primaryContainer)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
