import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../profile/delete_account_dialog.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/utils/constants.dart';
import '../../../core/utils/vendor_dashboard.dart' show storeState;
import '../../../core/utils/vendor_verification.dart';
import '../../../ui/cn_tokens.dart';
import '../../../ui/widgets/cn_header_panel.dart';
import '../../../ui/widgets/cn_image.dart';
import '../verification/verification_kit.dart' show myShopProvider;
import '../../../ui/widgets/cn_sheet.dart';

/// Stitch flow 9C: More & Settings. The shop at a glance, how it is run, help,
/// and the account.
class VendorMoreScreen extends ConsumerWidget {
  const VendorMoreScreen({super.key, this.clock = DateTime.now});

  final DateTime Function() clock;

  Future<void> _confirmLogout(
      BuildContext context, WidgetRef ref, String shopName) async {
    HapticFeedback.mediumImpact();
    final yes = await showCnConfirm(
      context,
      title: 'LOG OUT?',
      message:
          'You will stop getting order alerts for $shopName until you log back in.',
      cancelLabel: 'Stay signed in',
      confirmLabel: 'Log out',
      destructive: true,
    );
    if (yes == true) ref.read(authProvider.notifier).logout();
  }

  Future<void> _toCustomer(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(authProvider.notifier).switchRole('consumer');
      if (context.mounted) context.go('/home');
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              "We couldn't switch to the customer view. Please try again."),
          behavior: SnackBarBehavior.floating,
        ));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shop = ref.watch(myShopProvider).valueOrNull;
    final auth = ref.watch(authProvider);
    final user = auth is AuthAuthenticated ? auth.user : null;
    final now = clock();
    final open = shop == null
        ? null
        : storeState(shop.hours, now, acceptingOrders: shop.acceptingOrders);
    final canSwitch = user != null &&
        user.roles.any((r) => r == 'consumer' || r == 'customer');
    final verified =
        shop != null && stageOf(shop) == VerificationStage.approved;
    final name = shop?.name ?? 'Your shop';

    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          CnHeaderPanel(
            logoLeading: true,
            rings: false,
            bottomPadding: 22,
            bottom: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                ClipOval(
                  child: Container(
                    width: 68,
                    height: 68,
                    alignment: Alignment.center,
                    color: CnColors.sunnyYellow,
                    child: shop?.logo != null && shop!.logo!.isNotEmpty
                        ? CnImage(shop.logo, icon: Symbols.storefront)
                        : Text(_initials(name),
                            style: CnText.antonCustom(
                                size: 28,
                                line: 32,
                                color: CnColors.primaryContainer)),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(name.toUpperCase(),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: CnText.antonCustom(
                                size: 32, line: 34, color: CnColors.cream)),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          if (verified)
                            const _HeaderPill('Verified', filled: true),
                          if (open != null)
                            _HeaderPill(open.paused
                                ? 'Orders paused'
                                : (open.open ? 'Open now' : 'Closed now')),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                  CnSpace.margin, CnSpace.md, CnSpace.margin, CnSpace.xl),
              children: [
                const _Section('Shop & Operations'),
                _Group(children: [
                  _Row(
                      icon: Symbols.storefront,
                      label: 'Shop profile',
                      onTap: () => context.push('/business/shop')),
                  _Row(
                      icon: Symbols.account_balance_wallet,
                      label: 'Payout method',
                      onTap: () => context.go('/business/payouts')),
                  _Row(
                      icon: Symbols.trending_up,
                      label: 'Analytics',
                      onTap: () => context.push('/business/analytics')),
                  _Row(
                      icon: Symbols.star,
                      label: 'Customer reviews',
                      onTap: () => context.push('/business/reviews')),
                  _Row(
                      icon: Symbols.flag,
                      label: 'Customer reports',
                      onTap: () => context.push('/business/reports')),
                  _Row(
                      icon: Symbols.notifications,
                      label: 'Notification settings',
                      onTap: () => context.push('/profile/settings')),
                ]),
                const _Section('Support & Kigali Desk'),
                _Group(children: [
                  _Row(
                      icon: Symbols.help,
                      label: 'Help and FAQ',
                      onTap: () => context.push('/help')),
                  _Row(
                      icon: Symbols.mail,
                      label: 'Contact us',
                      onTap: () => context.push('/contact')),
                  _Row(
                      icon: Symbols.shield,
                      label: 'Terms of Service',
                      onTap: () => context.push('/legal/terms')),
                  _Row(
                      icon: Symbols.verified_user,
                      label: 'Privacy Policy',
                      onTap: () => context.push('/legal/privacy')),
                ]),
                const _Section('Account'),
                _Group(children: [
                  if (canSwitch)
                    _Row(
                        icon: Symbols.person,
                        label: 'Switch to customer view',
                        onTap: () => _toCustomer(context, ref)),
                  _Row(
                    icon: Symbols.logout,
                    label: 'Log out',
                    color: CnColors.tertiaryContainer,
                    onTap: () => _confirmLogout(context, ref, name),
                  ),
                  // Play and Apple both want deletion reachable from the account
                  // area; the dialog says exactly what the server removes.
                  _Row(
                    icon: Symbols.delete,
                    label: 'Delete account',
                    color: CnColors.tertiaryContainer,
                    onTap: () => showDeleteAccountDialog(context),
                  ),
                ]),
                const SizedBox(height: CnSpace.lg),
                Center(
                  child: Text('ChopNow Vendor Hub v${AppConstants.appVersion}',
                      style: CnText.labelMd
                          .copyWith(color: CnColors.onSurfaceVariant)),
                ),
                Center(
                  child: Text('Kigali, Rwanda • Good Food, Not Waste',
                      style: CnText.labelSm.copyWith(color: CnColors.outline)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "Kimihurura Bakehouse" -> "KB".
String _initials(String name) {
  final words =
      name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return 'CN';
  if (words.length == 1) {
    return words.first
        .substring(0, words.first.length >= 2 ? 2 : 1)
        .toUpperCase();
  }
  return (words[0][0] + words[1][0]).toUpperCase();
}

class _HeaderPill extends StatelessWidget {
  const _HeaderPill(this.text, {this.filled = false});

  final String text;
  final bool filled;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: filled ? CnColors.sunnyYellow : Colors.white,
          borderRadius: BorderRadius.circular(CnRadius.full),
          border: Border.all(
              color: filled ? CnColors.sunnyYellow : Colors.white, width: 1.5),
        ),
        child: Text(text,
            style: CnText.labelMd.copyWith(
                color: CnColors.primaryContainer, fontWeight: FontWeight.w700)),
      );
}

class _Section extends StatelessWidget {
  const _Section(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 18, 4, 10),
        child: Text(text.toUpperCase(),
            style: CnText.monoCustom(
                size: 11,
                line: 16,
                tracking: 0.24,
                color: CnColors.onSurfaceVariant)),
      );
}

/// A white hairline card of rows with dividers between them.
class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: CnColors.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(CnRadius.xl),
          border: Border.all(color: CnColors.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0)
                const Divider(
                    height: 1, thickness: 1, color: CnColors.outlineVariant),
              children[i],
            ],
          ],
        ),
      );
}

class _Row extends StatelessWidget {
  const _Row(
      {required this.icon,
      required this.label,
      required this.onTap,
      this.color = CnColors.primary});

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              child: Row(
                children: [
                  Icon(icon, size: 26, color: color),
                  const SizedBox(width: 18),
                  Expanded(
                      child: Text(label,
                          style: CnText.titleSm.copyWith(color: color))),
                  const Icon(Symbols.chevron_right,
                      size: 24, color: CnColors.primary),
                ],
              ),
            ),
          ),
        ),
      );
}
