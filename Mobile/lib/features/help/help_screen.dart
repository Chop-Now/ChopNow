import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/providers/platform_settings_provider.dart';
import '../../core/utils/app_links.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_button.dart';
import '../profile/account_kit.dart';
import 'faq_data.dart';
import 'legal_content.dart';

/// Stitch flow 8B: Help & FAQ. The answers are the website's own buyer FAQ,
/// plus two about paying. Stitch's "Was this answer helpful?" thumbs are not
/// built: the server has nowhere to keep them.
class HelpScreen extends ConsumerStatefulWidget {
  const HelpScreen({super.key, this.faqs});

  /// For tests; the app uses [allFaqs].
  final List<FaqItem>? faqs;

  @override
  ConsumerState<HelpScreen> createState() => _HelpScreenState();
}

class _HelpScreenState extends ConsumerState<HelpScreen> {
  final _search = TextEditingController();
  String _category = 'All';
  String? _open; // the question that is expanded

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final all = widget.faqs ?? allFaqs;
    final shown = filterFaqs(all, category: _category, query: _search.text);
    final settings = ref.watch(platformSettingsProvider).valueOrNull;

    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          const AccountTopBar(title: 'Help & FAQ'),
          Expanded(
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(
                  CnSpace.margin, CnSpace.lg, CnSpace.margin, CnSpace.xl),
              children: [
                Text('Frequently Asked Questions',
                    style: CnText.displayMd
                        .copyWith(color: CnColors.primary, height: 1.2)),
                const SizedBox(height: CnSpace.sm),
                Text(
                  'Find quick answers to common questions about rescuing food '
                  'in Kigali.',
                  style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
                ),
                const SizedBox(height: CnSpace.md),
                _SearchField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  onClear: () => setState(_search.clear),
                ),
                const SizedBox(height: CnSpace.md - 4),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final c in faqCategories) ...[
                        _CategoryChip(
                          label: c,
                          selected: c == _category,
                          onTap: () => setState(() => _category = c),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: CnSpace.md),
                if (shown.isEmpty)
                  AccountCard(
                    color: CnColors.surfaceContainerLow,
                    child: Column(
                      children: [
                        const Icon(Symbols.search_off,
                            size: 32, color: CnColors.onSurfaceVariant),
                        const SizedBox(height: 8),
                        Text('No questions match',
                            style: CnText.titleSm
                                .copyWith(color: CnColors.primary)),
                        const SizedBox(height: 4),
                        Text(
                          'Try a different word, or write to us and we will '
                          'reply by email.',
                          textAlign: TextAlign.center,
                          style: CnText.bodyMd
                              .copyWith(color: CnColors.onSurfaceVariant),
                        ),
                      ],
                    ),
                  )
                else
                  for (final f in shown)
                    Padding(
                      padding: const EdgeInsets.only(bottom: CnSpace.sm),
                      child: _FaqTile(
                        item: f,
                        open: _open == f.question,
                        onToggle: () => setState(
                            () => _open = _open == f.question ? null : f.question),
                      ),
                    ),
                const SizedBox(height: CnSpace.md),
                _StillNeedHelp(
                  email: settings?.supportEmail,
                  phone: settings?.supportPhone,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: CnColors.surfaceContainer,
        borderRadius: BorderRadius.circular(CnRadius.full),
      ),
      child: Row(
        children: [
          const Icon(Symbols.search, size: 22, color: CnColors.onSurfaceVariant),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              textInputAction: TextInputAction.search,
              style: CnText.bodyMd.copyWith(color: CnColors.onSurface),
              cursorColor: CnColors.primaryContainer,
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                hintText: 'Search questions, topics or keywords...',
                hintStyle:
                    CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
              ),
            ),
          ),
          if (controller.text.isNotEmpty)
            Semantics(
              button: true,
              label: 'Clear search',
              excludeSemantics: true,
              onTap: onClear,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onClear,
                child: const SizedBox(
                  width: 40,
                  height: 40,
                  child: Icon(Symbols.close,
                      size: 20, color: CnColors.onSurfaceVariant),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? CnColors.forest : CnColors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(CnRadius.full),
            border: selected ? null : Border.all(color: const Color(0xFFDFD9CE)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected) ...[
                const Icon(Symbols.done, size: 16, color: CnColors.sunnyYellow),
                const SizedBox(width: 4),
              ],
              Text(label,
                  style: CnText.labelMd.copyWith(
                      color: selected ? CnColors.onPrimary : CnColors.primary)),
            ],
          ),
        ),
      ),
    );
  }
}

class _FaqTile extends StatelessWidget {
  const _FaqTile({
    required this.item,
    required this.open,
    required this.onToggle,
  });

  final FaqItem item;
  final bool open;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return AccountCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            button: true,
            expanded: open,
            label: item.question,
            excludeSemantics: true,
            onTap: onToggle,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onToggle,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: CnSpace.md, vertical: 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(item.question,
                            style: CnText.bodySemibold.copyWith(
                                color: CnColors.primary, fontSize: 15)),
                      ),
                      const SizedBox(width: 8),
                      AnimatedRotation(
                        turns: open ? 0.5 : 0,
                        duration: const Duration(milliseconds: 180),
                        child: const Icon(Symbols.keyboard_arrow_down,
                            size: 24, color: CnColors.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            alignment: Alignment.topCenter,
            child: open
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(
                        CnSpace.md, 0, CnSpace.md, CnSpace.md),
                    child: Text(item.answer,
                        style: CnText.bodyMd
                            .copyWith(color: CnColors.onSurfaceVariant)),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

class _StillNeedHelp extends StatelessWidget {
  const _StillNeedHelp({this.email, this.phone});

  final String? email;
  final String? phone;

  @override
  Widget build(BuildContext context) {
    return AccountCard(
      color: CnColors.forest,
      padding: const EdgeInsets.all(CnSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: CnColors.onPrimary.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Symbols.chat,
                    size: 20, color: CnColors.sunnyYellow),
              ),
              const SizedBox(width: CnSpace.md - 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Still need help?',
                        style:
                            CnText.titleSm.copyWith(color: CnColors.onPrimary)),
                    Text('We will reply by email',
                        style: CnText.labelMd.copyWith(
                            color: CnColors.onPrimaryContainer,
                            fontWeight: FontWeight.w400)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: CnSpace.md - 4),
          CnButton.filled(
            label: 'Send us a message',
            trailing: Symbols.arrow_forward,
            height: 48,
            onPressed: () => context.push('/contact'),
          ),
          if (email != null) ...[
            const SizedBox(height: CnSpace.sm),
            _ContactLine(
              icon: Symbols.alternate_email,
              text: email!,
              onTap: () => AppLinks.open('mailto:$email'),
            ),
          ],
          if (phone != null) ...[
            const SizedBox(height: 2),
            _ContactLine(
              icon: Symbols.call,
              text: 'Helpline: $phone',
              onTap: () => AppLinks.open('tel:${phone!.replaceAll(' ', '')}'),
            ),
          ],
        ],
      ),
    );
  }
}

class _ContactLine extends StatelessWidget {
  const _ContactLine({required this.icon, required this.text, required this.onTap});

  final IconData icon;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: text,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Row(
            children: [
              Icon(icon, size: 18, color: CnColors.sunnyYellow),
              const SizedBox(width: 10),
              Expanded(
                child: Text(text,
                    style: CnText.labelMd.copyWith(color: CnColors.onPrimary)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
