import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/utils/rwanda_phone.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_button.dart';
import '../../ui/widgets/cn_form_page.dart';
import '../../ui/widgets/cn_text_field.dart';

/// What step 1 of vendor sign-up collects, handed to step 2.
class VendorDraft {
  const VendorDraft({
    required this.businessName,
    required this.firstName,
    required this.lastName,
    required this.phone,
    required this.type,
  });

  final String businessName;
  final String firstName;
  final String lastName;

  /// International form, for example `+250788450120`.
  final String phone;

  /// Server business type: farmer, supermarket, bakery or restaurant.
  final String type;
}

class _BusinessType {
  const _BusinessType(this.key, this.label, this.description, this.icon);

  final String key;
  final String label;
  final String description;
  final IconData icon;
}

const List<_BusinessType> _types = [
  _BusinessType('farmer', 'Farmer', 'Fresh produce', Symbols.potted_plant),
  _BusinessType(
    'supermarket',
    'Supermarket',
    'Groceries and packaged goods',
    Symbols.shopping_cart,
  ),
  _BusinessType('bakery', 'Bakery', 'Bread and pastries', Symbols.bakery_dining),
  _BusinessType('restaurant', 'Restaurant', 'Cooked meals', Symbols.restaurant),
];

/// Vendor sign-up, step 1 of 2 (Stitch: "Vendor Account - Step 1 of 2").
class VendorBusinessScreen extends StatefulWidget {
  const VendorBusinessScreen({super.key});

  @override
  State<VendorBusinessScreen> createState() => _VendorBusinessScreenState();
}

class _VendorBusinessScreenState extends State<VendorBusinessScreen> {
  final _name = TextEditingController();
  final _contact = TextEditingController();
  final _phone = TextEditingController();

  String? _type;
  bool _submitted = false;

  @override
  void dispose() {
    _name.dispose();
    _contact.dispose();
    _phone.dispose();
    super.dispose();
  }

  List<String> get _contactParts => _contact.text
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList();

  String? get _nameError => _submitted && _name.text.trim().length < 2
      ? 'Please enter your business name.'
      : null;
  String? get _contactError => _submitted && _contactParts.length < 2
      ? 'Please enter a first and last name.'
      : null;
  String? get _phoneError {
    if (!_submitted) return null;
    if (_phone.text.trim().isEmpty) return 'Please enter a phone number.';
    if (!isRwandaMobile(_phone.text)) {
      return 'Enter a Rwandan mobile number, like 788 000 000.';
    }
    return null;
  }

  String? get _typeError =>
      _submitted && _type == null ? 'Please choose your business type.' : null;

