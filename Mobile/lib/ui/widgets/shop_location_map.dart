import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../core/utils/app_links.dart';
import '../cn_tokens.dart';

/// The map's picture tiles. They come from the internet, so widget tests run
/// without them (flutter test sets FLUTTER_TEST).
bool get mapTilesAllowed => !Platform.environment.containsKey('FLUTTER_TEST');

/// OpenStreetMap's own tiles. CARTO's free basemap now answers "API KEY REQUIRED"
/// (a watermark across the map), so the app uses OpenStreetMap, which needs no
/// key but asks for a credit (see [CnMapCredit]) and light use. If the app ever
/// grows past light use, move to a paid tile host here, in one place.
const kMapTileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

TileLayer cnTileLayer() => TileLayer(
      urlTemplate: kMapTileUrl,
      maxNativeZoom: 19,
      userAgentPackageName: 'com.chopnow.chopnow',
    );

/// "© OpenStreetMap contributors", linked to their copyright page as their tile
/// policy asks. Every map that shows these tiles carries it.
class CnMapCredit extends StatelessWidget {
  const CnMapCredit({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      link: true,
      label: 'Map data from OpenStreetMap contributors',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => AppLinks.open('https://www.openstreetmap.org/copyright'),
        child: Container(
          margin: const EdgeInsets.all(4),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.8),
            borderRadius: BorderRadius.circular(6),
          ),
          child: const Text(
            '© OpenStreetMap contributors',
            style: TextStyle(
              fontSize: 10,
              height: 1.3,
              color: Color(0xFF2B3A33),
            ),
          ),
        ),
      ),
    );
  }
}

const _kigali = LatLng(-1.9441, 30.0619);

/// A real map for where a shop is: a "Your shop" tag on the spot, and a tap on the
/// map moves it, so a vendor can fix a point that GPS or a typed address got a few
/// streets wrong. With no point yet it shows Kigali and asks for a location.
class ShopLocationMap extends StatefulWidget {
  const ShopLocationMap({
    super.key,
    required this.point,
    required this.onPick,
    this.addressLabel,
    this.height = 190,
  });

  /// The shop's spot as (latitude, longitude), or null until one is found.
  final LatLng? point;

  /// The person tapped the map to put the pin somewhere else.
  final ValueChanged<LatLng> onPick;

  /// Read out to screen readers.
  final String? addressLabel;
  final double height;

  @override
  State<ShopLocationMap> createState() => _ShopLocationMapState();
}

class _ShopLocationMapState extends State<ShopLocationMap> {
  final _controller = MapController();
  bool _ready = false;

  @override
  void didUpdateWidget(covariant ShopLocationMap old) {
    super.didUpdateWidget(old);
    final p = widget.point;
    if (_ready && p != null && p != old.point) {
      final z = _controller.camera.zoom;
      _controller.move(p, z < 15 ? 16 : z);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.point;
    final located = p != null;
    return Semantics(
      label: located
          ? 'Map. Your shop is pinned at ${widget.addressLabel ?? 'the chosen spot'}. '
              'Tap the map to move the pin.'
          : 'Map. No location yet. Use your location or type the address.',
      child: Container(
        height: widget.height,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(CnRadius.lg),
          border: Border.all(color: CnColors.hairline),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            FlutterMap(
              mapController: _controller,
              options: MapOptions(
                initialCenter: p ?? _kigali,
                initialZoom: located ? 16 : 12,
                minZoom: 8,
                maxZoom: 19,
                backgroundColor: const Color(0xFFEFE5CF),
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                ),
                onMapReady: () => _ready = true,
                onTap: (_, at) => widget.onPick(at),
              ),
              children: [
                if (mapTilesAllowed) cnTileLayer(),
                if (mapTilesAllowed)
                  const Align(
                      alignment: Alignment.bottomRight, child: CnMapCredit()),
                if (located)
                  MarkerLayer(markers: [
                    Marker(
                      point: p,
                      width: 140,
                      height: 90,
                      child: const _ShopTag(),
                    ),
                  ]),
              ],
            ),
            Positioned(
              left: 10,
              bottom: 10,
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(CnRadius.full),
                    ),
                    child: Text(
                      located ? 'Tap the map to move the pin' : 'Pin appears here',
                      style: CnText.labelSm.copyWith(
                          color: CnColors.primaryContainer,
                          fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The yellow "Your shop" tag, with a dot exactly on the point (the marker's centre).
class _ShopTag extends StatelessWidget {
  const _ShopTag();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            Positioned(
              bottom: 45 + 8,
              child: Container(
                height: 32,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: CnColors.secondaryContainer,
                  borderRadius: BorderRadius.circular(CnRadius.full),
                  border: Border.all(color: CnColors.primaryContainer, width: 2),
                  boxShadow: CnShadow.md,
                ),
                child: Text(
                  'Your shop',
                  maxLines: 1,
                  softWrap: false,
                  style: CnText.labelMd.copyWith(
                      color: CnColors.primaryContainer, fontWeight: FontWeight.w700),
                ),
              ),
            ),
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                color: CnColors.primaryContainer,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 3),
                boxShadow: CnShadow.sm,
              ),
            ),
          ],
        ),
      );
}
