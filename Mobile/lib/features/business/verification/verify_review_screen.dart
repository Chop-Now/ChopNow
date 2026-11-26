import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/providers/business_provider.dart';
import '../../../core/utils/rwanda_phone.dart';
import '../../../core/utils/vendor_verification.dart';
import '../../../ui/cn_tokens.dart';
import '../../../ui/widgets/cn_banner.dart';
import '../../../ui/widgets/cn_button.dart';
import '../../../ui/widgets/cn_password_widgets.dart' show CnCheckBox;
import '../../profile/account_kit.dart';
import 'verification_kit.dart';
import 'verification_state.dart';

/// Stitch flow 9A, step 3 of 3: review everything, confirm it is accurate and
/// send it in.
class VerifyReviewScreen extends ConsumerStatefulWidget {
  const VerifyReviewScreen({super.key});

  @override
  ConsumerState<VerifyReviewScreen> createState() => _VerifyReviewScreenState();
}

class _VerifyReviewScreenState extends ConsumerState<VerifyReviewScreen> {
  bool _confirmed = false;
  bool _busy = false;
  String? _problem;

  Future<void> _submit() async {
    final shop = ref.read(myShopProvider).valueOrNull;
    if (shop == null || _busy) return;
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      await submitApplication(
        locator: ref.read(shopLocatorProvider),
        business: shop,
        draft: ref.read(verificationDraftProvider),
      );
      HapticFeedback.heavyImpact();
      ref.read(verificationDraftProvider.notifier).reset();
      ref.invalidate(myBusinessesProvider);
      if (mounted) context.go('/business/pending-review');
    } on VerificationException catch (e) {
      if (mounted) setState(() => _problem = e.message);
    } catch (_) {
      if (mounted) setState(() => _problem = "We couldn't send your application. Please try again.");
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(myShopProvider); // keep the shop loaded: Submit needs it
    final d = ref.watch(verificationDraftProvider);
    final phone = normalizeRwandaMobile(d.phone);

    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          const AccountTopBar(title: 'Review Application', fallback: '/business/verify/documents'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                  CnSpace.margin, CnSpace.md, CnSpace.margin, CnSpace.xl),
              children: [
                const StepHeader(step: 3, label: 'Review & Submit'),
                const SizedBox(height: CnSpace.lg),
                Text('Review your application',
                    style: CnText.displayMd.copyWith(color: CnColors.primary, height: 1.2)),
                const SizedBox(height: 4),
                Text('Please check all details before submitting. We will notify you in the app once reviewed.',
                    style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
                const SizedBox(height: CnSpace.lg),
                AccountCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _SectionTitle(
                        icon: Symbols.storefront,
                        title: 'Business Information',
                        editLabel: 'Edit Business Information',
                        onEdit: () => context.go('/business/verify'),
                      ),
                      const SizedBox(height: 12),
                      _Row(label: 'Registered Trade Name', value: d.name.trim()),
                      _Row(
                        label: 'Business Type',
                        value: shopTypeLabelFor(d.type),
                        icon: shopTypeIcon(d.type ?? ''),
                      ),
                      _Row(
                        label: 'Phone',
                        value: phone == null ? d.phone.trim() : formatRwandaMobile(phone),
                      ),
                      _Row(
                        label: 'Location',
                        value: d.address.trim().isEmpty ? 'Set on the map' : d.address.trim(),
                        icon: Symbols.location_on,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: CnSpace.md),
                AccountCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _SectionTitle(
                        icon: Symbols.description,
                        title: 'Uploaded Documents',
                        editLabel: 'Edit Uploaded Documents',
                        onEdit: () => context.push('/business/verify/documents'),
                      ),
                      const SizedBox(height: 12),
                      if (d.document == null)
                        Text('No document yet. Tap Edit to add one.',
                            style: CnText.bodyMd.copyWith(color: CnColors.error))
                      else
                        Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: const BoxDecoration(
                                  color: CnColors.surfaceContainer, shape: BoxShape.circle),
                              child: Icon(isPdf(d.document!.name) ? Symbols.policy : Symbols.image,
                                  size: 20, color: CnColors.primary),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(d.document!.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: CnText.bodySemibold.copyWith(color: CnColors.onSurface)),
                            ),
                            const Icon(Symbols.check_circle,
                                size: 22, color: CnColors.primaryContainer, fill: 1),
                          ],
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: CnSpace.lg),
                MergeSemantics(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => _confirmed = !_confirmed),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CnCheckBox(
                          checked: _confirmed,
                          onChanged: (v) => setState(() => _confirmed = v),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              'I confirm that all information and documents provided are accurate and genuine.',
                              style: CnText.bodyMd.copyWith(color: CnColors.onSurface),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (_problem != null) ...[
                  const SizedBox(height: CnSpace.md),
                  CnBanner.error(_problem!),
                ],
                const SizedBox(height: CnSpace.lg),
                CnButton.cta(
                  label: 'Submit for review',
                  trailing: Symbols.arrow_forward,
                  loading: _busy,
                  onPressed: (_confirmed && d.document != null && !_busy) ? _submit : null,
                  textStyle: CnText.labelLg,
                ),
                const SizedBox(height: 4),
                Center(
                  child: CnButton.text(
                    label: 'Save and exit for now',
                    onPressed: _busy
                        ? null
                        : () async {
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                              content: Text(
                                  'Your business name, type and phone are saved. Add your document when you return.'),
                              duration: Duration(seconds: 3),
                            ));
                            await goToCustomerApp(context, ref);
                          },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.icon,
    required this.title,
    required this.editLabel,
    required this.onEdit,
  });

  final IconData icon;
  final String title;
  final String editLabel;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Icon(icon, size: 20, color: CnColors.primaryContainer),
          const SizedBox(width: 8),
          Expanded(child: Text(title, style: CnText.titleSm.copyWith(color: CnColors.primary))),
          Semantics(
            button: true,
            label: editLabel,
            excludeSemantics: true,
            onTap: onEdit,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onEdit,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
                child: Center(
                  child: Text('Edit',
                      style: CnText.labelMd.copyWith(color: CnColors.secondary)),
                ),
              ),
            ),
          ),
        ],
      );
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value, this.icon});

  final String label;
  final String value;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: CnText.labelSm.copyWith(
                    color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w500)),
            const SizedBox(height: 2),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 18, color: CnColors.primary),
                  const SizedBox(width: 6),
                ],
                Expanded(
                  child: Text(value,
                      style: CnText.bodySemibold.copyWith(color: CnColors.onSurface)),
                ),
              ],
            ),
          ],
        ),
      );
}
