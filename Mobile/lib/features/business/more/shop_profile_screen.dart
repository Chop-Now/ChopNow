import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_endpoints.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/models/business_model.dart';
import '../../../core/providers/business_provider.dart';
import '../../../core/utils/rwanda_phone.dart';
import '../../../core/utils/vendor_dashboard.dart' show storeState;
import '../../../ui/cn_tokens.dart';
import '../../../ui/widgets/cn_banner.dart';
import '../../../ui/widgets/cn_button.dart';
import '../../../ui/widgets/cn_image.dart';
import '../../../ui/widgets/cn_text_field.dart';
import '../../../ui/widgets/cn_top_bar.dart';
import '../listings/listing_form_kit.dart' show FormLabel;
import '../dashboard/store_hours_sheet.dart';
import '../verification/verification_kit.dart' show myShopProvider;
import '../widgets/vendor_kit.dart' show VendorLoadFailed;

/// Picks a picture and uploads it as the shop's logo; returns its link, or null
/// when nothing was picked. Replaceable in tests.
typedef LogoUploader = Future<String?> Function(String businessId);

final shopLogoUploaderProvider = Provider<LogoUploader>((ref) {
  return (businessId) async {
    final shot = await ImagePicker().pickImage(
        source: ImageSource.gallery, imageQuality: 80, maxWidth: 1200);
    if (shot == null) return null;
    final form = FormData.fromMap({
      'logo': await MultipartFile.fromFile(shot.path, filename: shot.name),
    });
    final res = await ApiClient.instance
        .post('${AppEndpoints.businessById(businessId)}/logo', data: form);
    final logo = res.data is Map ? (res.data as Map)['logo'] : null;
    return logo?.toString();
  };
});

/// Stitch flow 9C: Shop profile. The details customers see.
class ShopProfileScreen extends ConsumerStatefulWidget {
  const ShopProfileScreen({super.key, this.clock = DateTime.now});

  final DateTime Function() clock;

  @override
  ConsumerState<ShopProfileScreen> createState() => _ShopProfileScreenState();
}

