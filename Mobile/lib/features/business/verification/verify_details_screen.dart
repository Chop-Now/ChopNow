import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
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
import '../../../ui/widgets/shop_location_map.dart';
import '../../../ui/widgets/cn_text_field.dart';
import 'verification_kit.dart';
import 'verification_state.dart';

/// Stitch flow 9A, step 1 of 3: business details (type, name, phone, location).
class VerifyDetailsScreen extends ConsumerStatefulWidget {
  const VerifyDetailsScreen({super.key});

  @override
  ConsumerState<VerifyDetailsScreen> createState() =>
      _VerifyDetailsScreenState();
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
    return '0${n.substring(0, 3)} ${n.substring(3, 6)} ${n.substring(6)}';
  }

  ({String? type, String? name, String? phone, String? location}) _errors(
          VerificationDraft d) =>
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
      final address =
          here.address.isEmpty ? _address.text.trim() : here.address;
      _address.text = address;
      ref
          .read(verificationDraftProvider.notifier)
          .setPlace(address: address, coords: here.coords);
      HapticFeedback.selectionClick();
    } catch (e) {
      if (mounted) {
        setState(() => _problem = e is String
            ? e
            : "We couldn't find your location. Type the address instead.");
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  /// The person tapped the map: the pin moves there, if that is a real place in Rwanda.
  void _pickOnMap(LatLng at) {
    final coords = [at.longitude, at.latitude];
    final issue = shopLocationProblem(coords);
    HapticFeedback.selectionClick();
    if (issue != null) {
      setState(() => _problem = issue);
      return;
    }
    setState(() => _problem = null);
    ref
        .read(verificationDraftProvider.notifier)
        .setPlace(address: _address.text.trim(), coords: coords);
  }

  /// A typed address puts the pin on the map so it can be checked.
  Future<void> _showTypedAddress() async {
    final text = _address.text.trim();
    final d = ref.read(verificationDraftProvider);
    if (text.length < 3 || (d.coords != null && d.coordsFor == text)) return;
    final found = await ref.read(shopLocatorProvider).lookup(text);
    if (!mounted || found == null || _address.text.trim() != text) return;
    if (shopLocationProblem(found) != null) return;
    ref
        .read(verificationDraftProvider.notifier)
        .setPlace(address: text, coords: found);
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
    if (e.type != null ||
        e.name != null ||
        e.phone != null ||
        e.location != null) {
      return;
    }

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
      if (mounted) {
        setState(() => _problem = ApiException.fromDioError(err).message);
      }
    } catch (_) {
      if (mounted) {
        setState(() =>
            _problem = "We couldn't save your details. Please try again.");
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final shop = ref.watch(myShopProvider);
    ref.listen<VerificationDraft>(
        verificationDraftProvider, (_, next) => _fill(next));

    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          const VerifyPanel(
            step: 1,
            phase: 'Verify your business',
            title: 'Business details.',
            fallback: '/home',
          ),
          Expanded(
            child: shop.when(
              loading: () => const Center(
                  child: CircularProgressIndicator(
                      color: CnColors.primaryContainer)),
              error: (_, __) =>
                  _Retry(onRetry: () => ref.invalidate(myBusinessesProvider)),
              data: (b) {
                if (b == null) return const _NoShop();
                final stage = stageOf(b);
                if (stage != VerificationStage.details &&
                    stage != VerificationStage.needsAction) {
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
    final e = _submitted
        ? _errors(d)
        : (type: null, name: null, phone: null, location: null);
    final options = shopTypeOptions(shop.type);

    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(
          CnSpace.margin - 4, CnSpace.md + 4, CnSpace.margin - 4, CnSpace.xl),
      children: [
        for (var i = 0; i < options.length; i += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: ShopTypeCard(
                      option: options[i],
                      selected: d.type == options[i].key,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        ref
                            .read(verificationDraftProvider.notifier)
                            .setType(options[i].key);
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: i + 1 < options.length
                        ? ShopTypeCard(
                            option: options[i + 1],
                            selected: d.type == options[i + 1].key,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              ref
                                  .read(verificationDraftProvider.notifier)
                                  .setType(options[i + 1].key);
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
          textInputAction: TextInputAction.next,
          capitalization: TextCapitalization.words,
          errorText: e.name,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: CnSpace.md),
        CnTextField(
          label: 'Business phone number',
          controller: _phone,
          hint: '0788 000 000',
          style: CnFieldStyle.card,
          height: 56,
          keyboardType: TextInputType.phone,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]'))
          ],
          maxLength: 16,
          textInputAction: TextInputAction.next,
          errorText: e.phone,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: CnSpace.lg),
        Semantics(
          header: true,
          child: Text('BUSINESS LOCATION IN KIGALI',
              style: CnText.antonCustom(
                  size: 22, line: 26, color: CnColors.primary)),
        ),
        const SizedBox(height: 12),
        CnButton.outlined(
          label: 'Use my current location',
          loading: _locating,
          onPressed: _locating ? null : _useMyLocation,
        ),
        const SizedBox(height: CnSpace.md),
        CnTextField(
          label: 'Address',
          controller: _address,
          hint: 'KG 9 Ave, House 14, Nyarutarama',
          style: CnFieldStyle.card,
          height: 56,
          focusNode: _addressFocus,
          textInputAction: TextInputAction.done,
          errorText: e.location,
          onChanged: (v) {
            ref.read(verificationDraftProvider.notifier).setAddress(v);
            setState(() {});
          },
          onSubmitted: (_) => _showTypedAddress(),
        ),
        const SizedBox(height: 12),
        ShopLocationMap(
          point: d.coords == null ? null : LatLng(d.coords![1], d.coords![0]),
          addressLabel: _address.text.trim().isEmpty ? null : _address.text.trim(),
          onPick: _pickOnMap,
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: CnColors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(CnRadius.md),
          ),
          child: Row(
            children: [
              Icon(d.coords != null ? Symbols.check : Symbols.info,
                  size: 20, color: CnColors.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  d.coords != null
                      ? 'Location set on the map.'
                      : 'Use your location or type the address.',
                  style: CnText.bodyMd.copyWith(color: CnColors.onSurface),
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
      ],
    );
  }
}

/// One of the four business-type cards (also used when adding a shop).
class ShopTypeCard extends StatelessWidget {
  const ShopTypeCard(
      {super.key,
      required this.option,
      required this.selected,
      required this.onTap,
      this.subtitle});

  final ShopTypeOption option;

  /// Replaces the option's own subtitle.
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '${option.label}, ${subtitle ?? option.subtitle}',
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
            color: selected
                ? CnColors.surfaceContainerLow
                : CnColors.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(CnRadius.lg),
            border: Border.all(
              color: selected
                  ? CnColors.primaryContainer
                  : CnColors.outlineVariant,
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
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: selected
                          ? CnColors.primaryContainer
                          : CnColors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(CnRadius.md - 2),
                    ),
                    child: Icon(shopTypeIcon(option.key),
                        size: 22,
                        color: selected
                            ? CnColors.secondaryContainer
                            : CnColors.primary),
                  ),
                  AnimatedScale(
                    duration: const Duration(milliseconds: 220),
                    scale: selected ? 1 : 0,
                    child: Container(
                      width: 24,
                      height: 24,
                      decoration: const BoxDecoration(
                          color: CnColors.secondaryContainer,
                          shape: BoxShape.circle),
                      child: const Icon(Symbols.check,
                          size: 16, color: CnColors.primaryContainer),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(option.label,
                      style: CnText.titleSm.copyWith(color: CnColors.primary)),
                  const SizedBox(height: 2),
                  Text(subtitle ?? option.subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: CnText.bodyMd
                          .copyWith(color: CnColors.onSurfaceVariant)),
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
            style: CnText.labelSm
                .copyWith(color: CnColors.error, fontWeight: FontWeight.w500)),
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
          Center(
              child: CnButton.filled(
                  label: 'Try again', expand: false, onPressed: onRetry)),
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
          const Icon(Symbols.storefront,
              size: 56, color: CnColors.primaryContainer),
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
