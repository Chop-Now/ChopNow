import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/providers/auth_provider.dart';
import '../../../core/providers/rider_provider.dart';
import '../../../core/utils/constants.dart';
import '../../../core/utils/rider_application.dart';
import '../../../ui/cn_tokens.dart';
import '../../profile/account_kit.dart';
import '../rider_kit.dart';

/// The rider's profile: who they are, their vehicle, help, and the account.
class RiderProfileScreen extends ConsumerWidget {
  const RiderProfileScreen({super.key});

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    HapticFeedback.mediumImpact();
    final yes = await showDialog<bool>(
      context: context,
      useRootNavigator: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: CnColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CnRadius.lg)),
        title: Text('LOG OUT?', style: CnText.antonCustom(size: 26, line: 28, color: CnColors.primaryContainer)),
        content: Text('You will stop receiving delivery requests until you log back in.', style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('Stay signed in', style: CnText.labelLg.copyWith(color: CnColors.primary))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text('Log out', style: CnText.labelLg.copyWith(color: CnColors.error))),
        ],
      ),
    );
    if (yes == true) {
      try {
        await ref.read(riderOnlineProvider.notifier).set(false);
      } catch (_) {}
      await ref.read(authProvider.notifier).logout();
    }
  }

  Future<void> _toCustomer(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(authProvider.notifier).switchRole('consumer');
      if (context.mounted) context.go('/home');
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("We couldn't switch to the customer view. Please try again."), behavior: SnackBarBehavior.floating));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final d = user?.riderDetails ?? const <String, dynamic>{};
    final plate = '${d['licensePlate'] ?? ''}'.trim();
    final canSwitch = user != null && user.roles.any((r) => r == 'consumer' || r == 'customer');
    final name = displayName(user?.firstName, user?.lastName, fallback: 'Rider');
    final online = ref.watch(riderOnlineProvider).valueOrNull == true;

    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          const RiderTopBar(title: 'Profile'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(CnSpace.margin, CnSpace.md, CnSpace.margin, CnSpace.xl),
              children: [
                AccountCard(
                  padding: const EdgeInsets.all(CnSpace.md),
                  child: Row(
                    children: [
                      ProfileAvatar(initials: initialsOf(user?.firstName, user?.lastName), url: user?.avatar, size: 56),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: CnText.headlineMd.copyWith(color: CnColors.primary)),
                            const SizedBox(height: 2),
                            Text([vehicleLabel(d['vehicleType'] as String?), if (plate.isNotEmpty) plate].join(' • '),
                                style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(color: online ? CnColors.primaryFixed : CnColors.surfaceContainer, borderRadius: BorderRadius.circular(CnRadius.full)),
                              child: Text(online ? 'Online' : 'Offline', style: CnText.labelSm.copyWith(color: online ? CnColors.onPrimaryFixedVariant : CnColors.onSurfaceVariant)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const AccountSectionLabel('Account'),
                AccountCard(
                  padding: const EdgeInsets.symmetric(horizontal: CnSpace.md, vertical: 4),
                  child: Column(
                    children: [
                      SettingsRow(icon: Symbols.notifications, label: 'Notifications', iconBackground: CnColors.secondaryFixed, iconColor: CnColors.secondary, onTap: () => context.push('/notifications')),
                      const RowDivider(),
                      SettingsRow(icon: Symbols.manage_accounts, label: 'Account settings', onTap: () => context.push('/profile/settings')),
                    ],
                  ),
                ),
                const AccountSectionLabel('Support & legal'),
                AccountCard(
                  padding: const EdgeInsets.symmetric(horizontal: CnSpace.md, vertical: 4),
                  child: Column(
                    children: [
                      SettingsRow(icon: Symbols.help_center, label: 'Help & FAQ', iconBackground: CnColors.surfaceContainerHigh, onTap: () => context.push('/help')),
                      const RowDivider(),
                      SettingsRow(icon: Symbols.support_agent, label: 'Contact us', iconBackground: CnColors.surfaceContainerHigh, onTap: () => context.push('/contact')),
                      const RowDivider(),
                      SettingsRow(icon: Symbols.description, label: 'Terms of Service', iconBackground: CnColors.surfaceContainerHigh, onTap: () => context.push('/legal/terms')),
                      const RowDivider(),
                      SettingsRow(icon: Symbols.verified_user, label: 'Privacy Policy', iconBackground: CnColors.surfaceContainerHigh, onTap: () => context.push('/legal/privacy')),
                    ],
                  ),
                ),
                const SizedBox(height: CnSpace.md),
                AccountCard(
                  padding: const EdgeInsets.symmetric(horizontal: CnSpace.md, vertical: 4),
                  child: Column(
                    children: [
                      if (canSwitch) ...[
                        SettingsRow(icon: Symbols.swap_horiz, label: 'Switch to customer view', subtitle: 'Browse & rescue food on ChopNow', onTap: () => _toCustomer(context, ref)),
                        const RowDivider(),
                      ],
                      SettingsRow(
                        icon: Symbols.logout,
                        label: 'Log out',
                        iconBackground: CnColors.errorContainer,
                        iconColor: CnColors.onErrorContainer,
                        labelColor: CnColors.onErrorContainer,
                        onTap: () => _logout(context, ref),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: CnSpace.lg),
                Center(child: Text('ChopNow Rider v${AppConstants.appVersion}', style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
