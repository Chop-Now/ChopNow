import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/providers/notifications_provider.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_button.dart';

/// Pieces shared by the rider screens (Stitch flow 10B).

/// "ChopNow  RIDER" with the bell and the profile circle.
class RiderTopBar extends ConsumerWidget {
  const RiderTopBar({super.key, this.title});

  final String? title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadCountProvider).valueOrNull ?? 0;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: CnColors.surface.withValues(alpha: 0.95),
        boxShadow: const [BoxShadow(color: Color(0x0A000000), offset: Offset(0, 1), blurRadius: 8)],
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(CnSpace.margin, 8, CnSpace.margin - 8, 8),
          child: Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(title ?? 'ChopNow',
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: CnText.headlineLg.copyWith(color: CnColors.primary)),
                    ),
                    if (title == null) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(color: CnColors.secondaryContainer, borderRadius: BorderRadius.circular(CnRadius.full)),
                        child: Text('Rider', style: CnText.labelSm.copyWith(color: CnColors.primaryContainer)),
                      ),
                    ],
                  ],
                ),
              ),
              _Icon(
                icon: Symbols.notifications,
                label: 'Notifications',
                dot: unread > 0,
                onTap: () => context.push('/notifications'),
              ),
              _Icon(icon: Symbols.person, label: 'Profile', filled: true, onTap: () => context.go('/rider/profile')),
            ],
          ),
        ),
      ),
    );
  }
}

class _Icon extends StatelessWidget {
  const _Icon({required this.icon, required this.label, required this.onTap, this.dot = false, this.filled = false});

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool dot;
  final bool filled;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(
            width: 48,
            height: 48,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (filled)
                  Container(
                    width: 34,
                    height: 34,
                    decoration: const BoxDecoration(color: CnColors.primary, shape: BoxShape.circle),
                    child: Icon(icon, size: 18, color: CnColors.onPrimary),
                  )
                else
                  Icon(icon, size: 26, color: CnColors.primary),
                if (dot)
                  Positioned(
                    top: 11,
                    right: 12,
                    child: Container(width: 9, height: 9, decoration: const BoxDecoration(color: CnColors.orange, shape: BoxShape.circle)),
                  ),
              ],
            ),
          ),
        ),
      );
}

/// A pin on the rider's map.
class MapPin {
  const MapPin(this.lng, this.lat, this.icon, {this.color = CnColors.primaryContainer, this.label});

  final double lng;
  final double lat;
  final IconData icon;
  final Color color;
  final String? label;
}

/// A small map with pins and an optional straight line between the first two.
/// Tiles can be switched off (tests, no network).
class RiderMap extends StatelessWidget {
  const RiderMap({super.key, required this.pins, this.height = 220, this.showTiles = true, this.line = false, this.semanticLabel = 'Map'});

