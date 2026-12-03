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
import '../../ui/widgets/cn_header_panel.dart';
import 'account_kit.dart';
import '../../ui/widgets/cn_sheet.dart';
import '../../core/utils/app_features.dart';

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
          _ProfileHeader(user: user),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                  CnSpace.margin - 4, 0, CnSpace.margin - 4, CnSpace.xl),
              children: [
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
                      if (user != null && _switchable(user).length > 1) ...[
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
                if (AppFeatures.riderApp && user != null && !user.isRider) ...[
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

  /// The roles the person can switch between in this build.
  static List<String> _switchable(AppUser user) => [
        for (final r in user.roles)
          if (r != 'admin' && (AppFeatures.riderApp || r != 'rider')) r,
      ];

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    HapticFeedback.mediumImpact();
    final yes = await showCnConfirm(
      context,
      title: 'Log out?',
      message: 'You can log back in any time.',
      cancelLabel: 'Stay signed in',
      confirmLabel: 'Log out',
      destructive: true,
    );
    if (yes) ref.read(authProvider.notifier).logout();
  }

  void _showRoleSwitcher(BuildContext context, WidgetRef ref, AppUser user) {
    String label(String r) => switch (r) {
          'business_owner' => 'Business owner',
          'rider' => 'Rider',
          _ => 'Customer',
        };
    showCnSheet<void>(
      context,
      title: 'Switch role',
      builder: (ctx) => _RoleChoices(
        roles: [
          for (final r in user.roles)
            if (r != 'admin' && (AppFeatures.riderApp || r != 'rider')) r,
        ],
        active: user.activeRole,
        label: label,
        onSwitch: (r) async {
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
    );
  }
}

/// The Moringa header of the profile tab: logo, a settings button, then who
/// the person is (avatar, name, email, role) and "Edit profile".
class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.user});

  final AppUser? user;

  static String _role(String r) => switch (r) {
        'business_owner' => 'Vendor',
        'rider' => 'Rider',
        _ => 'Customer',
      };

  @override
  Widget build(BuildContext context) {
    final u = user;
    return CnHeaderPanel(
      logoLeading: true,
      rings: false,
      trailing: [
        CnHeaderCircle(
          icon: Symbols.settings,
          label: 'Account settings',
          onTap: () => context.push('/profile/settings'),
        ),
      ],
      headline: u == null ? 'Profile' : null,
      headlineSize: 46,
      bottomPadding: 22,
      bottom: u == null
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    ProfileAvatar(
                      initials: initialsOf(u.firstName, u.lastName),
                      url: u.avatar,
                      size: 76,
                      background: CnColors.secondaryContainer,
                      foreground: CnColors.primaryContainer,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            displayName(u.firstName, u.lastName,
                                    fallback: 'Your account')
                                .toUpperCase(),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: CnText.antonCustom(
                              size: 32,
                              line: 32,
                              color: CnColors.inverseOnSurface,
                            ),
                          ),
                          Text(
                            u.email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: CnText.custom(
                              size: 15,
                              line: 20,
                              color: CnColors.inverseOnSurface,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 4),
                            decoration: BoxDecoration(
                              color: CnColors.secondaryContainer,
                              borderRadius:
                                  BorderRadius.circular(CnRadius.full),
                            ),
                            child: Text(
                              _role(u.activeRole),
                              style: CnText.custom(
                                size: 13,
                                line: 16,
                                weight: FontWeight.w700,
                                color: CnColors.primaryContainer,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                CnButton.filled(
                  label: 'Edit profile',
                  background: CnColors.surfaceContainerLow,
                  foreground: CnColors.primaryContainer,
                  shadow: const [],
                  textStyle:
                      CnText.labelLg.copyWith(fontWeight: FontWeight.w700),
                  onPressed: () => context.push('/profile/edit'),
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
    final muted =
        dark ? CnColors.onPrimaryContainer : CnColors.onSurfaceVariant;
    return AccountCard(
      color: dark
          ? CnColors.forest
          : CnColors.secondaryFixed.withValues(alpha: 0.55),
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

/// The role list in the "Switch role" sheet: pick one, then Switch.
class _RoleChoices extends StatefulWidget {
  const _RoleChoices({
    required this.roles,
    required this.active,
    required this.label,
    required this.onSwitch,
  });

  final List<String> roles;
  final String active;
  final String Function(String) label;
  final Future<void> Function(String) onSwitch;

  @override
  State<_RoleChoices> createState() => _RoleChoicesState();
}

class _RoleChoicesState extends State<_RoleChoices> {
  late String _picked = widget.active;
  bool _busy = false;

  String _hint(String r) => switch (r) {
        'business_owner' => 'Run your shop',
        'rider' => 'Deliver orders',
        _ => 'Buy surplus food',
      };

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final r in widget.roles) ...[
          CnOptionTile(
            label: widget.label(r),
            subtitle: _hint(r),
            selected: r == _picked,
            onTap: () => setState(() => _picked = r),
          ),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 4),
        CnButton.dark(
          label: 'Switch',
          loading: _busy,
          onPressed: _busy
              ? null
              : () async {
                  setState(() => _busy = true);
                  await widget.onSwitch(_picked);
                  if (mounted) setState(() => _busy = false);
                },
        ),
      ],
    );
  }
}
