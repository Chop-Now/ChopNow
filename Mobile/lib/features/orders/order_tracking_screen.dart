import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/api/api_exception.dart';
import '../../core/models/order_model.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/providers/orders_provider.dart';
import '../../core/providers/platform_settings_provider.dart';
import '../../core/services/socket_service.dart';
import '../../core/utils/app_links.dart';
import '../../core/utils/order_display.dart';
import '../../core/utils/order_helpers.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_button.dart';
import 'order_detail_screen.dart';
import 'widgets/delivery_info_card.dart' show telUri;
import 'widgets/order_kit.dart';

/// Track order (Stitch flow 6: "Order tracking - delivery"): a map with the
/// shop, the rider and you, when it arrives, who is bringing it, and where.
///
/// A pickup order has nothing to track on a map, so it shows the order itself.
///
/// What is real here: the shop and drop-off points (when the server has them),
/// the arrival time the courier quoted, the courier booking reference, and the
/// rider's live point when one is sent over the socket. A rider's name and
/// number appear only when the delivery record has them; a courier booking has
/// a reference and the delivery help line instead.
class OrderTrackingScreen extends ConsumerStatefulWidget {
  const OrderTrackingScreen({
    super.key,
    required this.orderId,
    this.clock = DateTime.now,
    this.pollEvery = const Duration(seconds: 30),
    this.showTiles = true,
    this.trackLive = true,
  });

  final String orderId;
  final DateTime Function() clock;

  /// How often an order that is still moving is re-read. Null stops it.
  final Duration? pollEvery;

  /// Draw the street map tiles (off in tests, which have no network).
  final bool showTiles;

  /// Listen for the rider's live point over the socket (off in tests).
  final bool trackLive;

  @override
  ConsumerState<OrderTrackingScreen> createState() =>
      _OrderTrackingScreenState();
}

class _OrderTrackingScreenState extends ConsumerState<OrderTrackingScreen> {
  StreamSubscription<Map<String, dynamic>>? _locationSub;
  Timer? _poll;
  LatLng? _riderPoint;
  bool _socketStarted = false;

  // A frozen dot must not look like a live one: after a while with no update
  // the map says the location may be delayed.
  DateTime? _lastFix;
  Timer? _stale;
  static const _staleAfter = Duration(seconds: 45);

