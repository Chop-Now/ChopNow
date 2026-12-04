import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/utils/vendor_listing.dart';
import '../../../ui/cn_tokens.dart';
import '../../../ui/widgets/cn_banner.dart';
import '../../../ui/widgets/cn_button.dart';
import '../../../ui/widgets/cn_text_field.dart';
import '../verification/verification_kit.dart' show VerifyPanel;
import 'listing_form_kit.dart';
import 'listing_form_state.dart';

/// Stitch flow 9B, new listing step 1 of 2: photo, name, category, description,
/// prices and stock.
class NewListingStep1Screen extends ConsumerStatefulWidget {
  const NewListingStep1Screen({super.key});

  @override
  ConsumerState<NewListingStep1Screen> createState() => _NewListingStep1State();
}

class _NewListingStep1State extends ConsumerState<NewListingStep1Screen> {
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _original = TextEditingController();
  final _offer = TextEditingController();
  final _stock = TextEditingController();

  bool _submitted = false;
  String? _banner;

  @override
  void initState() {
    super.initState();
    final d = ref.read(listingDraftProvider);
    _name.text = d.name;
    _description.text = d.description;
    _original.text = d.original;
    _offer.text = d.offer;
    _stock.text = d.stock;
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _original.dispose();
    _offer.dispose();
    _stock.dispose();
    super.dispose();
  }

  void _sync() {
    ref.read(listingDraftProvider.notifier).update((d) => d.copyWith(
          name: _name.text,
          description: _description.text,
          original: _original.text,
          offer: _offer.text,
          stock: _stock.text,
        ));
  }

  Future<void> _takePhoto() async {
    setState(() => _banner = null);
    try {
      final shot = await ref.read(listingPhotoTakerProvider)();
      if (shot == null) return;
      ref
          .read(listingDraftProvider.notifier)
          .update((d) => d.copyWith(photo: shot, photoUploaded: false));
      HapticFeedback.selectionClick();
    } catch (_) {
      if (mounted) {
        setState(() => _banner =
            "We couldn't open the camera. Allow camera access for ChopNow in your phone's settings and try again.");
      }
    }
  }

  Future<void> _pickCategory() async {
    final d = ref.read(listingDraftProvider);
    final c = await showChoiceSheet<String>(
      context,
      title: 'Category',
      selected: d.category,
      options: [
        for (final c in kListingCategories) (value: c.key, label: c.label)
      ],
    );
    if (c != null) {
      ref
          .read(listingDraftProvider.notifier)
          .update((x) => x.copyWith(category: c));
    }
  }

  Future<void> _pickUnit() async {
    final d = ref.read(listingDraftProvider);
    final u = await showChoiceSheet<String>(
      context,
      title: 'Units',
      selected: d.unit,
      options: [
        for (final u in kListingUnits)
          (value: u, label: u[0].toUpperCase() + u.substring(1))
      ],
    );
    if (u != null) {
      ref
          .read(listingDraftProvider.notifier)
          .update((x) => x.copyWith(unit: u));
    }
  }

  ListingFormProblems _problems(ListingDraft d) => step1Problems(
        hasPhoto: d.photo != null,
        name: _name.text,
        category: d.category,
        description: _description.text,
        original: _original.text,
        offer: _offer.text,
        stock: _stock.text,
      );

  void _continue() {
    _sync();
    setState(() => _submitted = true);
    if (_problems(ref.read(listingDraftProvider)).any) {
      HapticFeedback.mediumImpact();
      return;
    }
    context.push('/business/listings/new/details');
  }

