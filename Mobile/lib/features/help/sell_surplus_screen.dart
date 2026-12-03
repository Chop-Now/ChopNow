import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/api/api_exception.dart';
import '../../core/providers/auth_provider.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_banner.dart';
import '../../ui/widgets/cn_button.dart';
import '../profile/account_kit.dart';
import '../../ui/widgets/cn_sheet.dart';

/// Stitch flow 8B: Sell Surplus, the pitch for food businesses.
///
/// What the main button does depends on who is looking: a signed-out visitor
/// starts vendor sign-up; a signed-in customer adds a business role (after
/// confirming) and goes to create their shop; a vendor goes to the dashboard.
class SellSurplusScreen extends ConsumerStatefulWidget {
  const SellSurplusScreen({super.key});

  @override
  ConsumerState<SellSurplusScreen> createState() => _SellSurplusScreenState();
}

class _SellSurplusScreenState extends ConsumerState<SellSurplusScreen> {
  bool _busy = false;
  String? _problem;

  Future<void> _start() async {
    final auth = ref.read(authProvider);
    if (auth is! AuthAuthenticated) {
      context.push('/auth/register/vendor');
      return;
    }
    final notifier = ref.read(authProvider.notifier);
    final isVendor = auth.user.roles.contains('business_owner');
    if (isVendor) {
      setState(() => _busy = true);
      try {
        if (auth.user.activeRole != 'business_owner') {
          await notifier.switchRole('business_owner');
        }
        if (mounted) context.go('/business/dashboard');
      } catch (_) {
        if (mounted) setState(() => _problem = "We couldn't open your business. Please try again.");
      } finally {
        if (mounted) setState(() => _busy = false);
      }
      return;
    }

    final yes = await showCnConfirm(
      context,
      title: 'ADD A BUSINESS TO YOUR ACCOUNT?',
      message: 'You keep your customer account and can switch between customer and '
          'business any time. Next you will add your shop details.',
      cancelLabel: 'Not now',
      confirmLabel: 'Continue',
      destructive: false,
    );
    if (yes != true) return;

    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      await notifier.addBusinessOwnerRole();
      await notifier.switchRole('business_owner');
      if (mounted) context.go('/business/create');
    } on ApiException catch (e) {
      if (mounted) setState(() => _problem = e.message);
    } catch (_) {
      if (mounted) setState(() => _problem = "We couldn't add a business to your account. Please try again.");
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final signedIn = auth is AuthAuthenticated;
    final isVendor = signedIn && auth.user.roles.contains('business_owner');

    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          const AccountTopBar(title: 'Sell Surplus', fallback: '/home'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                  CnSpace.margin - 4, 18, CnSpace.margin - 4, CnSpace.xl),
              children: [
                _Hero(),
                const SizedBox(height: CnSpace.md),
                const _Benefit(
                  icon: Symbols.group,
                  title: 'Reach nearby customers',
                  body: 'Connect directly with hungry locals looking for '
                      'quality meals.',
                ),
                const SizedBox(height: CnSpace.sm),
                const _Benefit(
                  icon: Symbols.payments,
                  title: 'Get paid by Mobile Money',
                  body: 'Cash out what you earn straight to your Mobile Money.',
                ),
                const SizedBox(height: CnSpace.sm),
                const _Benefit(
                  icon: Symbols.eco,
                  title: 'Track your impact',
                  body: 'Measure meals saved and your positive environmental '
                      'footprint easily.',
                ),
                const SizedBox(height: CnSpace.lg),
                Semantics(
                  header: true,
                  child: Text('HOW IT WORKS',
                      style: CnText.antonCustom(
                          size: 32, line: 34, color: CnColors.primaryContainer)),
                ),
                const SizedBox(height: 4),
                Text('Simple, fast, and fits seamlessly into your daily workflow.',
                    style: CnText.bodyMd
                        .copyWith(color: CnColors.onSurfaceVariant)),
                const SizedBox(height: CnSpace.md),
                const _Step(
                  number: 1,
                  icon: Symbols.sell,
                  title: 'List your surplus',
                  body: 'Post your surplus batches quickly. Set your rescue '
                      'price, quantity, and pickup window before closing.',
                  note: 'Quick and simple daily setup',
                  noteIcon: Symbols.schedule,
                ),
                const SizedBox(height: CnSpace.sm),
                const _Step(
                  number: 2,
                  icon: Symbols.credit_card,
                  title: 'Customers order and pay',
                  body: 'Customers buy and pay securely in the app with MTN '
                      'MoMo or Airtel Money, so every order is confirmed up front.',
                  chips: ['MTN MoMo', 'Airtel Money'],
                ),
                const SizedBox(height: CnSpace.sm),
                const _Step(
                  number: 3,
                  icon: Symbols.local_shipping,
                  title: 'Customers collect or receive delivery',
                  body: 'Hand confirmed orders to customers collecting in '
                      'person, or send them out for delivery.',
                  note: 'Digital pickup confirmation',
                  noteIcon: Symbols.qr_code_scanner,
                ),
                const SizedBox(height: CnSpace.lg),
                Text('Eligible vendor types',
                    style: CnText.monoCustom(
                        size: 11,
                        line: 16,
                        tracking: 0.2,
                        color: CnColors.onSurfaceVariant)),
                const SizedBox(height: CnSpace.sm),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final t in const [
                      'Bakeries',
                      'Restaurants',
                      'Supermarkets',
                      'Local Farmers',
                      'Cafes & Juice Bars',
                    ])
                      _Pill(t),
                  ],
                ),
                if (_problem != null) ...[
                  const SizedBox(height: CnSpace.md),
                  CnBanner.error(_problem!),
                ],
                const SizedBox(height: CnSpace.lg),
                CnButton.cta(
                  label: isVendor ? 'Open your business' : 'Register your business',
                  trailing: Symbols.arrow_forward,
                  loading: _busy,
                  onPressed: _busy ? null : _start,
                ),
                const SizedBox(height: 10),
                CnButton.filled(
                  label: 'Learn more about vendor terms',
                  background: CnColors.surfaceContainerLow,
                  foreground: CnColors.primaryContainer,
                  shadow: const [],
                  onPressed: () => context.push('/legal/terms'),
                ),
                if (!signedIn) ...[
                  const SizedBox(height: 4),
                  Center(
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text('Already a registered vendor? ',
                            style: CnText.bodyMd
                                .copyWith(color: CnColors.onSurfaceVariant)),
                        CnInlineLink(
                          label: 'Log in to Vendor Portal',
                          style: CnText.bodySemibold.copyWith(
                            color: CnColors.primaryContainer,
                            decoration: TextDecoration.underline,
                          ),
                          onTap: () => context.push('/auth/login'),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: CnColors.primaryContainer,
        borderRadius: BorderRadius.circular(CnRadius.xl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('CHOPNOW FOR BUSINESS • KIGALI',
              style: CnText.monoCustom(
                  size: 11,
                  line: 16,
                  tracking: 0.2,
                  color: CnColors.secondaryContainer)),
          const SizedBox(height: 8),
          Semantics(
            header: true,
            child: Text('SELL YOUR SURPLUS FOOD',
                style: CnText.antonCustom(
                    size: 48, line: 48, color: CnColors.inverseOnSurface)),
          ),
          const SizedBox(height: 10),
          Text(
            'Turn unsold meals, baked goods, and fresh produce into revenue '
            'while preventing wholesome food from ending up in Kigali landfills.',
            style: CnText.bodyMd.copyWith(color: CnColors.inverseOnSurface),
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(CnRadius.lg),
            child: Image.asset(
              'assets/images/hero_bread.jpg',
              height: 150,
              width: double.infinity,
              fit: BoxFit.cover,
              excludeFromSemantics: true,
              errorBuilder: (_, __, ___) => const SizedBox(height: 150),
            ),
          ),
          const SizedBox(height: 12),
          Text('Good Food, Not Waste in Kigali',
              style: CnText.labelMd.copyWith(color: CnColors.secondaryContainer)),
        ],
      ),
    );
  }
}