  @override
  void initState() {
    super.initState();
    final every = widget.pollEvery;
    if (every != null) {
      _poll = Timer.periodic(every, (_) {
        final o = ref.read(orderDetailProvider(widget.orderId)).valueOrNull;
        if (mounted && o != null && o.isActive) {
          ref.invalidate(orderDetailProvider(widget.orderId));
        }
      });
    }
    _stale = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted && _lastFix != null) setState(() {});
    });
  }

  @override
  void dispose() {
    _locationSub?.cancel();
    _poll?.cancel();
    _stale?.cancel();
    super.dispose();
  }

  bool get _isStale {
    final last = _lastFix;
    return last != null && DateTime.now().difference(last) > _staleAfter;
  }

  void _startSocket() {
    if (_socketStarted) return;
    final auth = ref.read(authProvider);
    if (auth is! AuthAuthenticated) return;
    _socketStarted = true;
    _lastFix = DateTime.now();
    final socket = SocketService();
    socket.connect(auth.token);
    socket.trackOrder(widget.orderId);
    _locationSub = socket.locationStream.listen((data) {
      if (!mounted) return;
      final lat = data['lat'];
      final lng = data['lng'];
      if (lat is! num || lng is! num) return;
      if (data['orderId'] == widget.orderId || data['riderId'] != null) {
        setState(() {
          _riderPoint = LatLng(lat.toDouble(), lng.toDouble());
          _lastFix = DateTime.now();
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(orderDetailProvider(widget.orderId));
    final order = async.valueOrNull;

    // Nothing to follow on a map for a pickup: show the order itself.
    if (order != null && !order.isDelivery) {
      return OrderDetailScreen(orderId: widget.orderId, clock: widget.clock);
    }

    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          OrderTopBar(orderId: widget.orderId),
          Expanded(
            child: async.when(
              loading: () => const Center(
                child: CircularProgressIndicator(color: CnColors.primary),
              ),
              error: (e, _) => ListView(
                padding: const EdgeInsets.all(CnSpace.margin),
                children: [
                  const SizedBox(height: 48),
                  const Icon(Symbols.cloud_off,
                      size: 48, color: CnColors.outline),
                  const SizedBox(height: 12),
                  Text('We could not load this order',
                      textAlign: TextAlign.center,
                      style:
                          CnText.headlineMd.copyWith(color: CnColors.primary)),
                  const SizedBox(height: 8),
                  Text(ApiException.fromDioError(e).message,
                      textAlign: TextAlign.center,
                      style: CnText.bodyMd
                          .copyWith(color: CnColors.onSurfaceVariant)),
                  const SizedBox(height: 24),
                  CnButton.cta(
                    label: 'Try again',
                    onPressed: () =>
                        ref.invalidate(orderDetailProvider(widget.orderId)),
                  ),
                ],
              ),
              data: (o) => RefreshIndicator(
                color: CnColors.primary,
                onRefresh: () async {
                  ref.invalidate(orderDetailProvider(widget.orderId));
                  await ref.read(orderDetailProvider(widget.orderId).future);
                },
                child: _content(o),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Map<String, dynamic>? _deliveryDoc(Order o) {
    final d = o.raw['delivery'];
    return d is Map ? Map<String, dynamic>.from(d) : null;
  }

  Widget _content(Order order) {
    final now = widget.clock();
    final delivery = _deliveryDoc(order);
    final out = order.status == 'out_for_delivery';
    if (out && delivery != null && widget.trackLive) {
      // Live updates only matter while the rider is on the way.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _startSocket();
      });
    }

    final points = _MapPoints.from(order, delivery, _riderPoint);
    final address = deliveryAddressText(order.raw);

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
              CnSpace.margin, 16, CnSpace.margin, CnSpace.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Track order',
                  style: CnText.headlineLg.copyWith(color: CnColors.primary)),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(order.reference,
                      style:
                          CnText.headlineMd.copyWith(color: CnColors.primary)),
                  _LivePill(order: order),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                address.isEmpty
                    ? order.shopName
                    : '${order.shopName} to $address',
                style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
              ),
            ],
          ),
        ),
        _MapAndPanel(
          order: order,
          points: points,
          now: now,
          stale: _isStale,
          showTiles: widget.showTiles,
          delivery: delivery,
        ),
      ],
    );
  }
}

/// The points the map can honestly draw.
class _MapPoints {
  const _MapPoints({this.shop, this.you, this.rider});

  final LatLng? shop;
  final LatLng? you;
  final LatLng? rider;

  List<LatLng> get all => [
        if (shop != null) shop!,
        if (rider != null) rider!,
        if (you != null) you!,
      ];

  static LatLng? _point(dynamic location) {
    if (location is Map && location['location'] is Map) {
      return _point(location['location']);
    }
    if (location is Map && location['coordinates'] is List) {
      final c = location['coordinates'] as List;
      if (c.length >= 2 && c[0] is num && c[1] is num) {
        final lng = (c[0] as num).toDouble();
        final lat = (c[1] as num).toDouble();
        if (lat == 0 && lng == 0) return null;
        return LatLng(lat, lng);
      }
    }
    return null;
  }

  static _MapPoints from(
      Order order, Map<String, dynamic>? delivery, LatLng? live) {
    LatLng? shop = _point(delivery?['pickupLocation']);
    final sp = order.shopPoint;
    shop ??= sp == null ? null : LatLng(sp.lat, sp.lng);

    LatLng? you = _point(delivery?['dropoffLocation']);
    final details = order.raw['deliveryDetails'];
    you ??= details is Map ? _point(details['address']) : null;

    return _MapPoints(shop: shop, you: you, rider: live ?? _point(delivery));
  }
}

class _LivePill extends StatelessWidget {
  const _LivePill({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final onTheWay = order.status == 'out_for_delivery';
    if (!onTheWay) return OrderStatusPill(order);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: CnColors.secondaryContainer,
        borderRadius: BorderRadius.circular(CnRadius.full),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
              color: CnColors.secondary,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text('ON THE WAY',
              style: CnText.labelSm
                  .copyWith(color: CnColors.onSecondaryContainer)),
        ],
      ),
    );
  }
}

class _MapAndPanel extends StatelessWidget {
  const _MapAndPanel({
    required this.order,
    required this.points,
    required this.now,
    required this.stale,
    required this.showTiles,
    required this.delivery,
  });

