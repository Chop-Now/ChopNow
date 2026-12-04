import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_endpoints.dart';
import '../../core/api/api_exception.dart';
import '../../core/models/order_model.dart';
import '../../core/providers/orders_provider.dart';
import '../../core/providers/platform_settings_provider.dart';
import '../../core/utils/order_display.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_banner.dart';
import '../../ui/widgets/cn_button.dart';
import '../../ui/widgets/cn_top_bar.dart';
import 'widgets/order_kit.dart';

/// What went wrong, as the person picks it, and the type the server files it
/// under (the server's dispute types are fixed).
class DisputeReason {
  const DisputeReason(this.label, this.type, this.icon);

  final String label;
  final String type;
  final IconData icon;
}

const List<DisputeReason> kDisputeReasons = [
  DisputeReason(
      'Food was not as described', 'poor_quality', Symbols.restaurant),
  DisputeReason('Order not received', 'delivery_issue', Symbols.cancel),
  DisputeReason('Wrong item', 'other', Symbols.swap_horiz),
  DisputeReason('Payment issue', 'refund', Symbols.payments),
  DisputeReason('Other', 'other', Symbols.more_horiz),
];

/// The server asks for at least 10 characters; the design caps the box at 500.
const int kDisputeMinChars = 10;
const int kDisputeMaxChars = 500;

/// A photo chosen for a report: its name and its bytes (read once, so it can be
/// shown and uploaded without touching the file again).
class EvidencePhoto {
  const EvidencePhoto(this.name, this.bytes);

  final String name;
  final Uint8List bytes;
}

/// Asks the person for up to [max] photos (camera or gallery).
typedef EvidencePicker = Future<List<EvidencePhoto>> Function(int max);

const int kMaxEvidencePhotos = 3;

Future<List<EvidencePhoto>> pickEvidencePhotos(int max) async {
  final picked =
      await ImagePicker().pickMultiImage(imageQuality: 80, limit: max);
  final out = <EvidencePhoto>[];
  for (final f in picked.take(max)) {
    out.add(EvidencePhoto(f.name, await f.readAsBytes()));
  }
  return out;
}

/// Takes one photo with the camera.
Future<List<EvidencePhoto>> takeEvidencePhoto(int max) async {
  final f = await ImagePicker()
      .pickImage(source: ImageSource.camera, imageQuality: 80);
  if (f == null) return const [];
  return [EvidencePhoto(f.name, await f.readAsBytes())];
}

/// What the "Report received" screen shows about the case.
class DisputeReceipt {
  const DisputeReceipt({
    required this.reference,
    required this.orderRef,
    required this.shopName,
    required this.issue,
    required this.submittedAt,
  });

  /// A short reference taken from the case's id.
  final String reference;
  final String orderRef;
  final String shopName;
  final String issue;
  final DateTime submittedAt;
}

/// "Report a problem" (Stitch flow 6): pick what went wrong, describe it, add
/// photos if they help, send. Photos are uploaded first (the server hands back
/// links) and the links go with the report.
class DisputeScreen extends ConsumerStatefulWidget {
  const DisputeScreen({
    super.key,
    required this.orderId,
    this.clock = DateTime.now,
    this.pickPhotos = pickEvidencePhotos,
    this.takePhoto = takeEvidencePhoto,
  });

  final String orderId;
  final DateTime Function() clock;

  /// How photos are chosen (replaced in tests).
  final EvidencePicker pickPhotos;

  /// How a photo is taken with the camera (replaced in tests).
  final EvidencePicker takePhoto;

  @override
  ConsumerState<DisputeScreen> createState() => _DisputeScreenState();
}

class _DisputeScreenState extends ConsumerState<DisputeScreen> {
  DisputeReason? _reason;
  final _description = TextEditingController();
  final List<EvidencePhoto> _photos = [];
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _addPhotos() => _add(widget.pickPhotos);

  Future<void> _takePhoto() => _add(widget.takePhoto);

  Future<void> _add(EvidencePicker picker) async {
    final room = kMaxEvidencePhotos - _photos.length;
    if (room <= 0 || _busy) return;
    try {
      final more = await picker(room);
      if (!mounted) return;
      setState(() => _photos.addAll(more.take(room)));
    } catch (_) {
      if (mounted) {
        setState(() => _error =
            'We could not open your photos. Check that ChopNow may use them.');
      }
    }
  }

  bool get _ready =>
      _reason != null && _description.text.trim().length >= kDisputeMinChars;

