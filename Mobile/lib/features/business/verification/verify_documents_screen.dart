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
import '../../profile/account_kit.dart';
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
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          const AccountTopBar(title: 'Upload your documents', fallback: '/business/verify'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                  CnSpace.margin, CnSpace.md, CnSpace.margin, CnSpace.xl),
              children: [
                const StepHeader(step: 2, label: 'Documents'),
                const SizedBox(height: CnSpace.lg),
                Text('DOCUMENT UPLOAD',
                    style: CnText.displayMd.copyWith(color: CnColors.primary, height: 1.2)),
                const SizedBox(height: 4),
                Text('Business license, Tax registration certificate or Trading license',
                    style: CnText.titleSm.copyWith(color: CnColors.onSurface)),
                const SizedBox(height: 4),
                Text('Upload an official Rwandan document to verify your business.',
                    style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
                const SizedBox(height: CnSpace.lg),
                Semantics(
                  button: true,
                  label: 'Choose a file',
                  excludeSemantics: true,
                  onTap: _choose,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _choose,
                    child: Container(
                      padding: const EdgeInsets.all(CnSpace.lg),
                      decoration: BoxDecoration(
                        color: CnColors.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(CnRadius.lg),
                        border: Border.all(
                            color: CnColors.outlineVariant, width: 2, style: BorderStyle.solid),
                      ),
                      child: Column(
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            decoration: const BoxDecoration(
                                color: CnColors.primaryFixed, shape: BoxShape.circle),
                            child: const Icon(Symbols.cloud_upload,
                                size: 32, color: CnColors.primaryContainer),
                          ),
                          const SizedBox(height: 12),
                          Text('Browse files',
                              style: CnText.titleSm.copyWith(color: CnColors.primary)),
                          const SizedBox(height: 2),
                          Text('Accepted formats: PDF, PNG, JPG up to 10MB',
                              textAlign: TextAlign.center,
                              style: CnText.labelMd.copyWith(
                                  color: CnColors.onSurfaceVariant,
                                  fontWeight: FontWeight.w400)),
                          const SizedBox(height: 16),
                          CnButton.filled(
                            label: 'Select from Device',
                            leading: Symbols.add_circle,
                            height: 48,
                            expand: false,
                            loading: _picking,
                            onPressed: _picking ? null : _choose,
                          ),
                        ],
                      ),
                    ),
                  ),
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
                const SizedBox(height: CnSpace.lg),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 2),
                      child: Icon(Symbols.verified_user, size: 16, color: CnColors.onSurfaceVariant),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'We use your document only to verify your business. '
                        'We will notify you in the app once reviewed.',
                        style: CnText.labelMd.copyWith(
                            color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400),
                      ),
                    ),
                  ],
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
    return AccountCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Text('Uploaded Certificate',
                    style: CnText.titleSm.copyWith(color: CnColors.primary)),
              ),
              const SizedBox(width: 8),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                decoration: BoxDecoration(
                  color: CnColors.primaryFixed,
                  borderRadius: BorderRadius.circular(CnRadius.full),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Symbols.check_circle, size: 14, color: CnColors.primaryContainer, fill: 1),
                    const SizedBox(width: 4),
                    Text('Ready',
                        style: CnText.labelSm.copyWith(color: CnColors.onPrimaryFixedVariant)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                    color: CnColors.surfaceContainer, shape: BoxShape.circle),
                child: Icon(isPdf(doc.name) ? Symbols.description : Symbols.image,
                    size: 22, color: CnColors.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(doc.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CnText.bodySemibold.copyWith(color: CnColors.onSurface)),
                    Row(
                      children: [
                        const Icon(Symbols.check_circle, size: 14, color: CnColors.secondary, fill: 1),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text('${fileSizeLabel(doc.bytes)} • Uploaded',
                              style: CnText.labelSm.copyWith(
                                  color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w500)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (!isPdf(doc.name))
                _IconTap(icon: Symbols.visibility, label: 'Preview certificate', onTap: onPreview),
              _IconTap(icon: Symbols.sync, label: 'Replace certificate', onTap: onReplace),
            ],
          ),
        ],
      ),
    );
  }
}

class _IconTap extends StatelessWidget {
  const _IconTap({required this.icon, required this.label, required this.onTap});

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
            width: 44,
            height: 44,
            child: Icon(icon, size: 22, color: CnColors.primaryContainer),
          ),
        ),
      );
}
