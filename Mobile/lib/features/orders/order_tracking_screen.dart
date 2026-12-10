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
import '../../ui/widgets/cn_top_bar.dart';
import '../../ui/widgets/shop_location_map.dart';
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

    return OrderBackToList(
        child: Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          CnTopBar(
            caption: 'Track order',
            onBack: () =>
                context.canPop() ? context.pop() : context.go('/orders'),
          ),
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
    ));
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
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      children: [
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
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: CnColors.secondaryContainer,
        borderRadius: BorderRadius.circular(CnRadius.full),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: const BoxDecoration(
              color: CnColors.primaryContainer,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Text('ON THE WAY',
              style: CnText.titleSm.copyWith(color: CnColors.primaryContainer)),
        ],
      ),
    );
  }
}

const double _mapHeight = 360;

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
          _TrackingMap(
            order: order,
            points: points,
            stale: stale,
            showTiles: showTiles,
          ),
        Padding(
          // The sheet overlaps the map's lower edge with its rounded top.
          padding: EdgeInsets.only(top: hasMap ? _mapHeight - 28 : 8),
          child: _Panel(
              order: order, now: now, delivery: delivery, hasMap: hasMap),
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

  Widget _marker(IconData icon, {bool home = false, double size = 48}) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: home ? CnColors.secondaryContainer : CnColors.primaryContainer,
        shape: BoxShape.circle,
        border: Border.all(color: CnColors.primaryContainer, width: 3),
      ),
      child: Icon(
        icon,
        size: size * 0.5,
        color: home ? CnColors.primaryContainer : CnColors.secondaryContainer,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.points;
    final markers = <Marker>[
      if (p.shop != null)
        Marker(
          point: p.shop!,
          width: 48,
          height: 48,
          child: Semantics(
            label: widget.order.shopName,
            child: _marker(Symbols.storefront),
          ),
        ),
      if (p.you != null)
        Marker(
          point: p.you!,
          width: 48,
          height: 48,
          child:
              Semantics(label: 'You', child: _marker(Symbols.home, home: true)),
        ),
      if (p.rider != null)
        Marker(
          point: p.rider!,
          width: 52,
          height: 52,
          child: Semantics(
              label: 'Rider', child: _marker(Symbols.two_wheeler, size: 52)),
        ),
    ];
    final route = [
      if (p.shop != null) p.shop!,
      if (p.rider != null) p.rider!,
      if (p.you != null) p.you!,
    ];

    final fit = _fit;
    return Container(
      height: _mapHeight,
      decoration: const BoxDecoration(color: Color(0xFFEFE5CF)),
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
                if (widget.showTiles) cnTileLayer(),
                if (widget.showTiles)
                  const Align(
                      alignment: Alignment.bottomRight, child: CnMapCredit()),
                if (route.length >= 2)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: route,
                        color: CnColors.primaryContainer,
                        strokeWidth: 4,
                        pattern: StrokePattern.dashed(segments: const [12, 9]),
                      ),
                    ],
                  ),
                MarkerLayer(markers: markers),
              ],
            ),
          ),
          Positioned(
            top: 16,
            left: 16,
            child: _LivePill(order: widget.order),
          ),
          if (widget.stale)
            Positioned(
              bottom: 40,
              left: 16,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(CnRadius.md),
                ),
                child: Text(
                  'Live location may be delayed',
                  style:
                      CnText.labelMd.copyWith(color: CnColors.primaryContainer),
                ),
              ),
            ),
          Positioned(
            right: 16,
            bottom: 44,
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
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: CnColors.hairline),
                  ),
                  child: const Icon(Symbols.navigation,
                      size: 22, color: CnColors.primaryContainer),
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
  const _Panel({
    required this.order,
    required this.now,
    required this.delivery,
    required this.hasMap,
  });

  /// Whether a map sits above (then the status pill is on the map).
  final bool hasMap;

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

    const side = CnSpace.margin - 4;
    // The time itself in big letters when the courier quoted one; otherwise
    // the sentence stands in its place.
    final bigTime =
        eta != null && !finished && order.status == 'out_for_delivery';

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: CnColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(CnRadius.xl)),
      ),
      padding: const EdgeInsets.fromLTRB(side, 20, side, CnSpace.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Which order this is, and where it is going.
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(order.reference,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: CnText.headlineMd
                        .copyWith(color: CnColors.primaryContainer)),
              ),
              if (!hasMap) ...[
                const SizedBox(width: 8),
                _LivePill(order: order),
              ],
            ],
          ),
          const SizedBox(height: 2),
          Text(
            address.isEmpty ? order.shopName : '${order.shopName} to $address',
            style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
          ),
          const SizedBox(height: 14),
          if (!order.isCancelled)
            _Card(
              padding: const EdgeInsets.fromLTRB(8, 18, 8, 16),
              child: OrderStepper(
                steps: order.trackingSteps,
                delivery: true,
                compact: true,
              ),
            ),
          if (!order.isCancelled) const SizedBox(height: 12),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _Card(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('ESTIMATED ARRIVAL', style: _eyebrow),
                        const SizedBox(height: 8),
                        if (bigTime) ...[
                          Text(clockLabel(eta).toUpperCase(),
                              style: CnText.antonCustom(
                                  size: 34,
                                  line: 36,
                                  color: CnColors.primaryContainer)),
                          const SizedBox(height: 4),
                          Text(_headline(),
                              style: CnText.labelMd
                                  .copyWith(color: CnColors.onSurfaceVariant)),
                        ] else
                          Text(_headline(),
                              style: CnText.titleSm
                                  .copyWith(color: CnColors.primaryContainer)),
                      ],
                    ),
                  ),
                ),
                if (address.isNotEmpty) ...[
                  const SizedBox(width: 12),
                  Expanded(
                    child: _Card(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('DELIVERY ADDRESS', style: _eyebrow),
                          const SizedBox(height: 8),
                          Text(address,
                              style: CnText.titleSm
                                  .copyWith(color: CnColors.primaryContainer)),
                          if (note != null) ...[
                            const SizedBox(height: 6),
                            Text('Note: $note',
                                style: CnText.labelMd.copyWith(
                                    color: CnColors.onSurfaceVariant)),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (riderName.isNotEmpty && !finished)
            _RiderCard(
                name: riderName, phone: riderPhone.isEmpty ? null : riderPhone)
          else if (reference != null && !finished)
            _CourierCard(reference: reference, helpLine: helpLine)
          else if (!finished && order.status != 'out_for_delivery')
            const _Note(
              icon: Symbols.schedule,
              text:
                  'A courier rider is booked when the shop sends your order out.',
            ),
          const SizedBox(height: 12),
          Semantics(
              button: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => context.push('/orders/${order.id}'),
                child: _Card(
                  child: Row(
                    children: [
                      const Icon(Symbols.shopping_bag,
                          size: 22, color: CnColors.primaryContainer),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '${order.itemCount} ${order.itemCount == 1 ? 'item' : 'items'} from ${order.shopName}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: CnText.titleSm
                              .copyWith(color: CnColors.primaryContainer),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(rwf(order.total),
                          style: CnText.antonCustom(
                              size: 22,
                              line: 24,
                              color: CnColors.primaryContainer)),
                    ],
                  ),
                ),
              )),
          if (order.isCompleted) ...[
            const SizedBox(height: 16),
            CnButton.cta(
              label: 'Rate this order',
              leading: Symbols.star,
              onPressed: () => context.push('/orders/${order.id}/review'),
            ),
          ],
          const SizedBox(height: 14),
          Center(
            child: CnInlineLink(
              label: 'Need help with this delivery?',
              style: CnText.bodySemibold.copyWith(
                color: CnColors.primaryContainer,
                decoration: TextDecoration.underline,
              ),
              onTap: () => showOrderHelp(context, orderId: order.id),
            ),
          ),
        ],
      ),
    );
  }
}

