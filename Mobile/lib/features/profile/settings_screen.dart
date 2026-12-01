import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/providers/auth_provider.dart';
import '../../core/services/biometric_service.dart';
import '../../core/services/local_storage_service.dart';
import '../../ui/cn_tokens.dart';
import 'account_kit.dart';
import 'delete_account_dialog.dart';

/// Stitch flow 8A: Account settings. Password, sign-in options, notification
/// preferences, and the danger zone with "Delete account".
///
/// Compared with the old screen: the "About / Privacy / Terms / Report a
/// problem" links now live in Profile (Support & legal), and the "Active
/// sessions" dialog is gone: its "Sign out all" only signed out this device.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _push = true;
  bool _email = true;
  bool _orders = true;
  bool _promo = false;
  bool _bioEnabled = false;
  bool _bioAvailable = false;
  String _bioLabel = 'Biometrics';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final push =
        await LocalStorageService.loadNotifPref('push', defaultValue: true);
    final email =
        await LocalStorageService.loadNotifPref('email', defaultValue: true);
    final orders =
        await LocalStorageService.loadNotifPref('orders', defaultValue: true);
    final promo =
        await LocalStorageService.loadNotifPref('promo', defaultValue: false);
    final available = await BiometricService.isAvailable;
    final enabled = available ? await BiometricService.isEnabled : false;
    final label =
        available ? await BiometricService.biometricLabel : 'Biometrics';
    if (!mounted) return;
    setState(() {
      _push = push;
      _email = email;
      _orders = orders;
      _promo = promo;
      _bioAvailable = available;
      _bioEnabled = enabled;
      _bioLabel = label;
    });
  }

  Future<void> _toggle(String key, bool value, void Function(bool) set) async {
    set(value);
    HapticFeedback.selectionClick();
    await LocalStorageService.saveNotifPref(key, value);
  }

  Future<void> _toggleBiometric(bool value) async {
    if (value) {
      final ok = await BiometricService.authenticate(
          reason: 'Verify your identity to enable quick sign-in');
      if (!ok) return;
    }
    await BiometricService.setEnabled(value);
    if (!mounted) return;
    setState(() => _bioEnabled = value);
    HapticFeedback.selectionClick();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(value
          ? '$_bioLabel enabled for quick sign-in'
          : '$_bioLabel disabled'),
      behavior: SnackBarBehavior.floating,
      duration: const Duration(seconds: 2),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          const AccountTopBar(title: 'Account Settings'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                  CnSpace.margin, CnSpace.md, CnSpace.margin, CnSpace.xl),
              children: [
                Text('ACCOUNT SETTINGS',
                    style: CnText.displayMd.copyWith(color: CnColors.primary)),
                const SizedBox(height: 2),
                Text('Manage your security and Kigali rescue profile',
                    style: CnText.bodyMd
                        .copyWith(color: CnColors.onSurfaceVariant)),
                const AccountSectionLabel('Security'),
                AccountCard(
                  padding: const EdgeInsets.symmetric(
                      horizontal: CnSpace.md, vertical: 4),
                  child: Column(
                    children: [
                      SettingsRow(
                        icon: Symbols.lock_reset,
                        label: 'Change Password',
                        onTap: () => context.push('/profile/password'),
                      ),
                      if (_bioAvailable) ...[
                        const RowDivider(),
                        _SwitchRow(
                          icon: Symbols.fingerprint,
                          label: 'Quick sign-in ($_bioLabel)',
                          subtitle: 'Use $_bioLabel to log in faster',
                          value: _bioEnabled,
                          onChanged: _toggleBiometric,
                        ),
                      ],
                    ],
                  ),
                ),
                const AccountSectionLabel('Notifications'),
                AccountCard(
                  padding: const EdgeInsets.symmetric(
                      horizontal: CnSpace.md, vertical: 4),
                  child: Column(
                    children: [
                      _SwitchRow(
                        icon: Symbols.notifications_active,
                        label: 'Push notifications',
                        subtitle: 'Order updates, deals and reminders',
                        value: _push,
                        onChanged: (v) => _toggle(
                            'push', v, (x) => setState(() => _push = x)),
                      ),
                      const RowDivider(),
                      _SwitchRow(
                        icon: Symbols.mail,
                        label: 'Email notifications',
                        subtitle: 'Receipts and offers',
                        value: _email,
                        onChanged: (v) => _toggle(
                            'email', v, (x) => setState(() => _email = x)),
                      ),
                      const RowDivider(),
                      _SwitchRow(
                        icon: Symbols.receipt_long,
                        label: 'Order status updates',
                        subtitle: 'Be told when your order changes',
                        value: _orders,
                        onChanged: (v) => _toggle(
                            'orders', v, (x) => setState(() => _orders = x)),
                      ),
                      const RowDivider(),
                      _SwitchRow(
                        icon: Symbols.local_offer,
                        label: 'Promotional alerts',
                        subtitle: 'Flash deals and discounts',
                        value: _promo,
                        onChanged: (v) => _toggle(
                            'promo', v, (x) => setState(() => _promo = x)),
                      ),
                    ],
                  ),
                ),
                if (user?.isBusinessOwner == true) ...[
                  const AccountSectionLabel('Business'),
                  AccountCard(
                    padding: const EdgeInsets.symmetric(
                        horizontal: CnSpace.md, vertical: 4),
                    child: Column(
                      children: [
                        SettingsRow(
                          icon: Symbols.storefront,
                          label: 'My businesses',
                          onTap: () => context.go('/business/dashboard'),
                        ),
                        const RowDivider(),
                        SettingsRow(
                          icon: Symbols.payments,
                          label: 'Payouts & earnings',
                          onTap: () => context.push('/business/payouts'),
                        ),
                      ],
                    ),
                  ),
                ],
                const AccountSectionLabel('Danger zone'),
                AccountCard(
                  color: CnColors.errorContainer.withValues(alpha: 0.45),
                  shadow: const [],
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Symbols.warning,
                              size: 24, color: CnColors.error),
                          const SizedBox(width: CnSpace.md - 4),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Delete account',
                                    style: CnText.titleSm.copyWith(
                                        color: CnColors.onErrorContainer)),
                                const SizedBox(height: 2),
                                Text(
                                  'Permanently delete your ChopNow account and data',
                                  style: CnText.bodyMd.copyWith(
                                      color: CnColors.onErrorContainer),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: CnSpace.md - 4),
                      Semantics(
                        button: true,
                        label: 'Delete account',
                        excludeSemantics: true,
                        onTap: () => showDeleteAccountDialog(context),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => showDeleteAccountDialog(context),
                          child: Container(
                            height: 48,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              borderRadius:
                                  BorderRadius.circular(CnRadius.full),
                              border:
                                  Border.all(color: CnColors.error, width: 1.5),
                            ),
                            child: Text('Delete account',
                                style: CnText.labelLg
                                    .copyWith(color: CnColors.error)),
                          ),
                        ),
                      ),
                    ],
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

/// A row with a switch on the right.
class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(
                  color: CnColors.primaryFixed,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 20, color: CnColors.primaryContainer),
              ),
              const SizedBox(width: CnSpace.md - 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label,
                        style: CnText.bodySemibold
                            .copyWith(color: CnColors.primary)),
                    Text(subtitle,
                        style: CnText.labelMd.copyWith(
                            color: CnColors.onSurfaceVariant,
                            fontWeight: FontWeight.w400)),
                  ],
                ),
              ),
              Switch.adaptive(
                value: value,
                onChanged: onChanged,
                activeThumbColor: CnColors.primaryContainer,
                activeTrackColor: CnColors.primaryFixed,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