class _ShopProfileScreenState extends ConsumerState<ShopProfileScreen> {
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _phone = TextEditingController();
  String? _filledFor;
  bool _submitted = false;
  bool _busy = false;
  bool _logoBusy = false;
  String? _problem;
  String? _logoUrl;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _phone.dispose();
    super.dispose();
  }

  /// Fill the fields once per shop, so editing is never undone by a refresh.
  void _fill(Business b) {
    if (_filledFor == b.id) return;
    _filledFor = b.id;
    _name.text = b.name;
    _description.text = b.description ?? '';
    final p = normalizeRwandaMobile(b.phone);
    _phone.text = p == null
        ? (b.phone ?? '')
        : '0${p.substring(3, 6)} ${p.substring(6, 9)} ${p.substring(9)}';
  }

  String? get _nameError =>
      _name.text.trim().length < 2 ? 'Enter your shop name.' : null;

  String? get _phoneError => _phone.text.trim().isEmpty
      ? 'Enter your shop phone number.'
      : (isRwandaMobile(_phone.text)
          ? null
          : 'Enter a Rwandan mobile number, like 788 123 456.');

  String? get _descriptionError =>
      _description.text.length > 500 ? 'Use 500 characters or fewer.' : null;

  Future<void> _save(Business b) async {
    setState(() {
      _submitted = true;
      _problem = null;
    });
    if (_nameError != null ||
        _phoneError != null ||
        _descriptionError != null) {
      HapticFeedback.mediumImpact();
      return;
    }
    setState(() => _busy = true);
    try {
      await ApiClient.instance.put(AppEndpoints.businessById(b.id), data: {
        'name': _name.text.trim(),
        'description': _description.text.trim(),
        'phone': toInternationalRwandaMobile(_phone.text),
      });
      ref.invalidate(myBusinessesProvider);
      HapticFeedback.mediumImpact();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Shop profile saved'),
        behavior: SnackBarBehavior.floating,
      ));
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/business/more');
      }
    } on DioException catch (e) {
      if (mounted) {
        setState(() => _problem = ApiException.fromDioError(e).message);
      }
    } catch (_) {
      if (mounted) {
        setState(() =>
            _problem = "We couldn't save your profile. Please try again.");
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _logo(Business b) async {
    setState(() {
      _logoBusy = true;
      _problem = null;
    });
    try {
      final url = await ref.read(shopLogoUploaderProvider)(b.id);
      if (url != null) {
        ref.invalidate(myBusinessesProvider);
        if (mounted) setState(() => _logoUrl = url);
      }
    } on DioException catch (e) {
      if (mounted) {
        setState(() => _problem = ApiException.fromDioError(e).message);
      }
    } catch (_) {
      if (mounted) {
        setState(() =>
            _problem = "We couldn't upload that picture. Please try again.");
      }
    } finally {
      if (mounted) setState(() => _logoBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(myShopProvider);
    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          CnTopBar(
            caption: 'Shop profile',
            onBack: () =>
                context.canPop() ? context.pop() : context.go('/business/more'),
          ),
          Expanded(
            child: async.when(
              loading: () => const Center(
                  child: CircularProgressIndicator(
                      color: CnColors.primaryContainer)),
              error: (_, __) => VendorLoadFailed(
                  what: 'your shop',
                  onRetry: () => ref.invalidate(myBusinessesProvider)),
              data: (b) {
                if (b == null) {
                  return VendorLoadFailed(
                      what: 'your shop',
                      onRetry: () => ref.invalidate(myBusinessesProvider));
                }
                _fill(b);
                return _form(b);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _form(Business b) {
    final now = widget.clock();
    final state = storeState(b.hours, now, acceptingOrders: b.acceptingOrders);
    final logo = _logoUrl ?? b.logo;
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(
          CnSpace.margin, CnSpace.md, CnSpace.margin, CnSpace.xl),
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(CnRadius.xl),
          child: SizedBox(
            height: 150,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(
                  color: CnColors.surfaceContainerLow,
                  child: logo != null && logo.isNotEmpty
                      ? CnImage(logo, icon: Symbols.storefront, iconSize: 44)
                      : const Icon(Symbols.storefront,
                          size: 44, color: CnColors.primaryContainer),
                ),
                Positioned(
                  right: 10,
                  bottom: 10,
                  child: Semantics(
                    container: true,
                    button: true,
                    label: 'Change shop picture',
                    excludeSemantics: true,
                    onTap: _logoBusy ? null : () => _logo(b),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _logoBusy ? null : () => _logo(b),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(CnRadius.full),
                          border: Border.all(color: CnColors.outlineVariant),
                        ),
                        child: _logoBusy
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: CnColors.primary),
                              )
                            : Text('Change shop picture',
                                style: CnText.labelMd.copyWith(
                                    color: CnColors.primary,
                                    fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: CnSpace.md),
        CnTextField(
          label: 'Shop name',
          controller: _name,
          style: CnFieldStyle.card,
          height: 56,
          capitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          errorText: _submitted ? _nameError : null,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: CnSpace.md),
        CnTextField(
          label: 'Shop phone number',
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
          errorText: _submitted ? _phoneError : null,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: CnSpace.md),
        FormLabel('About your shop',
            trailing: '${_description.text.length} / 500'),
        Container(
          decoration: BoxDecoration(
            color: CnColors.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(CnRadius.lg),
            border: Border.all(
                color: _submitted && _descriptionError != null
                    ? CnColors.error
                    : CnColors.outlineVariant,
                width: _submitted && _descriptionError != null ? 1.5 : 1.2),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: TextField(
            controller: _description,
            minLines: 3,
            maxLines: 6,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
            style: CnText.bodyLg.copyWith(color: CnColors.primary),
            decoration: InputDecoration(
              // The box has its own padding; the theme's would stack on it.
              contentPadding: EdgeInsets.zero,
              isCollapsed: true,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: false,
              hintText:
                  'Tell customers what you make and what makes your surplus special...',
              hintStyle: CnText.bodyLg.copyWith(color: CnColors.outline),
            ),
          ),
        ),
        if (_submitted && _descriptionError != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(_descriptionError!,
                style: CnText.labelMd.copyWith(color: CnColors.error)),
          ),
        const SizedBox(height: CnSpace.md),
        const FormLabel('Address'),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          decoration: BoxDecoration(
            color: CnColors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(CnRadius.lg),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                    b.address == null || b.address!.isEmpty
                        ? 'No address on file'
                        : b.address!,
                    style: CnText.bodyLg.copyWith(color: CnColors.primary)),
              ),
              const SizedBox(width: 10),
              const Icon(Symbols.lock, size: 22, color: CnColors.primary),
            ],
          ),
        ),
        Semantics(
          button: true,
          label: 'Changes go through support. Contact support',
          excludeSemantics: true,
          onTap: () => context.push('/contact'),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => context.push('/contact'),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Changes go through support · Contact support',
                    style: CnText.bodySemibold.copyWith(
                        color: CnColors.primary,
                        decoration: TextDecoration.underline)),
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        SettingsRowCard(
          icon: Symbols.schedule,
          title: 'Opening hours',
          subtitle: state.detail == null
              ? (b.hours.isEmpty
                  ? 'Not set: shown as open all day'
                  : (state.open ? 'Open now' : 'Closed now'))
              : state.paused
                  ? 'Orders paused · ${state.detail}'
                  : '${state.detail} · ${state.open ? 'Open now' : 'Closed now'}',
          onTap: () => showStoreHoursSheet(context, b),
        ),
        if (_problem != null) ...[
          const SizedBox(height: CnSpace.md),
          CnBanner.error(_problem!),
        ],
        const SizedBox(height: CnSpace.lg),
        CnButton.cta(
          label: 'Save changes',
          trailing: Symbols.arrow_forward,
          loading: _busy,
          onPressed: _busy ? null : () => _save(b),
        ),
      ],
    );
  }
}

/// A white hairline tappable row with an icon, a title, a second line and a chevron.
class SettingsRowCard extends StatelessWidget {
  const SettingsRowCard(
      {super.key,
      required this.icon,
      required this.title,
      required this.subtitle,
      required this.onTap});

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: '$title, $subtitle',
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: CnColors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(CnRadius.xl),
              border: Border.all(color: CnColors.outlineVariant),
            ),
            child: Row(
              children: [
                Icon(icon, size: 26, color: CnColors.primary),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style:
                              CnText.titleSm.copyWith(color: CnColors.primary)),
                      Text(subtitle,
                          style: CnText.bodyMd
                              .copyWith(color: CnColors.onSurfaceVariant)),
                    ],
                  ),
                ),
                const Icon(Symbols.chevron_right,
                    size: 24, color: CnColors.primary),
              ],
            ),
          ),
        ),
      );
}
