import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/providers/business_provider.dart';
import '../../../core/utils/rwanda_phone.dart';
import '../../../core/utils/vendor_verification.dart';
import '../../../ui/cn_tokens.dart';
import '../../../ui/widgets/cn_banner.dart';
import '../../../ui/widgets/cn_button.dart';
import '../../../ui/widgets/cn_phone_input.dart';
import '../../../ui/widgets/cn_text_field.dart';
import '../../profile/account_kit.dart';

/// Adds a shop to the signed-in account: who it is and where. Verification (the
/// document and the map point) comes next, on its own screens.
class CreateShopScreen extends ConsumerStatefulWidget {
  const CreateShopScreen({super.key});

  @override
  ConsumerState<CreateShopScreen> createState() => _CreateShopScreenState();
}

class _CreateShopScreenState extends ConsumerState<CreateShopScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  String? _type;
  bool _submitted = false;
  bool _busy = false;
  String? _problem;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _address.dispose();
    super.dispose();
  }

  String? get _typeError => _type == null ? 'Choose what kind of shop you run.' : null;
  String? get _nameError => _name.text.trim().length < 2 ? 'Enter your shop name.' : null;
  String? get _phoneError => _phone.text.trim().isEmpty
      ? 'Enter your shop phone number.'
      : (isRwandaMobile(_phone.text) ? null : 'Enter a Rwandan mobile number, like 788 123 456.');
  String? get _addressError => _address.text.trim().length < 3 ? 'Enter your shop address.' : null;

  Future<void> _create() async {
    setState(() {
      _submitted = true;
      _problem = null;
    });
    if (_typeError != null || _nameError != null || _phoneError != null || _addressError != null) {
      HapticFeedback.mediumImpact();
      return;
    }
    final auth = ref.read(authProvider);
    if (auth is! AuthAuthenticated) {
      setState(() => _problem = 'Please log in again.');
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(businessNotifierProvider.notifier).createBusiness({
        'name': _name.text.trim(),
        'type': _type,
        'contact': {
          'email': auth.user.email,
          'phone': toInternationalRwandaMobile(_phone.text),
        },
        // The map point is found at verification; a guess is never saved.
        'address': {'street': _address.text.trim(), 'city': 'Kigali'},
      });
      ref.invalidate(myBusinessesProvider);
      HapticFeedback.heavyImpact();
      if (mounted) context.go('/business/verify');
    } on ApiException catch (e) {
      if (mounted) setState(() => _problem = e.message);
    } catch (_) {
      if (mounted) setState(() => _problem = "We couldn't add your shop. Please check your connection and try again.");
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          const AccountTopBar(title: 'Add your shop', fallback: '/profile'),
          Expanded(
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(CnSpace.margin, CnSpace.md, CnSpace.margin, CnSpace.xl),
              children: [
                Text('Tell us about your shop',
                    style: CnText.displayMd.copyWith(color: CnColors.primary, height: 1.2)),
                const SizedBox(height: 4),
                Text('Next you will verify it so you can start listing surplus food.',
                    style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
                const SizedBox(height: CnSpace.lg),
                Text('Business type', style: CnText.labelLg.copyWith(color: CnColors.onSurface)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final t in kShopTypes)
                      Semantics(
                        button: true,
                        selected: _type == t.key,
                        label: t.label,
                        excludeSemantics: true,
                        onTap: () => setState(() => _type = t.key),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _type = t.key);
                          },
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 48),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                              decoration: BoxDecoration(
                                color: _type == t.key ? CnColors.forest : CnColors.surfaceContainerLowest,
                                borderRadius: BorderRadius.circular(CnRadius.full),
                                border: Border.all(
                                    color: _type == t.key
                                        ? CnColors.forest
                                        : (_submitted && _typeError != null ? CnColors.orange : CnColors.outlineVariant)),
                              ),
                              child: Text(t.label,
                                  style: CnText.labelLg.copyWith(color: _type == t.key ? CnColors.onPrimary : CnColors.primary)),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                if (_submitted && _typeError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(_typeError!, style: CnText.labelMd.copyWith(color: CnColors.error)),
                  ),
                const SizedBox(height: CnSpace.md),
                CnTextField(
                  label: 'Business name',
                  controller: _name,
                  hint: 'e.g. Simba Supermarket Kimironko',
                  style: CnFieldStyle.card,
                  height: 56,
                  leadingIcon: Symbols.storefront,
                  capitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  errorText: _submitted ? _nameError : null,
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: CnSpace.md),
                Text('Business phone number', style: CnText.labelLg.copyWith(color: CnColors.onSurface)),
                const SizedBox(height: 6),
                CnPhoneInput(
                  controller: _phone,
                  hint: '788 000 000',
                  errorText: _submitted ? _phoneError : null,
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: CnSpace.md),
                CnTextField(
                  label: 'Shop address',
                  controller: _address,
                  hint: 'e.g. KG 9 Ave, Nyarutarama',
                  style: CnFieldStyle.card,
                  height: 56,
                  leadingIcon: Symbols.location_on,
                  capitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.done,
                  errorText: _submitted ? _addressError : null,
                  onChanged: (_) => setState(() {}),
                ),
                if (_problem != null) ...[
                  const SizedBox(height: CnSpace.md),
                  CnBanner.error(_problem!),
                ],
                const SizedBox(height: CnSpace.lg),
                CnButton.cta(
                  label: 'Continue to verification',
                  trailing: Symbols.arrow_forward,
                  loading: _busy,
                  onPressed: _busy ? null : _create,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