  final Order order;
  final _MapPoints points;
  final DateTime now;
  final bool stale;
  final bool showTiles;
  final Map<String, dynamic>? delivery;

  @override
  Widget build(BuildContext context) {
    final hasMap = points.all.isNotEmpty;
    return Stack(
      children: [
        if (hasMap)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: CnSpace.margin),
            child: _TrackingMap(
              order: order,
              points: points,
              stale: stale,
              showTiles: showTiles,
            ),
          ),
        Padding(
          padding: EdgeInsets.only(top: hasMap ? 296 : 0),
          child: _Panel(order: order, now: now, delivery: delivery),
        ),
      ],
    );
  }
}

class _TrackingMap extends StatefulWidget {
  const _TrackingMap({
    required this.order,
    required this.points,
    required this.stale,
    required this.showTiles,
  });

  final Order order;
  final _MapPoints points;
  final bool stale;
  final bool showTiles;

  @override
  State<_TrackingMap> createState() => _TrackingMapState();
}

class _TrackingMapState extends State<_TrackingMap> {
  final _controller = MapController();

  CameraFit? get _fit {
    final pts = widget.points.all;
    if (pts.length < 2) return null;
    return CameraFit.coordinates(
      coordinates: pts,
      padding: const EdgeInsets.fromLTRB(84, 72, 84, 64),
      maxZoom: 16,
    );
  }

  void _recenter() {
    final fit = _fit;
    if (fit != null) {
      _controller.fitCamera(fit);
    } else if (widget.points.all.isNotEmpty) {
      _controller.move(widget.points.all.first, 15);
    }
  }

