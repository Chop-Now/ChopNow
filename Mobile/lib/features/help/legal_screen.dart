import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/utils/app_links.dart';
import '../../ui/cn_tokens.dart';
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
                  CnSpace.margin, CnSpace.lg, CnSpace.margin, CnSpace.xl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(doc.title,
                      style: CnText.displayMd
                          .copyWith(color: CnColors.primary, height: 1.2)),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Symbols.schedule,
                          size: 16, color: CnColors.onSurfaceVariant),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text('Last updated: ${doc.updated}',
                            style: CnText.labelMd.copyWith(
                                color: CnColors.onSurfaceVariant,
                                fontWeight: FontWeight.w400)),
                      ),
                    ],
                  ),
                  const SizedBox(height: CnSpace.md),
                  AccountCard(
                    color: CnColors.surfaceContainerLow,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text('Table of Contents',
                                  style: CnText.titleSm
                                      .copyWith(color: CnColors.primary)),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text('Tap to jump',
                                    textAlign: TextAlign.end,
                                    style: CnText.labelSm.copyWith(
                                        color: CnColors.onSurfaceVariant,
                                        fontWeight: FontWeight.w500)),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: CnSpace.sm + 4),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (var i = 0; i < doc.sections.length; i++)
                              _TocChip(
                                label:
                                    '${doc.sections[i].number}. ${doc.sections[i].title}',
                                onTap: () => _jump(i),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: CnSpace.md),
                  for (var i = 0; i < doc.sections.length; i++)
                    Padding(
                      key: _keys[i],
                      padding: const EdgeInsets.only(bottom: CnSpace.md),
                      child: _SectionCard(section: doc.sections[i]),
                    ),
                  const SizedBox(height: CnSpace.sm),
                  Center(
                    child: Column(
                      children: [
                        Text('Questions about this?',
                            style: CnText.bodyMd
                                .copyWith(color: CnColors.onSurfaceVariant)),
                        _TextLink(
                          label: 'Contact us',
                          onTap: () => context.push('/contact'),
                        ),
                        _TextLink(
                          label: 'Read this on the website',
                          onTap: () => AppLinks.open(widget.webUrl),
                        ),
                      ],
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
              color: CnColors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(CnRadius.full),
              border: Border.all(color: const Color(0xFFDFD9CE)),
            ),
            child: Text(label,
                style: CnText.labelMd.copyWith(color: CnColors.primary)),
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
    return AccountCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (section.number.isNotEmpty) ...[
                Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: CnColors.forest,
                    shape: BoxShape.circle,
                  ),
                  child: Text(section.number,
                      style: CnText.labelMd.copyWith(color: CnColors.sunnyYellow)),
                ),
                const SizedBox(width: CnSpace.md - 4),
              ],
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(section.title,
                      style: CnText.headlineMd
                          .copyWith(color: CnColors.primary, fontSize: 17)),
                ),
              ),
            ],
          ),
          const SizedBox(height: CnSpace.sm + 4),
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
