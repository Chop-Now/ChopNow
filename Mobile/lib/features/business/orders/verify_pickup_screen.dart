import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/providers/vendor_provider.dart';
import '../../../core/utils/vendor_order_view.dart';
import '../../../ui/cn_tokens.dart';
import '../../../ui/widgets/cn_banner.dart';
import '../../../ui/widgets/cn_button.dart';
import '../../../ui/widgets/cn_code_input.dart';
import '../../profile/account_kit.dart';
import 'pickup_scanner.dart';

/// Picks a picture to read a QR from. Replaceable in tests.
typedef GalleryPicker = Future<String?> Function();

final galleryPickerProvider = Provider<GalleryPicker>((ref) {
  return () async => (await ImagePicker().pickImage(source: ImageSource.gallery))?.path;
});

/// Stitch flow 9C: Verify Pickup. Scan the customer's QR, or type the 6
/// character code. With [orderId] the code must belong to that order; without
/// it any of the shop's waiting pickup orders matches.
class VerifyPickupScreen extends ConsumerStatefulWidget {
  const VerifyPickupScreen({super.key, this.orderId});

  final String? orderId;

  @override
  ConsumerState<VerifyPickupScreen> createState() => _VerifyPickupScreenState();
}

class _VerifyPickupScreenState extends ConsumerState<VerifyPickupScreen> {
  final _code = TextEditingController();
  late final PickupScanner _scanner = ref.read(pickupScannerFactoryProvider)();
  bool _busy = false;
  bool _torch = false;
  String? _problem;

  @override
  void initState() {
    super.initState();
    _code.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _code.dispose();
    _scanner.dispose();
    super.dispose();
  }

  /// A QR was read: it must look like a pickup code, then it is confirmed.
  void _scanned(String raw) {
    if (_busy) return;
    final c = pickupCodeFromScan(raw);
    if (c == null) {
      if (_problem == null) setState(() => _problem = "That QR isn't a ChopNow pickup code.");
      return;
    }
    _code.text = c;
    _confirm();
  }

  Future<void> _gallery() async {
    final path = await ref.read(galleryPickerProvider)();
    if (path == null || !mounted) return;
    try {
      final text = await _scanner.fromImage(path);
      if (!mounted) return;
      if (text == null) {
        setState(() => _problem = "We couldn't find a QR code in that picture.");
      } else {
        _scanned(text);
      }
    } catch (_) {
      if (mounted) setState(() => _problem = "We couldn't read that picture.");
    }
  }

  Future<void> _flash() async {
    try {
      await _scanner.toggleTorch();
      if (mounted) setState(() => _torch = !_torch);
    } catch (_) {}
  }