  Widget _marker(IconData icon,
      {String? label,
      Color bg = CnColors.primary,
      Color fg = CnColors.secondaryContainer,
      double size = 32}) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: bg == CnColors.secondaryContainer ? bg : CnColors.primary,
              borderRadius: BorderRadius.circular(CnRadius.full),
              boxShadow: CnShadow.md,
            ),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: CnText.labelSm.copyWith(
                color: bg == CnColors.secondaryContainer
                    ? CnColors.onSecondaryContainer
                    : CnColors.onPrimary,
              ),
            ),
          ),
        const SizedBox(height: 4),
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: bg,
            shape: BoxShape.circle,
            boxShadow: CnShadow.md,
          ),
          child: Icon(icon, size: size * 0.55, fill: 1, color: fg),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.points;
    final markers = <Marker>[
      if (p.shop != null)
        Marker(
          point: p.shop!,
          width: 140,
          height: 72,
          alignment: Alignment.topCenter,
          child: _marker(Symbols.storefront, label: widget.order.shopName),
        ),
      if (p.you != null)
        Marker(
          point: p.you!,
          width: 100,
          height: 72,
          alignment: Alignment.topCenter,
          child: _marker(Symbols.home,
              label: 'You',
              bg: CnColors.secondaryContainer,
              fg: CnColors.primary),
        ),
      if (p.rider != null)
        Marker(
          point: p.rider!,
          width: 80,
          height: 56,
          child: _marker(Symbols.two_wheeler, size: 40),
        ),
    ];

    final fit = _fit;
    return Container(
      height: 320,
      decoration: BoxDecoration(
        color: CnColors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(CnRadius.lg),
        boxShadow: CnShadow.sm,
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Semantics(
            label: 'Map of the delivery',
            child: FlutterMap(
              mapController: _controller,
              options: MapOptions(
                initialCenter: p.all.first,
                initialZoom: 15,
                initialCameraFit: fit,
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                ),
              ),
              children: [
                if (widget.showTiles)
                  TileLayer(
                    urlTemplate:
                        'https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}{r}.png',
                    subdomains: const ['a', 'b', 'c', 'd'],
                    userAgentPackageName: 'com.chopnow.chopnow',
                  ),
                MarkerLayer(markers: markers),
              ],
            ),
          ),
          if (widget.stale)
            Positioned(
              top: 10,
              left: 10,
              right: 10,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: CnColors.secondaryFixed,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(Symbols.warning,
                        size: 16, color: CnColors.onSecondaryContainer),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Live location may be delayed',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CnText.labelSm
                            .copyWith(color: CnColors.onSecondaryContainer),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Positioned(
            right: 12,
            bottom: 36,
            child: Semantics(
              button: true,
              label: 'Recenter map',
              excludeSemantics: true,
              onTap: _recenter,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _recenter,
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(
                    color: CnColors.surfaceContainerLowest,
                    shape: BoxShape.circle,
                    boxShadow: CnShadow.md,
                  ),
                  child: const Icon(Symbols.my_location,
                      size: 20, color: CnColors.primary),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The white panel under the map: arrival, steps, rider, address, order.
class _Panel extends ConsumerWidget {
  const _Panel(
      {required this.order, required this.now, required this.delivery});

  final Order order;
  final DateTime now;
  final Map<String, dynamic>? delivery;

  String _headline() {
    final eta = order.estimatedDelivery;
    switch (order.status) {
      case 'completed':
        final at = order.handedOverAt;
        return at == null ? 'Delivered' : 'Delivered at ${clockLabel(at)}';
      case 'cancelled':
        return 'This order was cancelled';
      case 'out_for_delivery':
        if (eta != null) {
          final mins = eta.difference(now).inMinutes;
          return mins > 0
              ? 'Arriving in about $mins mins'
              : 'Arriving any moment';
        }
        final q = order.courierMinutes;
        return q == null ? 'On its way to you' : 'About $q min trip';
      case 'pending_payment' || 'pending':
        return order.isCash ? 'Waiting for the shop' : 'Waiting for payment';
      default:
        return 'Getting your order ready';
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final eta = order.estimatedDelivery;
    final finished = order.isCompleted || order.isCancelled;
    final riderName = (delivery?['riderName'] ?? '').toString().trim();
    final riderPhone = (delivery?['riderPhone'] ?? '').toString().trim();
    final reference = courierReference(order.raw);
    final address = deliveryAddressText(order.raw);
    final note = order.deliveryNote;
    final helpLine = ref.watch(platformSettingsProvider).maybeWhen(
          data: (s) => s.courierHelpPhone,
          orElse: () => defaultCourierHelpPhone,
        );

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: CnColors.surfaceContainerLowest,
        borderRadius: BorderRadius.vertical(top: Radius.circular(CnRadius.lg)),
        boxShadow: CnShadow.md,
      ),
      padding: const EdgeInsets.only(bottom: CnSpace.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 4),
            child: Center(
              child: Container(
                width: 40,
                height: 6,
                decoration: BoxDecoration(
                  color: CnColors.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(CnRadius.full),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(
                horizontal: CnSpace.margin, vertical: CnSpace.sm),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('ESTIMATED ARRIVAL',
                        style:
                            CnText.labelSm.copyWith(color: CnColors.secondary)),
                    Text(_headline(),
                        style: CnText.headlineLg
                            .copyWith(color: CnColors.primary)),
                  ],
                ),
                if (eta != null && !finished)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: CnColors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(CnRadius.full),
                      boxShadow: CnShadow.sm,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: const BoxDecoration(
                            color: CnColors.secondaryContainer,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text('ETA: ${clockLabel(eta)}',
                            style: CnText.bodySemibold
                                .copyWith(color: CnColors.primary)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          if (!order.isCancelled)
            Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: CnSpace.margin, vertical: CnSpace.sm),
              child: OrderStepper(
                steps: order.trackingSteps,
                delivery: true,
                compact: true,
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(
                horizontal: CnSpace.margin, vertical: CnSpace.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (riderName.isNotEmpty && !finished)
                  _RiderCard(
                      name: riderName,
                      phone: riderPhone.isEmpty ? null : riderPhone)
                else if (reference != null && !finished)
                  _CourierCard(reference: reference, helpLine: helpLine)
                else if (!finished && order.status != 'out_for_delivery')
                  const _Note(
                    icon: Symbols.two_wheeler,
                    text:
                        'A courier rider is booked when the shop sends your order out.',
                  ),
                if (address.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  OrderCard(
                    color: CnColors.surfaceContainerLow,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Symbols.location_on,
                                size: 22, color: CnColors.primary),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('DELIVERY ADDRESS',
                                      style: CnText.labelSm
                                          .copyWith(color: CnColors.secondary)),
                                  Text(address,
                                      style: CnText.bodySemibold
                                          .copyWith(color: CnColors.onSurface)),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (note != null) ...[
                          const SizedBox(height: 8),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Symbols.info,
                                  size: 16, color: CnColors.secondary),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text('Note: $note',
                                    style: CnText.bodyMd.copyWith(
                                        color: CnColors.onSurfaceVariant)),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => context.push('/orders/${order.id}'),
                  child: Container(
                    padding: const EdgeInsets.all(CnSpace.sm + 4),
                    decoration: BoxDecoration(
                      color: CnColors.surfaceContainer,
                      borderRadius: BorderRadius.circular(CnRadius.base),
                    ),
                    child: Row(
                      children: [
                        const Icon(Symbols.shopping_bag,
                            size: 20, color: CnColors.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${order.itemCount} ${order.itemCount == 1 ? 'item' : 'items'} from ${order.shopName}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: CnText.bodySemibold
                                .copyWith(color: CnColors.onSurface),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(rwf(order.total),
                            style: CnText.priceDisplay
                                .copyWith(color: CnColors.primary)),
                      ],
                    ),
                  ),
                ),
                if (order.isCompleted) ...[
                  const SizedBox(height: 16),
                  CnButton.filled(
                    label: 'Rate this order',
                    height: 56,
                    leading: Symbols.star,
                    onPressed: () => context.push('/orders/${order.id}/review'),
                  ),
                ],
                const SizedBox(height: 8),
                CnButton.text(
                  label: 'Need help with this delivery?',
                  color: CnColors.secondary,
                  leading: Symbols.support_agent,
                  onPressed: () => showOrderHelp(context, orderId: order.id),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RiderCard extends StatelessWidget {
  const _RiderCard({required this.name, required this.phone});

  final String name;
  final String? phone;

  String get _initials {
    final parts =
        name.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  @override
  Widget build(BuildContext context) => OrderCard(
        color: CnColors.surfaceContainerLow,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: CnColors.primary,
                    shape: BoxShape.circle,
                  ),
                  child: Text(_initials,
                      style: CnText.headlineMd
                          .copyWith(color: CnColors.secondaryContainer)),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: CnText.headlineMd
                                    .copyWith(color: CnColors.onSurface)),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: CnColors.surfaceContainer,
                              borderRadius:
                                  BorderRadius.circular(CnRadius.full),
                            ),
                            child: Text('Rider',
                                style: CnText.labelSm.copyWith(
                                    color: CnColors.onSurfaceVariant)),
                          ),
                        ],
                      ),
                      Text('Courier',
                          style: CnText.bodyMd
                              .copyWith(color: CnColors.onSurfaceVariant)),
                    ],
                  ),
                ),
              ],
            ),
            if (phone != null) ...[
              const SizedBox(height: 12),
              CnButton.filled(
                label: 'Call ${name.split(' ').first}',
                height: 48,
                background: CnColors.primary,
                foreground: CnColors.onPrimary,
                leading: Symbols.call,
                onPressed: () => AppLinks.open(telUri(phone!)),
              ),
            ],
          ],
        ),
      );
}