  void _setStock(int v) {
    _stock.text = '$v';
    _sync();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final d = ref.watch(listingDraftProvider);
    final p = _submitted ? _problems(d) : const ListingFormProblems();
    final original =
        int.tryParse(_original.text.replaceAll(RegExp(r'[ ,]'), '')) ?? 0;
    final offer =
        int.tryParse(_offer.text.replaceAll(RegExp(r'[ ,]'), '')) ?? 0;
    final stock = int.tryParse(_stock.text.trim()) ?? 0;

    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          const VerifyPanel(
            step: 1,
            total: 2,
            phase: 'New listing',
            title: 'Create a surplus listing.',
            fallback: '/business/listings',
          ),
          Expanded(
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(
                  CnSpace.margin, CnSpace.md, CnSpace.margin, CnSpace.xl),
              children: [
                ProductPhotoCard(
                  photo: d.photo,
                  onTake: _takePhoto,
                  onRemove: d.photo == null
                      ? null
                      : () => ref
                          .read(listingDraftProvider.notifier)
                          .update((x) => x.copyWith(clearPhoto: true)),
                  error: p.photo,
                ),
                // The empty card already says this; repeat it only once a photo is in.
                if (d.photo != null) ...[
                  const SizedBox(height: 8),
                  Text('Photos are taken live with the camera.',
                      style: CnText.labelMd.copyWith(
                          color: CnColors.onSurfaceVariant,
                          fontWeight: FontWeight.w400)),
                ],
                if (_banner != null) ...[
                  const SizedBox(height: 12),
                  CnBanner.error(_banner!),
                ],
                const SizedBox(height: CnSpace.md),
                CnTextField(
                  label: 'Product name',
                  controller: _name,
                  hint: 'e.g. French Butter Croissant',
                  style: CnFieldStyle.card,
                  height: 56,
                  capitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.next,
                  errorText: p.name,
                  maxLength: 200,
                  onChanged: (_) => _sync(),
                ),
                const SizedBox(height: CnSpace.md),
                const FormLabel('Category', required: true),
                PickerBox(
                  value: d.category == null ? null : categoryLabel(d.category),
                  hint: 'Select a category',
                  onTap: _pickCategory,
                  semanticsLabel:
                      'Category, ${d.category == null ? 'not chosen' : categoryLabel(d.category)}',
                  error: p.category != null,
                ),
                if (p.category != null) FieldError(p.category!),
                const SizedBox(height: CnSpace.md),
                FormLabel('Description',
                    required: true,
                    trailing: '${_description.text.length} / 500'),
                Container(
                  decoration: BoxDecoration(
                    color: CnColors.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(CnRadius.md),
                    border: Border.all(
                        color: p.description != null
                            ? CnColors.error
                            : CnColors.outlineVariant,
                        width: p.description != null ? 1.5 : 1),
                  ),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: TextField(
                    controller: _description,
                    minLines: 3,
                    maxLines: 5,
                    maxLength: 500,
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: (_) {
                      _sync();
                      setState(() {});
                    },
                    style: CnText.bodyLg.copyWith(color: CnColors.onSurface),
                    decoration: InputDecoration(
                      counterText: '',
                      // The theme pads fields by 20dp; this box has its own
                      // padding, so the text lined up 20dp further in than the
                      // single-line fields beside it.
                      contentPadding: EdgeInsets.zero,
                      isCollapsed: true,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      hintText:
                          'Describe your product (e.g. freshly baked sourdough loaf from this morning)...',
                      hintStyle:
                          CnText.bodyLg.copyWith(color: CnColors.outline),
                    ),
                  ),
                ),
                if (p.description != null) FieldError(p.description!),
                const SizedBox(height: CnSpace.md),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: CnTextField(
                        label: 'Original (RWF)',
                        controller: _original,
                        hint: '4500',
                        style: CnFieldStyle.card,
                        height: 56,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly
                        ],
                        errorText: p.original,
                        maxLength: 7,
                        onChanged: (_) {
                          _sync();
                          setState(() {});
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: CnTextField(
                        label: 'Offer price (RWF)',
                        controller: _offer,
                        hint: '1800',
                        style: CnFieldStyle.card,
                        height: 56,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly
                        ],
                        errorText: p.offer,
                        maxLength: 7,
                        onChanged: (_) {
                          _sync();
                          setState(() {});
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                DiscountPill(original: original, offer: offer, unit: d.unit),
                const SizedBox(height: CnSpace.md),
                // Labels share one row so the stepper and the unit box start
                // on the same line and are the same height.
                const Row(
                  children: [
                    Expanded(
                      flex: 5,
                      child: FormLabel('Stock available today', required: true),
                    ),
                    SizedBox(width: 12),
                    Expanded(flex: 4, child: FormLabel('Unit')),
                  ],
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 5,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: QuantityStepper(
                              value: stock, min: 0, onChanged: _setStock),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 4,
                      child: PickerBox(
                        value: d.unit[0].toUpperCase() + d.unit.substring(1),
                        onTap: _pickUnit,
                        semanticsLabel: 'Units, ${d.unit}',
                        error: p.stock != null,
                        minHeight: 56,
                      ),
                    ),
                  ],
                ),
                if (p.stock != null) FieldError(p.stock!),
                const SizedBox(height: CnSpace.lg),
                CnButton.cta(
                    label: 'Continue to Step 2',
                    trailing: Symbols.arrow_forward,
                    onPressed: _continue),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