TextStyle get _eyebrow => CnText.monoCustom(
      size: 11,
      line: 16,
      tracking: 0.2,
      color: CnColors.onSurfaceVariant,
    );

/// White card with the sand hairline used all over this page.
class _Card extends StatelessWidget {
  const _Card({required this.child, this.padding = const EdgeInsets.all(18)});

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(CnRadius.lg),
          border: Border.all(color: CnColors.hairline),
        ),
        child: child,
      );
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
  Widget build(BuildContext context) => _Card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: CnColors.secondaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Text(_initials,
                      style: CnText.headlineMd
                          .copyWith(color: CnColors.primaryContainer)),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(name,
                              style: CnText.headlineMd
                                  .copyWith(color: CnColors.primaryContainer)),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 3),
                            decoration: BoxDecoration(
                              borderRadius:
                                  BorderRadius.circular(CnRadius.full),
                              border: Border.all(color: CnColors.hairline),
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
              const SizedBox(height: 14),
              CnButton.dark(
                label: 'Call ${name.split(' ').first}',
                leading: Symbols.call,
                trailing: null,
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
  Widget build(BuildContext context) => _Card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: const BoxDecoration(
                    color: CnColors.secondaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Symbols.package_2,
                      size: 28, color: CnColors.primaryContainer),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('A courier rider is on the job',
                          style: CnText.headlineMd
                              .copyWith(color: CnColors.primaryContainer)),
                      Text(
                        'Reference $reference',
                        style: CnText.bodyMd
                            .copyWith(color: CnColors.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            CnButton.dark(
              label: 'Call delivery help',
              trailing: null,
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
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: CnColors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(CnRadius.lg),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 26, color: CnColors.primaryContainer),
            const SizedBox(width: 14),
            Expanded(
              child: Text(text,
                  style:
                      CnText.bodyLg.copyWith(color: CnColors.primaryContainer)),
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
