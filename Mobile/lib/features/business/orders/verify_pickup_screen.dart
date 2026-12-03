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
import '../../../ui/widgets/cn_logo.dart';
import '../../../ui/widgets/cn_top_bar.dart';
import 'pickup_scanner.dart';

/// Picks a picture to read a QR from. Replaceable in tests.
typedef GalleryPicker = Future<String?> Function();

final galleryPickerProvider = Provider<GalleryPicker>((ref) {
  return () async =>
      (await ImagePicker().pickImage(source: ImageSource.gallery))?.path;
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
      if (_problem == null) {
        setState(() => _problem = "That QR isn't a ChopNow pickup code.");
      }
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
        setState(
            () => _problem = "We couldn't find a QR code in that picture.");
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
      var order = id != null
          ? await service.verifyPickup(id, code)
          : await service.verifyPickupCode(code);
      final orderId = '${order?['_id'] ?? order?['id'] ?? id ?? ''}';
      // The server's reply is not fully filled in: read the order for the
      // customer and items.
      if (orderId.isNotEmpty) order = await service.order(orderId) ?? order;
      HapticFeedback.heavyImpact();
      ref.invalidate(vendorOrdersProvider);
      if (!mounted) return;
      context.go('/business/orders/pickup-confirmed',
          extra: {'order': order ?? <String, dynamic>{}, 'code': code});
    } on ApiException catch (e) {
      HapticFeedback.mediumImpact();
      if (mounted) setState(() => _problem = e.message);
    } catch (_) {
      if (mounted) {
        setState(
            () => _problem = "We couldn't check that code. Please try again.");
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _back(BuildContext context) =>
      context.canPop() ? context.pop() : context.go('/business/orders');

  @override
  Widget build(BuildContext context) {
    final ready = isCompletePickupCode(cleanPickupCode(_code.text));
    final top = MediaQuery.of(context).padding.top;
    return Scaffold(
      backgroundColor: Colors.white,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: CnTopBar.overlay,
        child: SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ColoredBox(
                color: CnColors.forestDark,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(CnSpace.margin,
                      top + (top > 0 ? 8 : 16), CnSpace.margin, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Semantics(
                            button: true,
                            label: 'Go back',
                            excludeSemantics: true,
                            onTap: () => _back(context),
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => _back(context),
                              child: Container(
                                width: 44,
                                height: 44,
                                decoration: const BoxDecoration(
                                    color: Colors.white,
                                    shape: BoxShape.circle),
                                child: const Icon(Symbols.chevron_left,
                                    size: 26, color: CnColors.primaryContainer),
                              ),
                            ),
                          ),
                          const Spacer(),
                          const CnLogoLockup(
                              fontSize: 22, textColor: Colors.white),
                        ],
                      ),
                      const SizedBox(height: 20),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(CnRadius.xl),
                        child: ColoredBox(
                          color: CnColors.inverseSurface,
                          child: SizedBox(
                            height: 280,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                _scanner.view(_scanned),
                                const IgnorePointer(child: _Frame()),
                                Positioned(
                                  top: 12,
                                  left: 12,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 6),
                                    decoration: BoxDecoration(
                                        color: CnColors.sunnyYellow,
                                        borderRadius: BorderRadius.circular(
                                            CnRadius.full)),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                            width: 8,
                                            height: 8,
                                            decoration: const BoxDecoration(
                                                color:
                                                    CnColors.primaryContainer,
                                                shape: BoxShape.circle)),
                                        const SizedBox(width: 6),
                                        Text('CAMERA ACTIVE',
                                            style: CnText.labelMd.copyWith(
                                                color:
                                                    CnColors.primaryContainer,
                                                fontWeight: FontWeight.w700)),
                                      ],
                                    ),
                                  ),
                                ),
                                Positioned(
                                  top: 4,
                                  right: 4,
                                  child: _RoundIcon(
                                      icon: _torch
                                          ? Symbols.flash_off
                                          : Symbols.local_fire_department,
                                      label: 'Toggle flashlight',
                                      onTap: _flash),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text('Align customer QR code inside frame',
                          textAlign: TextAlign.center,
                          style: CnText.bodySemibold
                              .copyWith(color: CnColors.inverseOnSurface)),
                      const SizedBox(height: 14),
                      CnButton.outlined(
                        label: 'Upload from gallery',
                        leading: Symbols.image,
                        color: CnColors.inverseOnSurface,
                        borderColor: CnColors.forestLight,
                        onPressed: _busy ? null : _gallery,
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    CnSpace.margin, CnSpace.lg, CnSpace.margin, CnSpace.lg),
                child: SafeArea(
                  top: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Semantics(
                        header: true,
                        child: Text('OR ENTER CODE MANUALLY',
                            style: CnText.antonCustom(
                                size: 28, line: 32, color: CnColors.primary)),
                      ),
                      const SizedBox(height: 10),
                      Text(
                          '6-Character Pickup Code. The customer shows it under their QR.',
                          style: CnText.bodyMd
                              .copyWith(color: CnColors.onSurfaceVariant)),
                      const SizedBox(height: 16),
                      CnCodeInput(
                        controller: _code,
                        alphanumeric: true,
                        autofocus: false,
                        hasError: _problem != null,
                        enabled: !_busy,
                        semanticLabel: '6 character pickup code',
                        onChanged: (_) => setState(() => _problem = null),
                      ),
                      if (_problem != null) ...[
                        const SizedBox(height: 14),
                        CnBanner.error(_problem!),
                      ],
                      const SizedBox(height: 24),
                      CnButton.cta(
                        label: 'Confirm pickup',
                        trailing: Symbols.arrow_forward,
                        loading: _busy,
                        onPressed: (_busy || !ready) ? null : _confirm,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon(
      {required this.icon, required this.label, required this.onTap});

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
                decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border:
                        Border.all(color: CnColors.forestLight, width: 1.5)),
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
          width: 200,
          height: 200,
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
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    const l = 44.0, r = 10.0;
    final w = size.width, h = size.height;
    final path = Path()
      ..moveTo(0, l)
      ..lineTo(0, r)
      ..quadraticBezierTo(0, 0, r, 0)
      ..lineTo(l, 0)
      ..moveTo(w - l, 0)
      ..lineTo(w - r, 0)
      ..quadraticBezierTo(w, 0, w, r)
      ..lineTo(w, l)
      ..moveTo(0, h - l)
      ..lineTo(0, h - r)
      ..quadraticBezierTo(0, h, r, h)
      ..lineTo(l, h)
      ..moveTo(w - l, h)
      ..lineTo(w - r, h)
      ..quadraticBezierTo(w, h, w, h - r)
      ..lineTo(w, h - l);
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
