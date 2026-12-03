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
  _BusinessType('farmer', 'Farmer', 'Fresh produce', Symbols.eco),
  _BusinessType(
    'supermarket',
    'Supermarket',
    'Groceries and packaged goods',
    Symbols.storefront,
  ),
  _BusinessType('bakery', 'Bakery', 'Bread and pastries', Symbols.local_fire_department),
  _BusinessType('restaurant', 'Restaurant', 'Cooked meals', Symbols.receipt_long),
];

/// Vendor sign-up, step 1 of 2 (Stitch: "Vendor Account - Step 1 of 2").
class VendorBusinessScreen extends StatefulWidget {
  const VendorBusinessScreen({super.key});

  @override
  State<VendorBusinessScreen> createState() => _VendorBusinessScreenState();
}

class _VendorBusinessScreenState extends State<VendorBusinessScreen> {
  final _name = TextEditingController();
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _phone = TextEditingController();

  String? _type;
  bool _submitted = false;

  @override
  void dispose() {
    _name.dispose();
    _first.dispose();
    _last.dispose();
    _phone.dispose();
    super.dispose();
  }

  String? get _nameError => _submitted && _name.text.trim().length < 2
      ? 'Please enter your business name.'
      : null;
  String? get _contactError => _submitted &&
          (_first.text.trim().isEmpty || _last.text.trim().isEmpty)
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
    context.push(
      '/auth/register/vendor/location',
      extra: VendorDraft(
        businessName: _name.text.trim(),
        firstName: _first.text.trim().split(RegExp(r'\s+')).first,
        lastName: [
          ..._first.text.trim().split(RegExp(r'\s+')).skip(1),
          ..._last.text.trim().split(RegExp(r'\s+')),
        ].where((p) => p.isNotEmpty).join(' '),
        phone: toInternationalRwandaMobile(_phone.text)!,
        type: _type!,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return CnFormPage(
      onBack: () => context.canPop() ? context.pop() : context.go('/auth/register'),
      eyebrow: 'Step 1 of 2',
      step: 1,
      stepCount: 2,
      headline: 'Your business.',
      headlineSize: 42,
      topGap: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CnTextField(
            label: 'Business name',
            controller: _name,
            hint: 'e.g. Kimihurura Bakehouse',
            textInputAction: TextInputAction.next,
            capitalization: TextCapitalization.words,
            errorText: _nameError,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 22),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: CnTextField(
                  label: 'Contact first name',
                  controller: _first,
                  hint: 'First name',
                  textInputAction: TextInputAction.next,
                  capitalization: TextCapitalization.words,
                  autofillHints: const [AutofillHints.givenName],
                  errorText: _contactError,
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: CnTextField(
                  label: 'Contact last name',
                  controller: _last,
                  hint: 'Last name',
                  textInputAction: TextInputAction.next,
                  capitalization: TextCapitalization.words,
                  autofillHints: const [AutofillHints.familyName],
                  errorRing: _contactError != null,
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Text(
            'Business type',
            style: CnText.bodySemibold.copyWith(color: CnColors.primary),
          ),
          const SizedBox(height: 8),
          Semantics(
            container: true,
            label: 'Select business category',
            // Two cards per row, equal height within a row (the design's grid).
            child: Column(
              children: [
                for (var i = 0; i < _types.length; i += 2) ...[
                  if (i > 0) const SizedBox(height: 12),
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var j = i; j < i + 2 && j < _types.length; j++) ...[
                          if (j > i) const SizedBox(width: 12),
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
                style: CnText.labelMd.copyWith(color: CnColors.error),
              ),
            ),
          const SizedBox(height: 22),
          CnTextField(
            label: 'Business phone number',
            controller: _phone,
            hint: '07X XXX XXXX',
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.telephoneNumberNational],
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9 +]')),
              LengthLimitingTextInputFormatter(16),
            ],
            errorText: _phoneError,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 8),
          Text(
            'Used for MoMo or Airtel payout checks.',
            style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          CnButton.cta(
            label: 'Continue to Step 2',
            trailing: Symbols.arrow_forward,
            onPressed: _continue,
          ),
        ],
      ),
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
          constraints: const BoxConstraints(minHeight: 112),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: selected
                ? CnColors.surfaceContainerLow
                : CnColors.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(CnRadius.lg),
            border: Border.all(
              color:
                  selected ? CnColors.primaryContainer : CnColors.outlineVariant,
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: selected
                          ? CnColors.primaryContainer
                          : CnColors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(CnRadius.md - 2),
                    ),
                    child: Icon(
                      type.icon,
                      size: 20,
                      color: selected
                          ? CnColors.secondaryContainer
                          : CnColors.primaryContainer,
                    ),
                  ),
                  if (selected)
                    Container(
                      width: 22,
                      height: 22,
                      decoration: const BoxDecoration(
                        color: CnColors.secondaryContainer,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Symbols.check,
                        size: 14,
                        weight: 700,
                        color: CnColors.primaryContainer,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    type.label,
                    style: CnText.titleSm.copyWith(color: CnColors.primary),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    type.description,
                    maxLines: 2,
                    style: CnText.labelMd.copyWith(
                      fontWeight: FontWeight.w400,
                      color: CnColors.onSurfaceVariant,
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
