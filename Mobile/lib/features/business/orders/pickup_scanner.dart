import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../ui/cn_tokens.dart';

/// The camera that reads a customer's pickup QR. Behind an interface so tests
/// can stand in for the camera.
abstract class PickupScanner {
  /// The live camera view. [onCode] is called with the text of each QR read.
  Widget view(void Function(String code) onCode);

  Future<void> toggleTorch();

  /// Reads a QR from a picture on the phone; null when there is none.
  Future<String?> fromImage(String path);

  void dispose();
}

typedef PickupScannerFactory = PickupScanner Function();

final pickupScannerFactoryProvider = Provider<PickupScannerFactory>((ref) => _CameraScanner.new);

class _CameraScanner implements PickupScanner {
  _CameraScanner() : _controller = MobileScannerController(formats: const [BarcodeFormat.qrCode]);

  final MobileScannerController _controller;

  @override
  Widget view(void Function(String code) onCode) => MobileScanner(
        controller: _controller,
        onDetect: (capture) {
          for (final b in capture.barcodes) {
            final v = b.rawValue;
            if (v != null && v.isNotEmpty) {
              onCode(v);
              return;
            }
          }
        },
        errorBuilder: (context, error) => const _CameraOff(),
      );

  @override
  Future<void> toggleTorch() => _controller.toggleTorch();

  @override
  Future<String?> fromImage(String path) async {
    final cap = await _controller.analyzeImage(path);
    if (cap == null) return null;
    for (final b in cap.barcodes) {
      if (b.rawValue != null && b.rawValue!.isNotEmpty) return b.rawValue;
    }
    return null;
  }

  @override
  void dispose() => _controller.dispose();
}

class _CameraOff extends StatelessWidget {
  const _CameraOff();

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: const Color(0xFF101614),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(CnSpace.md),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Symbols.no_photography, size: 40, color: Colors.white70),
                const SizedBox(height: 10),
                Text(
                  "The camera isn't available. Allow camera access in your phone's settings, or enter the code below.",
                  textAlign: TextAlign.center,
                  style: CnText.labelMd.copyWith(color: Colors.white70, fontWeight: FontWeight.w400),
                ),
              ],
            ),
          ),
        ),
      );
}
