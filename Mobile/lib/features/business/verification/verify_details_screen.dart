import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_endpoints.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/models/business_model.dart';
import '../../../core/utils/delivery_spot.dart' show shopLocationProblem;
import '../../../core/providers/business_provider.dart';
import '../../../core/utils/rwanda_phone.dart';
import '../../../core/utils/vendor_verification.dart';
import '../../../ui/cn_tokens.dart';
import '../../../ui/widgets/cn_banner.dart';
import '../../../ui/widgets/cn_button.dart';
import '../../../ui/widgets/cn_phone_input.dart';
import '../../../ui/widgets/cn_text_field.dart';
import '../../profile/account_kit.dart';
import 'verification_kit.dart';
import 'verification_state.dart';

/// Stitch flow 9A, step 1 of 3: business details (type, name, phone, location).
class VerifyDetailsScreen extends ConsumerStatefulWidget {
  const VerifyDetailsScreen({super.key});

  @override
  ConsumerState<VerifyDetailsScreen> createState() => _VerifyDetailsScreenState();
}

class _VerifyDetailsScreenState extends ConsumerState<VerifyDetailsScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _addressFocus = FocusNode();

  bool _submitted = false;
  bool _busy = false;
  bool _locating = false;
  String? _problem;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _address.dispose();
    _addressFocus.dispose();
    super.dispose();
  }

  /// The shop the fields were last filled from. The form is filled ONCE per
  /// shop: refilling on every change would undo a vendor clearing a field.
  String? _filledFor;

  void _fill(VerificationDraft d) {
    if (d.seededFor == null || d.seededFor == _filledFor) return;
    _filledFor = d.seededFor;
    _name.text = d.name;
    _phone.text = _national(d.phone);
    _address.text = d.address;
  }

  static String _national(String stored) {
    final c = normalizeRwandaMobile(stored);
    if (c == null) return stored;
    final n = c.substring(3);
    return '${n.substring(0, 3)} ${n.substring(3, 6)} ${n.substring(6)}';
  }

  ({String? type, String? name, String? phone, String? location}) _errors(VerificationDraft d) =>
      detailsProblems(
        type: d.type,
        name: _name.text,
        phone: _phone.text,
        coordinates: d.coords,
        address: _address.text,
      );

  Future<void> _useMyLocation() async {
    setState(() {
      _locating = true;
      _problem = null;
    });
    try {
      final here = await ref.read(shopLocatorProvider).current();
      final issue = shopLocationProblem(here.coords);
      if (issue != null) throw issue;
      if (!mounted) return;
      final address = here.address.isEmpty ? _address.text.trim() : here.address;
      _address.text = address;
      ref.read(verificationDraftProvider.notifier).setPlace(address: address, coords: here.coords);
      HapticFeedback.selectionClick();
    } catch (e) {
      if (mounted) setState(() => _problem = e is String ? e : "We couldn't find your location. Type the address instead.");
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _continue(Business shop) async {
    final notifier = ref.read(verificationDraftProvider.notifier);
    notifier.setName(_name.text);
    notifier.setPhone(_phone.text);
    notifier.setAddress(_address.text);
    setState(() {
      _submitted = true;
      _problem = null;
    });
    final d = ref.read(verificationDraftProvider);
    final e = _errors(d);
    if (e.type != null || e.name != null || e.phone != null || e.location != null) return;

    setState(() => _busy = true);
    try {
      // Save what the server can keep now, so leaving and coming back finds it.
      final phone = toInternationalRwandaMobile(_phone.text);
      final changed = _name.text.trim() != shop.name ||
          d.type != shop.type ||
          (phone != null && phone != shop.phone);
      if (changed) {
        await ApiClient.instance.put(AppEndpoints.businessById(shop.id), data: {
          'name': _name.text.trim(),
          if (d.type != null) 'type': d.type,
          if (phone != null) 'phone': phone,
        });
        ref.invalidate(myBusinessesProvider);
      }
      if (mounted) context.push('/business/verify/documents');
    } on DioException catch (err) {
      if (mounted) setState(() => _problem = ApiException.fromDioError(err).message);
    } catch (_) {
      if (mounted) setState(() => _problem = "We couldn't save your details. Please try again.");
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final shop = ref.watch(myShopProvider);
    ref.listen<VerificationDraft>(verificationDraftProvider, (_, next) => _fill(next));

    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          const AccountTopBar(title: 'Verify your business', fallback: '/home'),
          Expanded(
            child: shop.when(
              loading: () => const Center(
                  child: CircularProgressIndicator(color: CnColors.primaryContainer)),
              error: (_, __) => _Retry(onRetry: () => ref.invalidate(myBusinessesProvider)),
              data: (b) {
                if (b == null) return const _NoShop();
                final stage = stageOf(b);
                if (stage != VerificationStage.details && stage != VerificationStage.needsAction) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (!mounted) return;
                    context.go(stage == VerificationStage.approved
                        ? '/business/dashboard'
                        : '/business/pending-review');
                  });
                  return const SizedBox.shrink();
                }
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (!mounted) return;
                  ref.read(verificationDraftProvider.notifier).seed(b);
                  _fill(ref.read(verificationDraftProvider));
                });
                return _form(b);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _form(Business shop) {
    final d = ref.watch(verificationDraftProvider);
    final e = _submitted ? _errors(d) : (type: null, name: null, phone: null, location: null);
    final options = shopTypeOptions(shop.type);

    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(CnSpace.margin, CnSpace.md, CnSpace.margin, CnSpace.xl),
      children: [
        const StepHeader(step: 1, label: 'Business Details'),
        const SizedBox(height: CnSpace.lg),
        Text('VERIFY YOUR BUSINESS',
            style: CnText.displayMd.copyWith(color: CnColors.primary, height: 1.2)),
        const SizedBox(height: 4),
        Text('Provide your Kigali business information to begin listing surplus food.',
            style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
        const SizedBox(height: CnSpace.lg),
        Row(
          children: [
            Expanded(child: Text('Business type', style: CnText.labelLg.copyWith(color: CnColors.onSurface))),
            Text('Select one',
                style: CnText.labelSm.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w500)),
          ],
        ),
        const SizedBox(height: 8),
        for (var i = 0; i < options.length; i += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _TypeCard(
                      option: options[i],
                      selected: d.type == options[i].key,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        ref.read(verificationDraftProvider.notifier).setType(options[i].key);
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: i + 1 < options.length
                        ? _TypeCard(
                            option: options[i + 1],
                            selected: d.type == options[i + 1].key,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              ref.read(verificationDraftProvider.notifier).setType(options[i + 1].key);
                            },
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ),
        if (e.type != null) _FieldError(e.type!),
        const SizedBox(height: CnSpace.lg),
        CnTextField(
          label: 'Business name (as registered)',
          controller: _name,
          hint: 'e.g. Simba Supermarket Kimironko',
          style: CnFieldStyle.card,
          height: 56,
          leadingIcon: Symbols.storefront,
          textInputAction: TextInputAction.next,
          capitalization: TextCapitalization.words,
          errorText: e.name,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: CnSpace.md),
        Text('Business phone number', style: CnText.labelLg.copyWith(color: CnColors.onSurface)),
        const SizedBox(height: 6),
        CnPhoneInput(
          controller: _phone,
          hint: '788 000 000',
          errorText: e.phone,
          textInputAction: TextInputAction.next,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            const Icon(Symbols.verified_user, size: 14, color: CnColors.onSurfaceVariant),
            const SizedBox(width: 6),
            Expanded(
              child: Text('Used for order and payout notifications',
                  style: CnText.labelSm.copyWith(
                      color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w500)),
            ),
          ],
        ),
        const SizedBox(height: CnSpace.lg),
        Text('Business location in Kigali',
            style: CnText.labelLg.copyWith(color: CnColors.onSurface)),
        const SizedBox(height: 8),
        AccountCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(
                        color: CnColors.primaryFixed, shape: BoxShape.circle),
                    child: const Icon(Symbols.store, size: 22, color: CnColors.primaryContainer),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          d.coords != null ? 'Location set on the map' : 'Where customers collect',
                          style: CnText.titleSm.copyWith(color: CnColors.primary),
                        ),
                        Text(
                          d.coords != null
                              ? 'Customers and couriers will find you here'
                              : 'Set it with GPS or type the address',
                          style: CnText.labelMd.copyWith(
                              color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400),
                        ),
                      ],
                    ),
                  ),
                  if (d.coords != null)
                    const Icon(Symbols.check_circle, size: 22, color: CnColors.primaryContainer, fill: 1),
                ],
              ),
              const SizedBox(height: 12),
              CnTextField(
                label: 'Address',
                controller: _address,
                hint: 'KG 9 Ave, House 14, Nyarutarama',
                style: CnFieldStyle.pill,
                height: 52,
                horizontalPadding: 16,
                leadingIcon: Symbols.place,
                focusNode: _addressFocus,
                textInputAction: TextInputAction.done,
                errorText: e.location,
                onChanged: (v) {
                  ref.read(verificationDraftProvider.notifier).setAddress(v);
                  setState(() {});
                },
              ),
              const SizedBox(height: 12),
              CnButton.outlined(
                label: 'Use my current location',
                leading: Symbols.my_location,
                loading: _locating,
                onPressed: _locating ? null : _useMyLocation,
              ),
              Center(
                child: CnButton.text(
                  label: 'Or enter address manually',
                  onPressed: () => _addressFocus.requestFocus(),
                ),
              ),
            ],
          ),
        ),
        if (_problem != null) ...[
          const SizedBox(height: CnSpace.md),
          CnBanner.error(_problem!),
        ],
        const SizedBox(height: CnSpace.lg),
        CnButton.cta(
          label: 'Continue to Documents',
          trailing: Symbols.arrow_forward,
          loading: _busy,
          onPressed: _busy ? null : () => _continue(shop),
          textStyle: CnText.labelLg,
        ),
        const SizedBox(height: 8),
        Center(
          child: Text('Next you will upload a business certificate',
              style: CnText.labelMd.copyWith(
                  color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
        ),
      ],
    );
  }
}