  void _continue() {
    setState(() => _submitted = true);
    if (_nameError != null ||
        _contactError != null ||
        _phoneError != null ||
        _typeError != null) {
      return;
    }
    HapticFeedback.mediumImpact();
    final parts = _contactParts;
    context.push(
      '/auth/register/vendor/location',
      extra: VendorDraft(
        businessName: _name.text.trim(),
        firstName: parts.first,
        lastName: parts.sublist(1).join(' '),
        phone: toInternationalRwandaMobile(_phone.text)!,
        type: _type!,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return CnFormPage(
      onBack: () => context.canPop() ? context.pop() : context.go('/auth/register'),
      topGap: 8,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'SETUP PROGRESS',
                style: CnText.labelSm.copyWith(
                  color: CnColors.onSurfaceVariant,
                  letterSpacing: 0.05 * 11,
                ),
              ),
              Text(
                'Step 1 of 2',
                style: CnText.labelMd.copyWith(
                  color: CnColors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const CnStepBar(fraction: 0.5),
          const SizedBox(height: CnSpace.lg),
          Text(
            'Tell us about your business',
            style: CnText.custom(
              size: 28,
              line: 33.6,
              weight: FontWeight.w800,
              color: CnColors.primary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Tell us about your business to start listing surplus food.',
            style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
          ),
          const SizedBox(height: CnSpace.lg),
          CnTextField(
            label: 'Business name',
            controller: _name,
            hint: 'e.g. Brioche Bakery Kigali',
            textInputAction: TextInputAction.next,
            capitalization: TextCapitalization.words,
            showValidTick: _name.text.trim().length >= 2,
            errorText: _nameError,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: CnSpace.lg),
          CnTextField(
            label: 'Contact person',
            controller: _contact,
            hint: 'e.g. Jean-Paul Habimana',
            textInputAction: TextInputAction.next,
            capitalization: TextCapitalization.words,
            autofillHints: const [AutofillHints.name],
            errorText: _contactError,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: CnSpace.lg),
          _PhoneField(
            controller: _phone,
            errorText: _phoneError,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: CnSpace.lg),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Business type',
                style: CnText.labelLg.copyWith(color: CnColors.primary),
              ),
              Text(
                'Select one',
                style: CnText.labelSm
                    .copyWith(color: CnColors.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: CnSpace.sm),
          Semantics(
            container: true,
            label: 'Select business category',
            // Two cards per row, equal height within a row (the design's grid).
            child: Column(
              children: [
                for (var i = 0; i < _types.length; i += 2) ...[
                  if (i > 0) const SizedBox(height: CnSpace.sm),
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var j = i; j < i + 2 && j < _types.length; j++) ...[
                          if (j > i) const SizedBox(width: CnSpace.sm),
                          Expanded(
                            child: _TypeCard(
                              type: _types[j],
                              selected: _type == _types[j].key,
                              onTap: () => setState(() => _type = _types[j].key),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (_typeError != null)
            Padding(
              padding: const EdgeInsets.only(left: 4, top: 8),
              child: Text(
                _typeError!,
                style: CnText.labelMd.copyWith(color: CnColors.orange),
              ),
            ),
          const SizedBox(height: CnSpace.lg),
          CnButton.cta(
            label: 'Continue to Step 2',
            trailing: Symbols.arrow_forward,
            shadow: CnShadow.md,
            textStyle: CnText.titleSm.copyWith(fontWeight: FontWeight.w700),
            onPressed: _continue,
          ),
        ],
      ),
    );
  }
}

class _PhoneField extends StatelessWidget {
  const _PhoneField({
    required this.controller,
    required this.errorText,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String? errorText;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Business phone number',
          style: CnText.labelMd.copyWith(color: CnColors.primary),
        ),
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 52,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: CnColors.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(CnRadius.base),
                boxShadow: CnShadow.sm,
              ),
              child: Text(
                '🇷🇼 +250',
                style: CnText.labelMd.copyWith(
                  color: CnColors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: CnSpace.sm),
            Expanded(
              child: CnTextField(
                label: '',
                controller: controller,
                hint: '788 000 000',
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.telephoneNumberNational],
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9 ]')),
                  LengthLimitingTextInputFormatter(16),
                ],
                errorText: errorText,
                onChanged: onChanged,
                hideLabel: true,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            const Icon(Symbols.verified_user, size: 14, color: CnColors.secondary),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                'Used for MTN MoMo & Airtel Money payout verification',
                style: CnText.labelSm
                    .copyWith(color: CnColors.onSurfaceVariant),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _TypeCard extends StatelessWidget {
  const _TypeCard({
    required this.type,
    required this.selected,
    required this.onTap,
  });

  final _BusinessType type;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      button: true,
      label: '${type.label}. ${type.description}',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          constraints: const BoxConstraints(minHeight: 116),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: selected ? CnColors.primary : CnColors.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(CnRadius.base),
            boxShadow: selected ? CnShadow.md : CnShadow.sm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: selected
                          ? CnColors.primaryContainer
                          : CnColors.surfaceContainer,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      type.icon,
                      size: 20,
                      fill: selected ? 1 : 0,
                      color: selected
                          ? CnColors.secondaryFixed
                          : CnColors.primary,
                    ),
                  ),
                  Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: selected
                          ? CnColors.secondaryContainer
                          : CnColors.surfaceContainer,
                      shape: BoxShape.circle,
                    ),
                    child: selected
                        ? Center(
                            child: Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: CnColors.primary,
                                shape: BoxShape.circle,
                              ),
                            ),
                          )
                        : null,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Label and description stay together at the bottom of the card.
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    type.label,
                    style: CnText.titleSm.copyWith(
                      fontWeight: FontWeight.w700,
                      color: selected ? CnColors.onPrimary : CnColors.primary,
                    ),
                  ),
                  Text(
                    type.description,
                    maxLines: 2,
                    style: CnText.labelSm.copyWith(
                      height: 1.25,
                      color: selected
                          ? CnColors.primaryFixedDim
                          : CnColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
