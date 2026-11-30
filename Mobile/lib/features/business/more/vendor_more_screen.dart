import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/providers/auth_provider.dart';
import '../../../core/providers/platform_settings_provider.dart';
import '../../../core/utils/constants.dart';
import '../../../core/utils/vendor_dashboard.dart' show storeState;
import '../../../core/utils/vendor_payouts.dart' show destinationOf;
import '../../../core/utils/vendor_verification.dart';
import '../../../ui/cn_tokens.dart';
import '../../../ui/widgets/cn_image.dart';
import '../../profile/account_kit.dart';
import '../verification/verification_kit.dart' show myShopProvider;
import '../widgets/vendor_kit.dart';

/// Stitch flow 9C: More & Settings. The shop at a glance, how it is run, help,
/// and the account.
class VendorMoreScreen extends ConsumerWidget {
  const VendorMoreScreen({super.key, this.clock = DateTime.now});

  final DateTime Function() clock;

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref, String shopName) async {
    HapticFeedback.mediumImpact();
    final yes = await showDialog<bool>(
      context: context,
      useRootNavigator: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: CnColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CnRadius.lg)),
        title: Text('LOG OUT?', style: CnText.antonCustom(size: 26, line: 28, color: CnColors.primaryContainer)),
        content: Text('You will stop getting order alerts for $shopName until you log back in.',
            style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Stay signed in', style: CnText.labelLg.copyWith(color: CnColors.primary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Log out', style: CnText.labelLg.copyWith(color: CnColors.error)),
          ),
        ],
      ),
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
          content: Text("We couldn't switch to the customer view. Please try again."),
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
    final settings = ref.watch(platformSettingsProvider).valueOrNull;
    final now = clock();
    final open = shop == null ? null : storeState(shop.hours, now);
    final area = shop?.address?.split(',').first.trim();
    final dest = destinationOf(shop?.payoutInfo);
    final canSwitch = user != null && user.roles.any((r) => r == 'consumer' || r == 'customer');
    final reviews = shop?.reviewCount ?? 0;
    final verified = shop != null && stageOf(shop) == VerificationStage.approved;

    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          const VendorTopBar(title: 'More & Settings'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(CnSpace.margin, CnSpace.md, CnSpace.margin, CnSpace.xl),
              children: [
                AccountCard(
                  padding: const EdgeInsets.all(CnSpace.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          ClipOval(
                            child: Container(
                              width: 56,
                              height: 56,
                              color: CnColors.primaryFixed,
                              child: shop?.logo != null && shop!.logo!.isNotEmpty
                                  ? CnImage(shop.logo, icon: Symbols.storefront)
                                  : const Icon(Symbols.storefront, size: 28, color: CnColors.primaryContainer),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(shop?.name ?? 'Your shop',
                                    maxLines: 2, overflow: TextOverflow.ellipsis, style: CnText.headlineMd.copyWith(color: CnColors.primary)),
                                if (verified)
                                  Container(
                                    margin: const EdgeInsets.only(top: 4),
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                        color: CnColors.primaryFixed, borderRadius: BorderRadius.circular(CnRadius.full)),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Symbols.verified, size: 14, fill: 1, color: CnColors.primaryContainer),
                                        const SizedBox(width: 4),
                                        Text('Verified', style: CnText.labelSm.copyWith(color: CnColors.onPrimaryFixedVariant)),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        [shopTypeLabelFor(shop?.type), if (area != null && area.isNotEmpty) '$area, Kigali'].join(' • '),
                        style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 12,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (shop?.rating != null && reviews > 0)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Symbols.star, size: 16, fill: 1, color: CnColors.sunnyYellow),
                                const SizedBox(width: 4),
                                Text('${shop!.rating!.toStringAsFixed(1)} ($reviews ${reviews == 1 ? 'review' : 'reviews'})',
                                    style: CnText.labelMd.copyWith(color: CnColors.primary)),
                              ],
                            ),
                          if (open != null)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                      color: open.open ? CnColors.primaryContainer : CnColors.outline, shape: BoxShape.circle),
                                ),
                                const SizedBox(width: 6),
                                Text(open.open ? 'Accepting Orders' : 'Closed now',
                                    style: CnText.labelMd.copyWith(color: CnColors.primary)),
                              ],
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const AccountSectionLabel('Shop & Operations'),
                AccountCard(
                  padding: const EdgeInsets.symmetric(horizontal: CnSpace.md, vertical: 4),
                  child: Column(
                    children: [
                      SettingsRow(
                        icon: Symbols.store,
                        label: 'Shop profile',
                        subtitle: 'Address, opening hours, photo',
                        onTap: () => context.push('/business/shop'),
                      ),
                      const RowDivider(),
                      SettingsRow(
                        icon: Symbols.account_balance_wallet,
                        label: 'Payout method',
                        subtitle: dest == null ? 'Not set up yet' : dest.title,
                        onTap: () => context.go('/business/payouts'),
                      ),
                      const RowDivider(),
                      SettingsRow(
                        icon: Symbols.insights,
                        label: 'Analytics',
                        subtitle: 'Sales, orders and meals rescued',
                        onTap: () => context.push('/business/analytics'),
                      ),
                      const RowDivider(),
                      SettingsRow(
                        icon: Symbols.star,
                        label: 'Customer reviews',
                        subtitle: 'Read and reply to your reviews',
                        onTap: () => context.push('/business/reviews'),
                      ),
                      const RowDivider(),
                      SettingsRow(
                        icon: Symbols.notifications,
                        label: 'Notifications',
                        subtitle: 'Order alerts and email',
                        iconBackground: CnColors.secondaryFixed,
                        iconColor: CnColors.secondary,
                        onTap: () => context.push('/profile/settings'),
                      ),
                    ],
                  ),
                ),
                const AccountSectionLabel('Support & Kigali Desk'),
                AccountCard(
                  padding: const EdgeInsets.symmetric(horizontal: CnSpace.md, vertical: 4),
                  child: Column(
                    children: [
                      SettingsRow(
                        icon: Symbols.help_center,
                        label: 'Help and FAQ',
                        subtitle: 'Vendor guide, packaging standards',
                        iconBackground: CnColors.surfaceContainerHigh,
                        onTap: () => context.push('/help'),
                      ),
                      const RowDivider(),
                      SettingsRow(
                        icon: Symbols.support_agent,
                        label: 'Contact us',
                        subtitle: settings?.supportPhone == null ? 'Write to the Kigali Vendor Desk' : 'Kigali Vendor Desk: ${settings!.supportPhone}',
                        iconBackground: CnColors.surfaceContainerHigh,
                        onTap: () => context.push('/contact'),
                      ),
                      const RowDivider(),
                      SettingsRow(
                        icon: Symbols.description,
                        label: 'Terms of Service',
                        subtitle: 'Policies & hygiene compliance',
                        iconBackground: CnColors.surfaceContainerHigh,
                        onTap: () => context.push('/legal/terms'),
                      ),
                      const RowDivider(),
                      SettingsRow(
                        icon: Symbols.verified_user,
                        label: 'Privacy Policy',
                        iconBackground: CnColors.surfaceContainerHigh,
                        onTap: () => context.push('/legal/privacy'),
                      ),
                    ],
                  ),
                ),
                const AccountSectionLabel('Account'),
                AccountCard(
                  padding: const EdgeInsets.symmetric(horizontal: CnSpace.md, vertical: 4),
                  child: Column(
                    children: [
                      if (canSwitch) ...[
                        SettingsRow(
                          icon: Symbols.swap_horiz,
                          label: 'Switch to customer view',
                          subtitle: 'Browse & rescue food on ChopNow',
                          onTap: () => _toCustomer(context, ref),
                        ),
                        const RowDivider(),
                      ],
                      SettingsRow(
                        icon: Symbols.logout,
                        label: 'Log out',
                        subtitle: 'Sign out of ${shop?.name ?? 'your shop'}',
                        iconBackground: CnColors.errorContainer,
                        iconColor: CnColors.onErrorContainer,
                        labelColor: CnColors.onErrorContainer,
                        onTap: () => _confirmLogout(context, ref, shop?.name ?? 'your shop'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: CnSpace.lg),
                Center(
                  child: Text('ChopNow Vendor Hub v${AppConstants.appVersion}',
                      style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant)),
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
