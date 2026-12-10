import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/models/user_model.dart';
import '../../core/providers/auth_provider.dart';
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
    final isVendor = user?.roles.contains('business_owner') ?? false;

    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          _ProfileHeader(user: user),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                  CnSpace.margin - 2, 22, CnSpace.margin - 2, CnSpace.xl),
              children: [
                const MonoSectionLabel('Account & features'),
                HairlineRows(
                  rows: [
                    HairlineRow(
                      icon: Symbols.person,
                      label: 'Profile details',
                      onTap: () => context.push('/profile/edit'),
                    ),
                    HairlineRow(
                      icon: Symbols.lock,
                      label: 'Password & Security',
                      onTap: () => context.push('/profile/settings'),
                    ),
                    HairlineRow(
                      icon: Symbols.location_on,
                      label: 'My addresses',
                      onTap: () => context.push('/profile/addresses'),
                    ),
                    HairlineRow(
                      icon: Symbols.favorite,
                      label: 'Favourites',
                      onTap: () => context.push('/profile/favorites'),
                    ),
                    HairlineRow(
                      icon: Symbols.eco,
                      label: 'My Impact',
                      onTap: () => context.push('/impact'),
                    ),
                    HairlineRow(
                      icon: Symbols.notifications,
                      label: 'Notifications',
                      onTap: () => context.push('/notifications'),
                    ),
                    if (user != null && _switchable(user).length > 1)
                      HairlineRow(
                        icon: Symbols.swap_horiz,
                        label: _switchable(user).contains('business_owner')
                            ? 'Switch to business account'
                            : 'Switch role',
                        onTap: () => _showRoleSwitcher(context, ref, user),
                      )
                    else if (user != null && !isVendor)
                      HairlineRow(
                        icon: Symbols.storefront,
                        label: 'Open a business account',
                        onTap: () => context.push('/sell'),
                      ),
                  ],
                ),
                if (AppFeatures.riderApp && user != null && !user.isRider) ...[
                  const SizedBox(height: 18),
                  _PromoCard(
                    dark: false,
                    icon: Symbols.electric_bike,
                    eyebrow: 'Earn with ChopNow',
                    title: 'Become a ChopNow rider',
                    onTap: () => context.push('/become-rider'),
                  ),
                ],
                if (!isVendor) ...[
                  const SizedBox(height: 18),
                  _PromoCard(
                    dark: true,
                    icon: Symbols.storefront,
                    eyebrow: 'Partner with us',
                    title: 'Sell Surplus on ChopNow',
                    body: 'Register as a Vendor',
                    onTap: () => context.push('/sell'),
                  ),
                ],
                const SizedBox(height: 24),
                const MonoSectionLabel('Help'),
                HairlineRows(
                  rows: [
                    HairlineRow(
                      icon: Symbols.help,
                      label: 'Help & FAQ',
                      onTap: () => context.push('/help'),
                    ),
                    HairlineRow(
                      icon: Symbols.mail,
                      label: 'Contact us',
                      note: 'Write to us',
                      onTap: () => context.push('/contact'),
                    ),
                    HairlineRow(
                      icon: Symbols.shield,
                      label: 'Terms of Service',
                      onTap: () => context.push('/legal/terms'),
                    ),
                    HairlineRow(
                      icon: Symbols.verified_user,
                      label: 'Privacy Policy',
                      onTap: () => context.push('/legal/privacy'),
                    ),
                    HairlineRow(
                      icon: Symbols.settings,
                      label: 'Settings',
                      onTap: () => context.push('/profile/settings'),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                CnButton.outlined(
                  label: 'Log out',
                  leading: Symbols.logout,
                  color: CnColors.tertiaryContainer,
                  borderColor: CnColors.outlineVariant,
                  textStyle: CnText.bodySemibold.copyWith(
                      color: CnColors.tertiaryContainer,
                      fontWeight: FontWeight.w700),
                  onPressed: () => _confirmLogout(context, ref),
                ),
                const SizedBox(height: 22),
                Center(
                  child: Text(
                    'CHOPNOW · VERSION ${AppConstants.appVersion}',
                    textAlign: TextAlign.center,
                    style: CnText.monoCustom(
                      size: 11,
                      line: 16,
                      tracking: 0.24,
                      color: CnColors.onSurfaceVariant,
                    ),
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
      logoSize: 21,
      topPadding: 16,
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
                      size: 68,
                      background: CnColors.secondaryContainer,
                      foreground: CnColors.primaryContainer,
                    ),
                    const SizedBox(width: 14),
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
                                line: 18,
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
                const SizedBox(height: 17),
                CnButton.filled(
                  label: 'Edit profile',
                  height: 44,
                  background: CnColors.surfaceContainerLow,
                  foreground: CnColors.primaryContainer,
                  border: CnColors.outlineVariant,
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

/// The yellow rider and dark vendor invitation bars.
class _PromoCard extends StatelessWidget {
  const _PromoCard({
    required this.dark,
    required this.icon,
    required this.eyebrow,
    required this.title,
    this.body,
    required this.onTap,
  });

  final bool dark;
  final IconData icon;
  final String eyebrow;
  final String title;
  final String? body;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bg = dark ? CnColors.forest : CnColors.secondaryContainer;
    final ink = dark ? CnColors.inverseOnSurface : CnColors.primaryContainer;
    final accent = dark ? CnColors.sunnyYellow : CnColors.primaryContainer;
    return Semantics(
      button: true,
      label: body == null ? '$eyebrow, $title' : '$eyebrow, $title, $body',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          constraints: const BoxConstraints(minHeight: 76),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(CnRadius.xl),
          ),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: dark ? CnColors.sunnyYellow : CnColors.forest,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon,
                    size: 24,
                    color: dark
                        ? CnColors.primaryContainer
                        : CnColors.sunnyYellow),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(eyebrow.toUpperCase(),
                        style: CnText.monoCustom(
                            size: 11, line: 14, tracking: 0.24, color: accent)),
                    Text(title.toUpperCase(),
                        style:
                            CnText.antonCustom(size: 20, line: 22, color: ink)),
                    if (body != null)
                      Text(body!,
                          style: CnText.custom(size: 15, line: 18, color: ink)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Symbols.arrow_forward, size: 24, color: accent),
            ],
          ),
        ),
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