  final List<MapPin> pins;
  final double height;
  final bool showTiles;
  final bool line;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final points = [for (final p in pins) LatLng(p.lat, p.lng)];
    final center = points.isEmpty ? const LatLng(-1.9441, 30.0619) : points.first;
    return Semantics(
      label: semanticLabel,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(CnRadius.lg),
        child: SizedBox(
          height: height,
          child: FlutterMap(
            options: MapOptions(
              initialCenter: center,
              initialZoom: 14,
              initialCameraFit: points.length > 1
                  ? CameraFit.coordinates(coordinates: points, padding: const EdgeInsets.all(48), maxZoom: 16)
                  : null,
              interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
            ),
            children: [
              if (showTiles)
                TileLayer(
                  urlTemplate: 'https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}{r}.png',
                  subdomains: const ['a', 'b', 'c', 'd'],
                  userAgentPackageName: 'com.chopnow.chopnow',
                )
              else
                const ColoredBox(color: CnColors.surfaceContainerHigh, child: SizedBox.expand()),
              if (line && points.length > 1)
                PolylineLayer(polylines: [Polyline(points: points.take(2).toList(), strokeWidth: 4, color: CnColors.primaryContainer.withValues(alpha: 0.7))]),
              MarkerLayer(markers: [
                for (final p in pins)
                  Marker(
                    point: LatLng(p.lat, p.lng),
                    width: 44,
                    height: 44,
                    child: Container(
                      decoration: BoxDecoration(
                        color: p.color,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                        boxShadow: CnShadow.md,
                      ),
                      child: Icon(p.icon, size: 22, color: Colors.white),
                    ),
                  ),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Slide to go online": drag the round handle to the end to confirm.
class SlideToConfirm extends StatefulWidget {
  const SlideToConfirm({super.key, required this.label, required this.onConfirmed, this.busy = false});

  final String label;
  final VoidCallback onConfirmed;
  final bool busy;

  @override
  State<SlideToConfirm> createState() => _SlideToConfirmState();
}

class _SlideToConfirmState extends State<SlideToConfirm> {
  double _x = 0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        const handle = 52.0;
        final maxX = (c.maxWidth - handle - 8).clamp(1, 10000).toDouble();
        void end() {
          if (widget.busy) return;
          if (_x >= maxX * 0.85) {
            HapticFeedback.mediumImpact();
            widget.onConfirmed();
          }
          setState(() => _x = 0);
        }

        return Semantics(
          button: true,
          label: widget.label,
          excludeSemantics: true,
          // Assistive tech cannot drag: a double tap confirms.
          onTap: widget.busy ? null : widget.onConfirmed,
          child: Container(
            height: 60,
            decoration: BoxDecoration(color: CnColors.forest, borderRadius: BorderRadius.circular(CnRadius.full)),
            child: Stack(
              children: [
                Center(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 48),
                    child: widget.busy
                        ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: CnColors.sunnyYellow))
                        : Text(widget.label, style: CnText.labelLg.copyWith(color: CnColors.onPrimary)),
                  ),
                ),
                Positioned(
                  left: 4 + _x,
                  top: 4,
                  child: GestureDetector(
                    onHorizontalDragUpdate: (d) => setState(() => _x = (_x + d.delta.dx).clamp(0, maxX).toDouble()),
                    onHorizontalDragEnd: (_) => end(),
                    child: Container(
                      width: handle,
                      height: handle,
                      decoration: const BoxDecoration(color: CnColors.sunnyYellow, shape: BoxShape.circle),
                      child: const Icon(Symbols.arrow_forward, size: 24, color: CnColors.primary),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// A white card with a big number and a caption.
class RiderStat extends StatelessWidget {
  const RiderStat({super.key, required this.icon, required this.value, required this.label, this.unit});

  final IconData icon;
  final String value;
  final String label;
  final String? unit;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: CnColors.surfaceContainerLowest, borderRadius: BorderRadius.circular(CnRadius.lg), boxShadow: CnShadow.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 22, color: CnColors.primaryContainer),
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Flexible(child: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: CnText.displayMd.copyWith(color: CnColors.primary))),
                if (unit != null) ...[
                  const SizedBox(width: 4),
                  Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(unit!, style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant))),
                ],
              ],
            ),
            Text(label, style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
          ],
        ),
      );
}

/// "Rider Support: +250 …" with a call button.
class RiderSupportBar extends StatelessWidget {
  const RiderSupportBar({super.key, required this.phone, required this.onCall, this.label = 'Rider Support'});

  final String phone;
  final VoidCallback onCall;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(color: CnColors.surfaceContainerLow, borderRadius: BorderRadius.circular(CnRadius.lg)),
        child: Row(
          children: [
            const Icon(Symbols.support_agent, size: 22, color: CnColors.primaryContainer),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant)),
                  Text(phone, style: CnText.bodySemibold.copyWith(color: CnColors.primary)),
                ],
              ),
            ),
            CnButton.text(label: 'Call', leading: Symbols.call, expand: false, onPressed: onCall),
          ],
        ),
      );
}
