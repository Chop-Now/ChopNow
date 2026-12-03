import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/utils/vendor_verification.dart';
import '../../../ui/cn_tokens.dart';
import '../../../ui/widgets/cn_banner.dart';
import '../../../ui/widgets/cn_button.dart';
import 'verification_kit.dart';
import 'verification_state.dart';
import '../../../ui/widgets/cn_sheet.dart';

/// Stitch flow 9A, step 2 of 3: upload the business certificate (PDF, PNG or
/// JPG up to 10 MB).
class VerifyDocumentsScreen extends ConsumerStatefulWidget {
  const VerifyDocumentsScreen({super.key});

  @override
  ConsumerState<VerifyDocumentsScreen> createState() => _VerifyDocumentsScreenState();
}

class _VerifyDocumentsScreenState extends ConsumerState<VerifyDocumentsScreen> {
  String? _problem;
  bool _picking = false;

  Future<void> _choose() async {
    if (_picking) return;
    setState(() {
      _picking = true;
      _problem = null;
    });
    try {
      final doc = await ref.read(documentPickerProvider)();
      if (doc == null) return;
      final issue = documentProblem(name: doc.name, bytes: doc.bytes);
      if (issue != null) {
        if (mounted) setState(() => _problem = issue);
        return;
      }
      ref.read(verificationDraftProvider.notifier).setDocument(doc);
      HapticFeedback.mediumImpact();
    } catch (_) {
      if (mounted) setState(() => _problem = "We couldn't open that file. Please try another.");
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  void _preview(PickedDoc doc) {
    if (isPdf(doc.name)) return;
    showDialog<void>(
      context: context,
      useRootNavigator: false,
      barrierColor: kCnScrim,
      builder: (ctx) => CnDialog(
        title: 'Preview document',
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              constraints: const BoxConstraints(maxHeight: 320),
              decoration: BoxDecoration(
                color: CnColors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(CnRadius.base),
              ),
              clipBehavior: Clip.antiAlias,
              child: Image.file(
                File(doc.path),
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text("We can't show a preview of this file.",
                      style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(doc.name,
                textAlign: TextAlign.center,
                style: CnText.labelMd.copyWith(color: CnColors.primaryContainer)),
          ],
        ),
        actions: [
          CnDialogButton(
            label: 'Close',
            kind: CnDialogKind.primary,
            onTap: () => Navigator.pop(ctx),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final doc = ref.watch(verificationDraftProvider.select((d) => d.document));

    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          const VerifyPanel(
            step: 2,
            phase: 'Verify your business',
            title: 'Upload your documents.',
            fallback: '/business/verify',
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                  CnSpace.margin - 4, CnSpace.md + 4, CnSpace.margin - 4, CnSpace.xl),
              children: [
                Text('One of: business license, tax registration certificate or trading license.',
                    style: CnText.bodyLg.copyWith(color: CnColors.onSurfaceVariant)),
                const SizedBox(height: CnSpace.md),
                Semantics(
                  button: true,
                  label: 'Choose a file',
                  excludeSemantics: true,
                  onTap: _choose,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _choose,
                    child: CustomPaint(
                      foregroundPainter: const _DashedBorder(
                        color: CnColors.outlineVariant,
                        radius: CnRadius.lg,
                      ),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                            horizontal: CnSpace.lg, vertical: 40),
                        decoration: BoxDecoration(
                          color: CnColors.surfaceContainerLow.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(CnRadius.lg),
                        ),
                        child: Column(
                          children: [
                            const Icon(Symbols.image,
                                size: 40, color: CnColors.primary),
                            const SizedBox(height: 12),
                            Text('Choose a file',
                                style: CnText.titleSm.copyWith(color: CnColors.primary)),
                            const SizedBox(height: 4),
                            Text('PDF, PNG, JPG up to 10 MB',
                                textAlign: TextAlign.center,
                                style: CnText.labelMd.copyWith(
                                    color: CnColors.onSurfaceVariant,
                                    fontWeight: FontWeight.w400)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: CnSpace.md),
                Row(
                  children: [
                    Expanded(
                      child: _CreamButton(
                          label: 'Browse files',
                          onTap: _picking ? null : _choose),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _CreamButton(
                          label: 'Select from Device',
                          onTap: _picking ? null : _choose),
                    ),
                  ],
                ),
                if (_problem != null) ...[
                  const SizedBox(height: CnSpace.md),
                  CnBanner.error(_problem!),
                ],
                AnimatedSize(
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOut,
                  alignment: Alignment.topCenter,
                  child: doc == null
                      ? const SizedBox(width: double.infinity)
                      : Padding(
                          padding: const EdgeInsets.only(top: CnSpace.lg),
                          child: _Uploaded(
                            doc: doc,
                            onPreview: () => _preview(doc),
                            onReplace: _choose,
                          ),
                        ),
                ),
                const SizedBox(height: CnSpace.md),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: CnColors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(CnRadius.md),
                  ),
                  child: Row(
                    children: [
                      const Icon(Symbols.shield, size: 20, color: CnColors.primary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'We use your document only to verify your business.',
                          style: CnText.bodyMd.copyWith(color: CnColors.onSurface),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: CnSpace.lg),
                CnButton.cta(
                  label: 'Continue to Step 3',
                  trailing: Symbols.arrow_forward,
                  onPressed: doc == null ? null : () => context.push('/business/verify/review'),
                  textStyle: CnText.labelLg,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Uploaded extends StatelessWidget {
  const _Uploaded({required this.doc, required this.onPreview, required this.onReplace});

  final PickedDoc doc;
  final VoidCallback onPreview;
  final VoidCallback onReplace;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: CnColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(CnRadius.lg),
        border: Border.all(color: CnColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: const BoxDecoration(
                    color: CnColors.secondaryContainer, shape: BoxShape.circle),
                child: Icon(isPdf(doc.name) ? Symbols.receipt_long : Symbols.image,
                    size: 24, color: CnColors.primaryContainer),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(doc.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CnText.bodySemibold.copyWith(color: CnColors.primary)),
                    Text('${fileSizeLabel(doc.bytes)} · Uploaded',
                        style: CnText.labelMd.copyWith(
                            color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              if (!isPdf(doc.name)) ...[
                Expanded(child: _CreamButton(label: 'Preview certificate', onTap: onPreview)),
                const SizedBox(width: 10),
              ],
              Expanded(child: _CreamButton(label: 'Replace certificate', onTap: onReplace)),
            ],
          ),
        ],
      ),
    );
  }
}

/// A cream pill button with a hairline border (design I3).
class _CreamButton extends StatelessWidget {
  const _CreamButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => CnButton.filled(
        label: label,
        height: 48,
        background: CnColors.surfaceContainerLow,
        foreground: CnColors.primary,
        border: CnColors.outlineVariant,
        shadow: const [],
        textStyle: CnText.labelMd.copyWith(fontWeight: FontWeight.w700),
        onPressed: onTap,
      );
}

/// The dashed outline of the upload tile.
class _DashedBorder extends CustomPainter {
  const _DashedBorder({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(
          Offset.zero & size, Radius.circular(radius)));
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, d + 8), paint);
        d += 14;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorder old) =>
      old.color != color || old.radius != radius;
}
