import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/models/user_model.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/providers/favorites_provider.dart';
import '../../core/providers/impact_provider.dart';
import '../../core/providers/notifications_provider.dart';
import '../../core/utils/constants.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_button.dart';
import '../home/discovery_header.dart';
import 'account_kit.dart';

/// Stitch flow 8A: Profile & settings hub (a consumer tab).
///
/// Beyond the design, it keeps what the app already had: My Addresses (needed
/// for delivery), Switch Role (for people with more than one role), and the
/// account-settings screen (sign-in options, sessions, delete account).
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final user = auth is AuthAuthenticated ? auth.user : null;
    final favourites = ref.watch(favoritesProvider).valueOrNull?.length;
    final meals = ref.watch(impactProvider).valueOrNull?.meals;
    final unread = ref.watch(unreadCountProvider).valueOrNull ?? 0;
    final isVendor = user?.roles.contains('business_owner') ?? false;

    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          const DiscoveryHeader(title: 'Profile'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                  CnSpace.margin, CnSpace.md, CnSpace.margin, CnSpace.xl),
              children: [
                _Title(),
                const SizedBox(height: CnSpace.md),
                if (user != null) _IdentityCard(user: user),
                const AccountSectionLabel('Account & features'),
                AccountCard(
                  padding: const EdgeInsets.symmetric(
                      horizontal: CnSpace.md, vertical: 4),
                  child: Column(
                    children: [
                      SettingsRow(
                        icon: Symbols.person,
                        label: 'Profile details',
                        hint: 'Edit',
                        hintColor: Colors.transparent,
                        hintTextColor: CnColors.onSurfaceVariant,
                        onTap: () => context.push('/profile/edit'),
                      ),
                      const RowDivider(),
                      SettingsRow(
                        icon: Symbols.lock,
                        label: 'Password & Security',
                        onTap: () => context.push('/profile/settings'),
                      ),
                      const RowDivider(),
                      SettingsRow(
                        icon: Symbols.location_on,
                        label: 'My addresses',
                        onTap: () => context.push('/profile/addresses'),
                      ),
                      const RowDivider(),
                      SettingsRow(
                        icon: Symbols.favorite,
                        label: 'Favourites',
                        iconBackground: CnColors.tertiaryFixed,
                        iconColor: CnColors.onTertiaryContainer,
                        hint: favourites == null
                            ? null
                            : '$favourites ${favourites == 1 ? 'item' : 'items'}',
                        hintColor: CnColors.surfaceContainer,
                        hintTextColor: CnColors.onSurfaceVariant,
                        onTap: () => context.push('/profile/favorites'),
                      ),
                      const RowDivider(),
                      SettingsRow(
                        icon: Symbols.compost,
                        label: 'My Impact',
                        hint: (meals == null || meals == 0)
                            ? null
                            : '$meals ${meals == 1 ? 'meal' : 'meals'}',
                        hintColor: CnColors.primaryFixed,
                        hintTextColor: CnColors.onPrimaryFixedVariant,
                        onTap: () => context.push('/impact'),
                      ),
                      const RowDivider(),
                      SettingsRow(
                        icon: Symbols.notifications,
                        label: 'Notifications',
                        iconBackground: CnColors.secondaryFixed,
                        iconColor: CnColors.secondary,
                        hint: unread > 0 ? '$unread new' : null,
                        onTap: () => context.push('/notifications'),
                      ),
                      if (user != null && user.roles.length > 1) ...[
                        const RowDivider(),
                        SettingsRow(
                          icon: Symbols.swap_horiz,
                          label: 'Switch role',
                          onTap: () => _showRoleSwitcher(context, ref, user),
                        ),
                      ],
                    ],
                  ),
                ),
                if (user != null && !user.isRider) ...[
                  const SizedBox(height: CnSpace.md),
                  _PromoCard(
                    dark: true,
                    icon: Symbols.electric_bike,
                    eyebrow: 'Earn with ChopNow',
                    title: 'Become a ChopNow rider',
                    body: 'Earn by delivering orders around Kigali.',
                    action: 'Become a rider',
                    actionIcon: Symbols.arrow_forward,
                    onTap: () => context.push('/become-rider'),
                  ),
                ],
                if (!isVendor) ...[
                  const SizedBox(height: CnSpace.md),
                  _PromoCard(
                    dark: false,
                    icon: Symbols.storefront,
                    eyebrow: 'Partner with us',
                    title: 'Sell Surplus on ChopNow',
                    body: 'Join Kigali bakeries, restaurants and supermarkets '
                        'turning surplus into revenue.',
                    action: 'Register as a Vendor',
                    actionIcon: Symbols.add_business,
                    onTap: () => context.push('/sell'),
                  ),
                ],
                const AccountSectionLabel('Support & legal'),
                AccountCard(
                  padding: const EdgeInsets.symmetric(
                      horizontal: CnSpace.md, vertical: 4),
                  child: Column(
                    children: [
                      SettingsRow(
                        icon: Symbols.help_center,
                        label: 'Help & FAQ',
                        iconBackground: CnColors.surfaceContainerHigh,
                        onTap: () => context.push('/help'),
                      ),
                      const RowDivider(),
                      SettingsRow(
                        icon: Symbols.support_agent,
                        label: 'Contact us',
                        iconBackground: CnColors.surfaceContainerHigh,
                        hint: 'Write to us',
                        hintColor: Colors.transparent,
                        hintTextColor: CnColors.onSurfaceVariant,
                        onTap: () => context.push('/contact'),
                      ),
                      const RowDivider(),
                      SettingsRow(
                        icon: Symbols.description,
                        label: 'Terms of Service',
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
                const SizedBox(height: CnSpace.md),
                AccountCard(
                  padding: const EdgeInsets.symmetric(
                      horizontal: CnSpace.md, vertical: 4),
                  child: SettingsRow(
                    icon: Symbols.logout,
                    label: 'Log out',
                    subtitle: 'Stay signed in to catch breakfast drops',
                    iconBackground: CnColors.errorContainer,
                    iconColor: CnColors.onErrorContainer,
                    labelColor: CnColors.onErrorContainer,
                    onTap: () => _confirmLogout(context, ref),
                  ),
                ),
                const SizedBox(height: CnSpace.lg),
                Center(
                  child: Text(
                    'ChopNow Rwanda v${AppConstants.appVersion}',
                    style: CnText.labelMd.copyWith(
                        color: CnColors.onSurfaceVariant,
                        fontWeight: FontWeight.w500),
                  ),
                ),
                const SizedBox(height: 2),
                Center(
                  child: Text(
                    'Good Food, Not Waste',
                    style: CnText.labelSm.copyWith(
                        color: CnColors.outline, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    HapticFeedback.mediumImpact();
    final yes = await showDialog<bool>(
      context: context,
      useRootNavigator: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: CnColors.surface,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(CnRadius.lg)),
        title: Text('LOG OUT?',
            style: CnText.antonCustom(size: 26, line: 28, color: CnColors.primaryContainer)),
        content: Text('You can log back in any time.',
            style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Stay signed in',
                style: CnText.labelLg.copyWith(color: CnColors.primary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Log out',
                style: CnText.labelLg.copyWith(color: CnColors.error)),
          ),
        ],
      ),
    );
    if (yes == true) ref.read(authProvider.notifier).logout();
  }

  void _showRoleSwitcher(BuildContext context, WidgetRef ref, AppUser user) {
    String label(String r) => switch (r) {
          'business_owner' => 'Business owner',
          'rider' => 'Rider',
          _ => 'Customer',
        };
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: CnColors.surface,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(CnRadius.lg))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
              CnSpace.margin, 0, CnSpace.margin, CnSpace.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Switch role',
                  style: CnText.headlineMd.copyWith(color: CnColors.primary)),
              const SizedBox(height: 8),
              for (final r in user.roles.where((r) => r != 'admin'))
                SettingsRow(
                  icon: r == user.activeRole
                      ? Symbols.radio_button_checked
                      : Symbols.radio_button_unchecked,
                  label: label(r),
                  chevron: false,
                  onTap: () async {
                    await ref.read(authProvider.notifier).switchRole(r);
                    if (!ctx.mounted) return;
                    Navigator.pop(ctx);
                    if (!context.mounted) return;
                    context.go(switch (r) {
                      'business_owner' => '/business/dashboard',
                      'rider' => '/rider/dashboard',
                      _ => '/home',
                    });
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Title extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('SETTINGS',
                  style: CnText.displayMd.copyWith(color: CnColors.primary)),
              const SizedBox(height: 2),
              Text('Manage your ChopNow Kigali account',
                  style: CnText.bodyMd
                      .copyWith(color: CnColors.onSurfaceVariant)),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Container(
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: CnColors.secondaryFixed,
            borderRadius: BorderRadius.circular(CnRadius.full),
          ),
          child: Text('KIGALI ZONE',
              style: CnText.labelSm
                  .copyWith(color: CnColors.onSecondaryContainer)),
        ),
      ],
    );
  }
}