class _CourierCard extends StatelessWidget {
  const _CourierCard({required this.reference, required this.helpLine});

  final String reference;
  final String helpLine;

  @override
  Widget build(BuildContext context) => OrderCard(
        color: CnColors.surfaceContainerLow,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: const BoxDecoration(
                    color: CnColors.primary,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Symbols.two_wheeler,
                      size: 24, color: CnColors.secondaryContainer),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('A courier rider is on the job',
                          style: CnText.headlineMd
                              .copyWith(color: CnColors.onSurface)),
                      Text.rich(
                        TextSpan(
                          style: CnText.bodyMd
                              .copyWith(color: CnColors.onSurfaceVariant),
                          children: [
                            const TextSpan(text: 'Reference: '),
                            TextSpan(
                              text: reference,
                              style: CnText.bodySemibold
                                  .copyWith(color: CnColors.onSurface),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            CnButton.filled(
              label: 'Call delivery help',
              height: 48,
              background: CnColors.primary,
              foreground: CnColors.onPrimary,
              leading: Symbols.call,
              onPressed: () => AppLinks.open(telUri(helpLine)),
            ),
          ],
        ),
      );
}

class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: CnColors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(CnRadius.base),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: CnColors.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Text(text,
                  style:
                      CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
            ),
          ],
        ),
      );
}

@visibleForTesting
bool trackingShowsMap(Order order) {
  final delivery = order.raw['delivery'];
  return _MapPoints.from(
    order,
    delivery is Map ? Map<String, dynamic>.from(delivery) : null,
    null,
  ).all.isNotEmpty;
}