class _Benefit extends StatelessWidget {
  const _Benefit({required this.icon, required this.title, required this.body});

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: CnColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(CnRadius.lg),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(
              color: CnColors.secondaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 24, color: CnColors.primaryContainer),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: CnText.titleSm.copyWith(color: CnColors.primaryContainer)),
                const SizedBox(height: 2),
                Text(body,
                    style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.number,
    required this.icon,
    required this.title,
    required this.body,
    this.note,
    this.noteIcon,
    this.chips = const [],
  });

  final int number;
  final IconData icon;
  final String title;
  final String body;
  final String? note;
  final IconData? noteIcon;
  final List<String> chips;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(CnRadius.lg),
        border: Border.all(color: CnColors.hairline),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: CnColors.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Text('$number',
                style: CnText.labelMd.copyWith(color: CnColors.secondaryContainer)),
          ),
          const SizedBox(width: CnSpace.md - 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(title,
                          style: CnText.titleSm.copyWith(color: CnColors.primary)),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(body,
                    style: CnText.bodyMd
                        .copyWith(color: CnColors.onSurfaceVariant)),
                if (chips.isNotEmpty) ...[
                  const SizedBox(height: CnSpace.sm),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [for (final c in chips) _Pill(c)],
                  ),
                ],
                if (note != null) ...[
                  const SizedBox(height: CnSpace.sm),
                  Row(
                    children: [
                      if (noteIcon != null) ...[
                        Icon(noteIcon, size: 16, color: CnColors.secondary),
                        const SizedBox(width: 6),
                      ],
                      Expanded(
                        child: Text(note!,
                            style: CnText.labelMd
                                .copyWith(color: CnColors.secondary)),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(CnRadius.full),
        border: Border.all(color: CnColors.hairline, width: 1.5),
      ),
      child: Text(text,
          style: CnText.labelMd.copyWith(
              color: CnColors.primaryContainer, fontWeight: FontWeight.w600)),
    );
  }
}
