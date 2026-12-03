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
import '../../../ui/widgets/cn_header_panel.dart';
import '../../../ui/widgets/cn_text_field.dart';
import '../verification/verify_details_screen.dart' show ShopTypeCard;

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

  String? get _typeError =>
      _type == null ? 'Choose what kind of shop you run.' : null;
  String? get _nameError =>
      _name.text.trim().length < 2 ? 'Enter your shop name.' : null;
  String? get _phoneError => _phone.text.trim().isEmpty
      ? 'Enter your shop phone number.'
      : (isRwandaMobile(_phone.text)
          ? null
          : 'Enter a Rwandan mobile number, like 788 123 456.');
  String? get _addressError =>
      _address.text.trim().length < 3 ? 'Enter your shop address.' : null;

  Future<void> _create() async {
    setState(() {
      _submitted = true;
      _problem = null;
    });
    if (_typeError != null ||
        _nameError != null ||
        _phoneError != null ||
        _addressError != null) {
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
      if (mounted) {
        setState(() => _problem =
            "We couldn't add your shop. Please check your connection and try again.");
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  static const _subtitles = {
    'farmer': 'Fresh produce',
    'supermarket': 'Groceries',
    'bakery': 'Bread and pastries',
    'restaurant': 'Cooked meals',
  };

  Widget _typeRow(int i) {
    Widget card(int j) => j < kShopTypes.length
        ? ShopTypeCard(
            option: kShopTypes[j],
            subtitle: _subtitles[kShopTypes[j].key],
            selected: _type == kShopTypes[j].key,
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _type = kShopTypes[j].key);
            },
          )
        : const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: card(i)),
            const SizedBox(width: 12),
            Expanded(child: card(i + 1)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          CnHeaderPanel(
            onBack: () =>
                context.canPop() ? context.pop() : context.go('/profile'),
            eyebrow: 'Tell us about your shop',
            headline: 'Add your shop.',
            headlineSize: 44,
            bottomPadding: 14,
          ),
          Expanded(
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(CnSpace.margin - 4,
                  CnSpace.md + 4, CnSpace.margin - 4, CnSpace.xl),
              children: [
                Semantics(
                  header: true,
                  child: Text('Business type',
                      style: CnText.bodySemibold
                          .copyWith(color: CnColors.primaryContainer)),
                ),
                const SizedBox(height: 10),
                for (var i = 0; i < kShopTypes.length; i += 2) _typeRow(i),
                if (_submitted && _typeError != null)
                  Padding(
                    padding: const EdgeInsets.only(left: 8, bottom: 4),
                    child: Text(_typeError!,
                        style: CnText.labelSm.copyWith(
                            color: CnColors.error,
                            fontWeight: FontWeight.w500)),
                  ),
                const SizedBox(height: CnSpace.sm),
                CnTextField(
                  label: 'Business name',
                  controller: _name,
                  hint: 'e.g. Kimihurura Bakehouse',
                  style: CnFieldStyle.card,
                  height: 56,
                  capitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  errorText: _submitted ? _nameError : null,
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: CnSpace.md),
                CnTextField(
                  label: 'Business phone number',
                  controller: _phone,
                  hint: '07X XXX XXXX',
                  style: CnFieldStyle.card,
                  height: 56,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]'))
                  ],
                  maxLength: 16,
                  textInputAction: TextInputAction.next,
                  errorText: _submitted ? _phoneError : null,
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: CnSpace.md),
                CnTextField(
                  label: 'Shop address',
                  controller: _address,
                  hint: 'KG 9 Ave, Nyarutarama',
                  style: CnFieldStyle.card,
                  height: 56,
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