  Future<void> _confirm() async {
    if (_busy) return;
    final code = cleanPickupCode(_code.text);
    if (!isCompletePickupCode(code)) {
      setState(() => _problem = 'Enter all 6 characters of the pickup code.');
      return;
    }
    setState(() {
      _busy = true;
      _problem = null;
    });
    final service = ref.read(vendorOrderServiceProvider);
    try {
      final id = widget.orderId;
      var order = id != null ? await service.verifyPickup(id, code) : await service.verifyPickupCode(code);
      final orderId = '${order?['_id'] ?? order?['id'] ?? id ?? ''}';
      // The server's reply is not fully filled in: read the order for the
      // customer and items.
      if (orderId.isNotEmpty) order = await service.order(orderId) ?? order;
      HapticFeedback.heavyImpact();
      ref.invalidate(vendorOrdersProvider);
      if (!mounted) return;
      context.go('/business/orders/pickup-confirmed', extra: {'order': order ?? <String, dynamic>{}, 'code': code});
    } on ApiException catch (e) {
      HapticFeedback.mediumImpact();
      if (mounted) setState(() => _problem = e.message);
    } catch (_) {
      if (mounted) setState(() => _problem = "We couldn't check that code. Please try again.");
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ready = isCompletePickupCode(cleanPickupCode(_code.text));
    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          const AccountTopBar(title: 'Verify Pickup', fallback: '/business/orders'),
          Expanded(
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(CnSpace.margin, CnSpace.md, CnSpace.margin, CnSpace.xl),
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(CnRadius.lg),
                  child: SizedBox(
                    height: 300,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        _scanner.view(_scanned),
                        const IgnorePointer(child: _Frame()),
                        Positioned(
                          top: 12,
                          left: 12,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                                color: const Color(0x99000000), borderRadius: BorderRadius.circular(CnRadius.full)),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                    width: 8,
                                    height: 8,
                                    decoration: const BoxDecoration(color: CnColors.sunnyYellow, shape: BoxShape.circle)),
                                const SizedBox(width: 6),
                                Text('CAMERA ACTIVE', style: CnText.labelSm.copyWith(color: Colors.white)),
                              ],
                            ),
                          ),
                        ),
                        Positioned(
                          top: 4,
                          right: 4,
                          child: Row(
                            children: [
                              _RoundIcon(
                                  icon: _torch ? Symbols.flash_off : Symbols.flash_on,
                                  label: 'Toggle flashlight',
                                  onTap: _flash),
                              _RoundIcon(icon: Symbols.photo_library, label: 'Upload from gallery', onTap: _gallery),
                            ],
                          ),
                        ),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 14,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Symbols.qr_code_scanner, size: 18, color: Colors.white),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text('Align customer QR code inside frame',
                                    textAlign: TextAlign.center,
                                    style: CnText.labelMd.copyWith(color: Colors.white)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: CnSpace.lg),
                Row(
                  children: [
                    const Expanded(child: Divider()),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text('Or enter code manually',
                          style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant)),
                    ),
                    const Expanded(child: Divider()),
                  ],
                ),
                const SizedBox(height: CnSpace.md),
                Text('6-Character Pickup Code', style: CnText.labelLg.copyWith(color: CnColors.onSurface)),
                const SizedBox(height: 8),
                CnCodeInput(
                  controller: _code,
                  alphanumeric: true,
                  autofocus: false,
                  hasError: _problem != null,
                  enabled: !_busy,
                  semanticLabel: '6 character pickup code',
                  onChanged: (_) => setState(() => _problem = null),
                ),
                const SizedBox(height: 8),
                Text('The customer shows this under their QR code.',
                    style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                if (_problem != null) ...[
                  const SizedBox(height: CnSpace.md),
                  CnBanner.error(_problem!),
                ],
                const SizedBox(height: CnSpace.lg),
                CnButton.cta(
                  label: 'Confirm pickup',
                  leading: Symbols.verified,
                  loading: _busy,
                  onPressed: (_busy || !ready) ? null : _confirm,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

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
            child: Center(
              child: Container(
                width: 38,
                height: 38,
                decoration: const BoxDecoration(color: Color(0x99000000), shape: BoxShape.circle),
                child: Icon(icon, size: 20, color: Colors.white),
              ),
            ),
          ),
        ),
      );
}

/// The four corners of the aiming square.
class _Frame extends StatelessWidget {
  const _Frame();

  @override
  Widget build(BuildContext context) => const Center(
        child: SizedBox(
          width: 190,
          height: 190,
          child: CustomPaint(painter: _CornerPainter()),
        ),
      );
}

class _CornerPainter extends CustomPainter {
  const _CornerPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = CnColors.sunnyYellow
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    const l = 34.0;
    final w = size.width, h = size.height;
    canvas
      ..drawLine(const Offset(0, l), const Offset(0, 0), p)
      ..drawLine(const Offset(0, 0), const Offset(l, 0), p)
      ..drawLine(Offset(w - l, 0), Offset(w, 0), p)
      ..drawLine(Offset(w, 0), Offset(w, l), p)
      ..drawLine(Offset(0, h - l), Offset(0, h), p)
      ..drawLine(Offset(0, h), Offset(l, h), p)
      ..drawLine(Offset(w - l, h), Offset(w, h), p)
      ..drawLine(Offset(w, h), Offset(w, h - l), p);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
