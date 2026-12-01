import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/utils/app_links.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_button.dart';
import '../profile/account_kit.dart';
import 'legal_content.dart';

/// Stitch flow 8B: Privacy Policy and Terms of Service.
///
/// The text is the website's own (see `legal_content.dart`, generated from
/// Frontend/src/Pages). Stitch drew a short summary; the app shows the full
/// text so the two can never disagree. Tapping a heading in the table of
/// contents scrolls to that section.
class LegalScreen extends StatefulWidget {
  const LegalScreen({super.key, required this.doc, required this.webUrl});

  factory LegalScreen.privacy({Key? key}) => LegalScreen(
      key: key, doc: privacyPolicy, webUrl: AppLinks.privacyPolicy);

  factory LegalScreen.terms({Key? key}) => LegalScreen(
      key: key, doc: termsOfService, webUrl: AppLinks.termsOfService);

  final LegalDoc doc;
  final String webUrl;

  @override
  State<LegalScreen> createState() => _LegalScreenState();
}

class _LegalScreenState extends State<LegalScreen> {
  late final List<GlobalKey> _keys;

  @override
  void initState() {
    super.initState();
    _keys = List.generate(widget.doc.sections.length, (_) => GlobalKey());
  }

  Future<void> _jump(int i) async {
    final ctx = _keys[i].currentContext;
    if (ctx == null) return;
    await Scrollable.ensureVisible(
      ctx,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
      alignment: 0.02,
    );
  }

  @override
  Widget build(BuildContext context) {
    final doc = widget.doc;
    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          AccountTopBar(title: doc.title),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                  CnSpace.margin - 4, 18, CnSpace.margin - 4, CnSpace.xl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Last updated: ${doc.updated}',
                      style: CnText.monoCustom(
                          size: 11,
                          line: 16,
                          tracking: 0.2,
                          color: CnColors.tertiaryContainer)),
                  const SizedBox(height: 6),
                  Semantics(
                    header: true,
                    child: Text(doc.title.toUpperCase(),
                        style: CnText.antonCustom(
                            size: 50, line: 52, color: CnColors.primaryContainer)),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    children: [
                      Text('Table of Contents',
                          style: CnText.monoCustom(
                              size: 11,
                              line: 16,
                              tracking: 0.2,
                              color: CnColors.onSurfaceVariant)),
                      Text('· Tap to jump',
                          style: CnText.monoCustom(
                              size: 11,
                              line: 16,
                              tracking: 0.2,
                              color: CnColors.onSurfaceVariant)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (var i = 0; i < doc.sections.length; i++)
                        _TocChip(
                          label: '${doc.sections[i].number}. ${doc.sections[i].title}',
                          onTap: () => _jump(i),
                        ),
                    ],
                  ),
                  const SizedBox(height: CnSpace.md),
                  for (var i = 0; i < doc.sections.length; i++)
                    Padding(
                      key: _keys[i],
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _SectionCard(section: doc.sections[i]),
                    ),
                  const SizedBox(height: 4),
                  Container(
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
                        Text('Questions about this?',
                            style: CnText.titleSm
                                .copyWith(color: CnColors.primaryContainer)),
                        const SizedBox(height: 4),
                        _TextLink(
                          label: 'Contact us',
                          onTap: () => context.push('/contact'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  CnButton.filled(
                    label: 'Read this on the website',
                    background: CnColors.surfaceContainerLow,
                    foreground: CnColors.primaryContainer,
                    shadow: const [],
                    onPressed: () => AppLinks.open(widget.webUrl),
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

class _TocChip extends StatelessWidget {
  const _TocChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Jump to $label',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(CnRadius.full),
              border: Border.all(color: CnColors.hairline, width: 1.5),
            ),
            child: Text(label,
                style: CnText.labelMd.copyWith(
                    color: CnColors.primaryContainer, fontWeight: FontWeight.w600)),
          ),
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.section});

  final LegalSection section;

  @override
  Widget build(BuildContext context) {
    final heading = section.number.isEmpty
        ? section.title
        : '${section.number}. ${section.title}';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(CnRadius.xl),
        border: Border.all(color: CnColors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(heading.toUpperCase(),
                style: CnText.antonCustom(
                    size: 26, line: 28, color: CnColors.primaryContainer)),
          ),
          const SizedBox(height: CnSpace.sm),
          for (final b in section.blocks) _Block(block: b),
        ],
      ),
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({required this.block});

  final LegalBlock block;

  TextSpan _runs(List<LegalRun> runs) => TextSpan(
        children: [
          for (final r in runs)
            TextSpan(
              text: r.text,
              style: r.bold
                  ? CnText.bodySemibold.copyWith(color: CnColors.onSurface)
                  : null,
            ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final body = CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant);
    switch (block) {
      case LegalHeading(:final text):
        return Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 6),
          child: Text(text,
              style: CnText.titleSm.copyWith(color: CnColors.primary)),
        );
      case LegalParagraph(:final runs):
        return Padding(
          padding: const EdgeInsets.only(bottom: CnSpace.sm + 4),
          child: Text.rich(_runs(runs), style: body),
        );
      case LegalList(:final items, :final ordered):
        return Padding(
          padding: const EdgeInsets.only(bottom: CnSpace.sm + 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < items.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: ordered ? 24 : 16,
                        child: Text(ordered ? '${i + 1}.' : '•', style: body),
                      ),
                      Expanded(child: Text.rich(_runs(items[i]), style: body)),
                    ],
                  ),
                ),
            ],
          ),
        );
    }
  }
}

class _TextLink extends StatelessWidget {
  const _TextLink({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Center(
          child: Text(label,
              style: CnText.labelLg.copyWith(
                  color: CnColors.primaryContainer,
                  decoration: TextDecoration.underline)),
        ),
      ),
    );
  }
}