  Future<void> _submit(Order? order) async {
    final reason = _reason;
    if (reason == null || !_ready || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      // Photos first: the server hands back links, and the report carries them.
      List<String> evidence = const [];
      if (_photos.isNotEmpty) {
        final form = FormData.fromMap({
          'photos': [
            for (final p in _photos)
              MultipartFile.fromBytes(p.bytes, filename: p.name),
          ],
        });
        final up = await ApiClient.instance
            .post(AppEndpoints.disputeEvidence, data: form);
        final urls = up.data is Map ? (up.data as Map)['urls'] : null;
        evidence = urls is List ? urls.map((e) => '$e').toList() : const [];
      }
      final res = await ApiClient.instance.post(AppEndpoints.disputes, data: {
        'order': widget.orderId,
        'reason': reason.label,
        'type': reason.type,
        'description': _description.text.trim(),
        if (evidence.isNotEmpty) 'evidence': evidence,
      });
      HapticFeedback.mediumImpact();
      final data = res.data;
      final id = data is Map ? (data['_id'] ?? data['id'])?.toString() : null;
      final created =
          data is Map ? DateTime.tryParse('${data['createdAt']}') : null;
      final ticket = data is Map ? data['ticketNumber']?.toString() : null;
      if (!mounted) return;
      final receipt = DisputeReceipt(
        reference: (ticket != null && ticket.isNotEmpty)
            ? '#$ticket'
            : _referenceFrom(id),
        orderRef: order?.reference ?? '',
        shopName: order?.shopName ?? '',
        issue: reason.label,
        submittedAt: created ?? widget.clock(),
      );
      context.pushReplacement('/orders/${widget.orderId}/dispute/submitted',
          extra: receipt);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = ApiException.fromDioError(e).message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = ref.watch(orderDetailProvider(widget.orderId)).valueOrNull;
    final settings = ref.watch(platformSettingsProvider).valueOrNull;
    final phone = settings?.supportPhone;
    final email = settings?.supportEmail;
    final keyboard = MediaQuery.of(context).viewInsets.bottom;
    final left = _description.text.characters.length;
    const side = CnSpace.margin - 4;

    final contact = [
      if (phone != null) phone,
      if (email != null) email,
    ];

    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          CnTopBar(
            caption: 'Report a problem',
            onBack: () =>
                context.canPop() ? context.pop() : context.go('/orders'),
          ),
          Expanded(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding:
                  EdgeInsets.fromLTRB(side, 18, side, CnSpace.xl + keyboard),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    child: Text('REPORT A PROBLEM',
                        style: CnText.antonCustom(
                            size: 44,
                            line: 46,
                            color: CnColors.primaryContainer)),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'We’re here to make things right. Tell us what happened with your order.',
                    style: CnText.bodyMd
                        .copyWith(color: CnColors.onSurfaceVariant),
                  ),
                  if (order != null) ...[
                    const SizedBox(height: 18),
                    _ContextCard(order: order),
                  ],
                  const SizedBox(height: 24),
                  Semantics(
                    header: true,
                    child: Text('WHAT WENT WRONG?',
                        style: CnText.antonCustom(
                            size: 28,
                            line: 30,
                            color: CnColors.primaryContainer)),
                  ),
                  const SizedBox(height: 12),
                  for (final r in kDisputeReasons) ...[
                    _ReasonTile(
                      reason: r,
                      selected: _reason == r,
                      onTap: () => setState(() => _reason = r),
                    ),
                    const SizedBox(height: 10),
                  ],
                  const SizedBox(height: 14),
                  Text('Describe the issue in detail',
                      style: CnText.titleSm
                          .copyWith(color: CnColors.primaryContainer)),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(CnRadius.lg),
                      border: Border.all(color: CnColors.hairline),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: _description,
                          onChanged: (_) => setState(() {}),
                          minLines: 4,
                          maxLines: 8,
                          maxLength: kDisputeMaxChars,
                          textCapitalization: TextCapitalization.sentences,
                          keyboardType: TextInputType.multiline,
                          style:
                              CnText.bodyMd.copyWith(color: CnColors.onSurface),
                          cursorColor: CnColors.primary,
                          decoration: InputDecoration(
                            isCollapsed: true,
                            contentPadding: EdgeInsets.zero,
                            counterText: '',
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            disabledBorder: InputBorder.none,
                            errorBorder: InputBorder.none,
                            focusedErrorBorder: InputBorder.none,
                            filled: false,
                            hintText: 'At least $kDisputeMinChars characters',
                            hintStyle: CnText.bodyMd.copyWith(
                                color: CnColors.onSurfaceVariant
                                    .withValues(alpha: 0.7)),
                          ),
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Text('$left/$kDisputeMaxChars',
                              style: CnText.labelSm
                                  .copyWith(color: CnColors.onSurfaceVariant)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  Text('Add photos (optional, up to $kMaxEvidencePhotos)',
                      style: CnText.titleSm
                          .copyWith(color: CnColors.primaryContainer)),
                  const SizedBox(height: 10),
                  _PhotoGrid(
                    photos: _photos,
                    onGallery: _addPhotos,
                    onCamera: _takePhoto,
                    onRemove: (i) => setState(() => _photos.removeAt(i)),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Clear photos help our Kigali team resolve issues much faster.',
                    style: CnText.labelMd
                        .copyWith(color: CnColors.onSurfaceVariant),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    contact.isEmpty
                        ? 'Our Kigali support team will review this. We will reply by email to your registered account.'
                        : 'Our Kigali support team will review this. We will reply by email to your registered account. You can also reach us on ${contact.join(' or ')}.',
                    style: CnText.bodyMd
                        .copyWith(color: CnColors.onSurfaceVariant),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 16),
                    CnBanner.error(_error!),
                  ],
                  const SizedBox(height: 20),
                  CnButton.cta(
                    label: 'Submit report',
                    trailing: Symbols.arrow_forward,
                    loading: _busy,
                    onPressed: _ready && !_busy ? () => _submit(order) : null,
                  ),
                  if (!_ready)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        _reason == null
                            ? 'Choose what went wrong to continue.'
                            : 'Add a few words (at least $kDisputeMinChars characters) so we can help.',
                        textAlign: TextAlign.center,
                        style: CnText.labelMd
                            .copyWith(color: CnColors.onSurfaceVariant),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "TKT"-style short reference from a case id: its last six characters.
String _referenceFrom(String? id) {
  if (id == null || id.isEmpty) return 'Pending';
  final tail = id.length > 6 ? id.substring(id.length - 6) : id;
  return '#${tail.toUpperCase()}';
}

class _ContextCard extends StatelessWidget {
  const _ContextCard({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final item = order.items.isEmpty ? null : order.items.first.name;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(CnRadius.lg),
        border: Border.all(color: CnColors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('ORDER CONTEXT',
              style: CnText.monoCustom(
                  size: 11,
                  line: 16,
                  tracking: 0.2,
                  color: CnColors.onSurfaceVariant)),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  'Order ${order.reference}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: CnText.headlineMd
                      .copyWith(color: CnColors.primaryContainer),
                ),
              ),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 130),
                child: OrderStatusPill(order),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            item == null ? order.shopName : '${order.shopName} · $item',
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _ReasonTile extends StatelessWidget {
  const _ReasonTile({
    required this.reason,
    required this.selected,
    required this.onTap,
  });

  final DisputeReason reason;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      label: reason.label,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          decoration: BoxDecoration(
            color: selected ? CnColors.surfaceContainerLow : Colors.white,
            borderRadius: BorderRadius.circular(CnRadius.lg),
            border: Border.all(
              color: selected ? CnColors.primaryContainer : CnColors.hairline,
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border:
                      Border.all(color: CnColors.primaryContainer, width: 2),
                ),
                child: selected
                    ? Container(
                        width: 12,
                        height: 12,
                        decoration: const BoxDecoration(
                          color: CnColors.primaryContainer,
                          shape: BoxShape.circle,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(reason.label,
                    style: CnText.titleSm
                        .copyWith(color: CnColors.primaryContainer)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The photos chosen so far (each can be removed), then a Camera and a Gallery
/// tile while there is room, up to three photos in all.
class _PhotoGrid extends StatelessWidget {
  const _PhotoGrid({
    required this.photos,
    required this.onGallery,
    required this.onCamera,
    required this.onRemove,
  });

  final List<EvidencePhoto> photos;
  final VoidCallback onGallery;
  final VoidCallback onCamera;
  final ValueChanged<int> onRemove;

  Widget _add(String label, IconData icon, VoidCallback onTap) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: CustomPaint(
            foregroundPainter: _DashedBorder(),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(CnRadius.lg),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 28, color: CnColors.primaryContainer),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(label,
                        style: CnText.labelMd
                            .copyWith(color: CnColors.primaryContainer)),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final canAdd = photos.length < kMaxEvidencePhotos;
    final tiles = <Widget>[
      for (var i = 0; i < photos.length; i++)
        ClipRRect(
          borderRadius: BorderRadius.circular(CnRadius.lg),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.memory(photos[i].bytes,
                  fit: BoxFit.cover, gaplessPlayback: true),
              Positioned(
                top: 4,
                right: 4,
                child: Semantics(
                  button: true,
                  label: 'Remove photo ${i + 1}',
                  excludeSemantics: true,
                  onTap: () => onRemove(i),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onRemove(i),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: CnColors.inverseSurface.withValues(alpha: 0.85),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Symbols.close,
                          size: 16, color: Colors.white),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      // With one slot left there is room for a single tile: the gallery.
      if (canAdd && photos.length < kMaxEvidencePhotos - 1)
        _add('Camera', Symbols.photo_camera, onCamera),
      if (canAdd) _add('Gallery', Symbols.image, onGallery),
    ];
    return LayoutBuilder(
      builder: (context, c) {
        const gap = 12.0;
        // Three equal square slots, as in the design.
        final size = (c.maxWidth - 2 * gap) / 3;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final t in tiles.take(kMaxEvidencePhotos))
              SizedBox(width: size, height: size, child: t),
          ],
        );
      },
    );
  }
}

class _DashedBorder extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = CnColors.outlineVariant
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final rrect = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(0.75),
      const Radius.circular(CnRadius.lg),
    );
    final path = Path()..addRRect(rrect);
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, d + 5), paint);
        d += 9;
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