class _TypeCard extends StatelessWidget {
  const _TypeCard({required this.option, required this.selected, required this.onTap});

  final ShopTypeOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '${option.label}, ${option.subtitle}',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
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
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: selected ? CnColors.primaryContainer : CnColors.surfaceContainer,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(shopTypeIcon(option.key),
                        size: 22,
                        color: selected ? CnColors.secondaryFixed : CnColors.primary),
                  ),
                  AnimatedScale(
                    duration: const Duration(milliseconds: 220),
                    scale: selected ? 1 : 0,
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: const BoxDecoration(
                          color: CnColors.secondary, shape: BoxShape.circle),
                      child: const Icon(Symbols.check, size: 14, color: CnColors.onPrimary),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(option.label,
                      style: CnText.titleSm.copyWith(
                          color: selected ? CnColors.onPrimary : CnColors.onSurface)),
                  Text(option.subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: CnText.labelSm.copyWith(
                          color: selected ? CnColors.onPrimaryContainer : CnColors.onSurfaceVariant,
                          fontWeight: FontWeight.w500)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FieldError extends StatelessWidget {
  const _FieldError(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 8, top: 6),
        child: Text(text,
            style: CnText.labelSm.copyWith(color: CnColors.error, fontWeight: FontWeight.w500)),
      );
}

class _Retry extends StatelessWidget {
  const _Retry({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(CnSpace.margin),
        children: [
          const SizedBox(height: 80),
          Text("We couldn't load your business",
              textAlign: TextAlign.center,
              style: CnText.headlineMd.copyWith(color: CnColors.primary)),
          const SizedBox(height: 8),
          Text('Check your connection and try again.',
              textAlign: TextAlign.center,
              style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
          const SizedBox(height: 24),
          Center(child: CnButton.filled(label: 'Try again', expand: false, onPressed: onRetry)),
        ],
      );
}

class _NoShop extends StatelessWidget {
  const _NoShop();

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(CnSpace.margin),
        children: [
          const SizedBox(height: 60),
          const Icon(Symbols.storefront, size: 56, color: CnColors.primaryContainer),
          const SizedBox(height: 16),
          Text('ADD YOUR SHOP FIRST',
              textAlign: TextAlign.center,
              style: CnText.headlineLg.copyWith(color: CnColors.primary)),
          const SizedBox(height: 8),
          Text('Tell us about your business, then we can verify it.',
              textAlign: TextAlign.center,
              style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
          const SizedBox(height: 24),
          CnButton.filled(
            label: 'Add my shop',
            onPressed: () => context.push('/business/create'),
          ),
        ],
      );
}
