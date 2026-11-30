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
  DisputeReason('Food was not as described', 'poor_quality', Symbols.restaurant),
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
  final picked = await ImagePicker().pickMultiImage(imageQuality: 80, limit: max);
  final out = <EvidencePhoto>[];
  for (final f in picked.take(max)) {
    out.add(EvidencePhoto(f.name, await f.readAsBytes()));
  }
  return out;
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
  });

  final String orderId;
  final DateTime Function() clock;

  /// How photos are chosen (replaced in tests).
  final EvidencePicker pickPhotos;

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

  Future<void> _addPhotos() async {
    final room = kMaxEvidencePhotos - _photos.length;
    if (room <= 0 || _busy) return;
    try {
      final more = await widget.pickPhotos(room);
      if (!mounted) return;
      setState(() => _photos.addAll(more.take(room)));
    } catch (_) {
      if (mounted) setState(() => _error = 'We could not open your photos. Check that ChopNow may use them.');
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
            for (final p in _photos) MultipartFile.fromBytes(p.bytes, filename: p.name),
          ],
        });
        final up = await ApiClient.instance.post(AppEndpoints.disputeEvidence, data: form);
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
      final created = data is Map ? DateTime.tryParse('${data['createdAt']}') : null;
      final ticket = data is Map ? data['ticketNumber']?.toString() : null;
      if (!mounted) return;
      final receipt = DisputeReceipt(
        reference: (ticket != null && ticket.isNotEmpty) ? '#$ticket' : _referenceFrom(id),
        orderRef: order?.reference ?? '',
        shopName: order?.shopName ?? '',
        issue: reason.label,
        submittedAt: created ?? widget.clock(),
      );
      context.pushReplacement('/orders/${widget.orderId}/dispute/submitted', extra: receipt);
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

    final contact = [
      if (phone != null) phone,
      if (email != null) email,
    ];

    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          OrderTopBar(orderId: widget.orderId),
          Expanded(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(
                  CnSpace.margin, 16, CnSpace.margin, CnSpace.xl + keyboard),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (order != null) ...[
                    _ContextCard(order: order),
                    const SizedBox(height: 24),
                  ],
                  Text('REPORT A PROBLEM',
                      style: CnText.displayMd.copyWith(color: CnColors.primary)),
                  const SizedBox(height: 4),
                  Text(
                    'We’re here to make things right. Tell us what happened with your order.',
                    style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
                  ),
                  const SizedBox(height: 32),
                  Semantics(
                    header: true,
                    child: Text('What went wrong with your order?',
                        style: CnText.headlineMd.copyWith(color: CnColors.onSurface)),
                  ),
                  const SizedBox(height: 8),
                  for (final r in kDisputeReasons) ...[
                    _ReasonTile(
                      reason: r,
                      selected: _reason == r,
                      onTap: () => setState(() => _reason = r),
                    ),
                    const SizedBox(height: 10),
                  ],
                  const SizedBox(height: 22),
                  Text('Describe the issue in detail',
                      style: CnText.titleSm.copyWith(color: CnColors.onSurface)),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    decoration: BoxDecoration(
                      color: CnColors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(CnRadius.base),
                      boxShadow: CnShadow.sm,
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
                          style: CnText.bodyMd.copyWith(color: CnColors.onSurface),
                          cursorColor: CnColors.primary,
                          decoration: InputDecoration(
                            isCollapsed: true,
                            counterText: '',
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            disabledBorder: InputBorder.none,
                            errorBorder: InputBorder.none,
                            focusedErrorBorder: InputBorder.none,
                            filled: false,
                            hintText:
                                'Please describe what was missing, spoiled, or damaged, or what happened with payment...',
                            hintStyle: CnText.bodyMd.copyWith(
                                color: CnColors.onSurfaceVariant.withValues(alpha: 0.7)),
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
                  const SizedBox(height: 24),
                  Text.rich(
                    TextSpan(
                      style: CnText.titleSm.copyWith(color: CnColors.onSurface),
                      children: [
                        const TextSpan(text: 'Add photos '),
                        TextSpan(
                          text: '(optional but recommended)',
                          style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Clear photos help our Kigali team resolve issues much faster.',
                    style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant),
                  ),
                  const SizedBox(height: 12),
                  _PhotoGrid(
                    photos: _photos,
                    onAdd: _addPhotos,
                    onRemove: (i) => setState(() => _photos.removeAt(i)),
                  ),
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.all(CnSpace.md),
                    decoration: BoxDecoration(
                      color: CnColors.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(CnRadius.base),
                      boxShadow: CnShadow.sm,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: const BoxDecoration(
                            color: CnColors.secondaryContainer,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Symbols.mark_email_read,
                              size: 20, color: CnColors.onSecondaryContainer),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Text(
                            contact.isEmpty
                                ? 'Our Kigali support team will review this. We will reply by email to your registered account.'
                                : 'Our Kigali support team will review this. We will reply by email to your registered account. You can also reach us on ${contact.join(' or ')}.',
                            style: CnText.bodyMd.copyWith(color: CnColors.onSurface),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 16),
                    CnBanner.error(_error!),
                  ],
                  const SizedBox(height: 24),
                  CnButton.filled(
                    label: 'Submit report',
                    height: 56,
                    shadow: CnShadow.md,
                    trailing: Symbols.send,
                    loading: _busy,
                    textStyle: CnText.headlineMd,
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
                        style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant),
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
  Widget build(BuildContext context) => OrderCard(
        color: CnColors.surfaceContainerLow,
        radius: CnRadius.lg,
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(
                color: CnColors.primaryFixed,
                shape: BoxShape.circle,
              ),
              child: const Icon(Symbols.receipt_long,
                  size: 20, color: CnColors.onPrimaryFixed),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('ORDER CONTEXT',
                      style: CnText.labelSm.copyWith(color: CnColors.onSurfaceVariant)),
                  Text(
                    'Order ${order.reference}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: CnText.headlineMd.copyWith(color: CnColors.onSurface),
                  ),
                  Text(
                    order.shopName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 120),
              child: OrderStatusPill(order),
            ),
          ],
        ),
      );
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
    final fg = selected ? CnColors.onPrimary : CnColors.onSurface;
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
          padding: const EdgeInsets.all(CnSpace.md),
          decoration: BoxDecoration(
            color: selected ? CnColors.primaryContainer : CnColors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(CnRadius.base),
            boxShadow: selected ? CnShadow.sm : null,
          ),
          child: Row(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: selected
                      ? CnColors.secondaryContainer
                      : CnColors.surfaceContainerHighest,
                  shape: BoxShape.circle,
                ),
                child: selected
                    ? const Icon(Symbols.check,
                        size: 16, color: CnColors.onSecondaryContainer)
                    : null,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(reason.label,
                    style: CnText.bodySemibold.copyWith(color: fg)),
              ),
              const SizedBox(width: 8),
              Icon(
                reason.icon,
                size: 22,
                color: selected ? CnColors.primaryFixedDim : CnColors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Up to three tiles: one to add a photo, then the photos chosen (each can be removed).
class _PhotoGrid extends StatelessWidget {
  const _PhotoGrid({required this.photos, required this.onAdd, required this.onRemove});

  final List<EvidencePhoto> photos;
  final VoidCallback onAdd;
  final ValueChanged<int> onRemove;

  @override
  Widget build(BuildContext context) {
    final canAdd = photos.length < kMaxEvidencePhotos;
    final tiles = <Widget>[
      if (canAdd)
        Semantics(
          button: true,
          label: 'Add a photo',
          excludeSemantics: true,
          onTap: onAdd,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onAdd,
            child: Container(
              constraints: const BoxConstraints(minHeight: 120),
              padding: const EdgeInsets.all(CnSpace.sm),
              decoration: BoxDecoration(
                color: CnColors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(CnRadius.base),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(
                      color: CnColors.primaryFixed,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Symbols.photo_camera,
                        size: 20, color: CnColors.onPrimaryFixed),
                  ),
                  const SizedBox(height: 6),
                  Text('Take photo or upload',
                      textAlign: TextAlign.center,
                      style: CnText.labelSm.copyWith(color: CnColors.primary)),
                  Text('Packaging, item, or MoMo SMS',
                      textAlign: TextAlign.center,
                      style: CnText.labelSm.copyWith(
                          color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                ],
              ),
            ),
          ),
        ),
      for (var i = 0; i < photos.length; i++)
        ClipRRect(
          borderRadius: BorderRadius.circular(CnRadius.base),
          child: SizedBox(
            height: 120,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.memory(photos[i].bytes, fit: BoxFit.cover, gaplessPlayback: true),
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
                        child: const Icon(Symbols.close, size: 16, color: Colors.white),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
    ];
    // Three equal slots in a row; the row is as tall as its tallest tile.
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < kMaxEvidencePhotos; i++) ...[
            if (i > 0) const SizedBox(width: CnSpace.sm),
            Expanded(child: i < tiles.length ? tiles[i] : const SizedBox.shrink()),
          ],
        ],
      ),
    );
  }
}