class _IdentityCard extends StatelessWidget {
  const _IdentityCard({required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final name = displayName(user.firstName, user.lastName, fallback: 'Your account');
    return AccountCard(
      child: Row(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              ProfileAvatar(
                initials: initialsOf(user.firstName, user.lastName),
                url: user.avatar,
                size: 56,
              ),
              Positioned(
                right: -2,
                bottom: -2,
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: CnColors.secondaryContainer,
                    shape: BoxShape.circle,
                    border: Border.all(
                        color: CnColors.surfaceContainerLowest, width: 2),
                  ),
                  child: const Icon(Symbols.eco,
                      size: 11, color: CnColors.primary),
                ),
              ),
            ],
          ),
          const SizedBox(width: CnSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: CnText.titleSm.copyWith(color: CnColors.primary)),
                Text(user.email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: CnText.labelMd.copyWith(
                        color: CnColors.onSurfaceVariant,
                        fontWeight: FontWeight.w400)),
              ],
            ),
          ),
          Semantics(
            button: true,
            label: 'Edit profile',
            excludeSemantics: true,
            onTap: () => context.push('/profile/edit'),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => context.push('/profile/edit'),
              child: Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: const BoxDecoration(
                    color: CnColors.surfaceContainer,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Symbols.edit,
                      size: 18, color: CnColors.primary),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The rider and vendor invitation cards.
class _PromoCard extends StatelessWidget {
  const _PromoCard({
    required this.dark,
    required this.icon,
    required this.eyebrow,
    required this.title,
    required this.body,
    required this.action,
    required this.actionIcon,
    required this.onTap,
  });

  final bool dark;
  final IconData icon;
  final String eyebrow;
  final String title;
  final String body;
  final String action;
  final IconData actionIcon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = dark ? CnColors.onPrimary : CnColors.primary;
    final muted = dark ? CnColors.onPrimaryContainer : CnColors.onSurfaceVariant;
    return AccountCard(
      color: dark ? CnColors.forest : CnColors.secondaryFixed.withValues(alpha: 0.55),
      padding: const EdgeInsets.all(CnSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: dark
                      ? CnColors.onPrimary.withValues(alpha: 0.12)
                      : CnColors.secondaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon,
                    size: 22,
                    color: dark ? CnColors.sunnyYellow : CnColors.primary),
              ),
              const SizedBox(width: CnSpace.md - 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(eyebrow.toUpperCase(),
                        style: CnText.labelSm.copyWith(
                            color: dark
                                ? CnColors.sunnyYellow
                                : CnColors.secondary)),
                    Text(title, style: CnText.titleSm.copyWith(color: fg)),
                    const SizedBox(height: 2),
                    Text(body, style: CnText.bodyMd.copyWith(color: muted)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: CnSpace.md - 4),
          dark
              ? Semantics(
                  button: true,
                  label: action,
                  excludeSemantics: true,
                  onTap: onTap,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onTap,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 40),
                      child: Row(
                        children: [
                          Text(action,
                              style: CnText.labelLg
                                  .copyWith(color: CnColors.sunnyYellow)),
                          const SizedBox(width: 6),
                          Icon(actionIcon,
                              size: 18, color: CnColors.sunnyYellow),
                        ],
                      ),
                    ),
                  ),
                )
              : CnButton.filled(
                  label: action,
                  leading: actionIcon,
                  height: 46,
                  background: CnColors.forest,
                  foreground: CnColors.onPrimary,
                  shadow: const [],
                  onPressed: onTap,
                ),
        ],
      ),
    );
  }
}
