import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/providers/auth_provider.dart';
import '../../core/services/biometric_service.dart';
import '../../core/services/local_storage_service.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_button.dart';
import '../../ui/widgets/cn_switch.dart';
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
          const AccountTopBar(title: 'Account settings'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                  CnSpace.margin, 14, CnSpace.margin, CnSpace.xl),
              children: [
                Semantics(
                  header: true,
                  child: Text('SETTINGS',
                      style: CnText.antonCustom(
                          size: 56, line: 60, color: CnColors.primary)),
                ),
                const SizedBox(height: 14),
                const MonoSectionLabel('Security'),
                HairlineCard(
                  child: Column(
                    children: [
                      if (_bioAvailable) ...[
                        _SwitchRow(
                          label: _bioLabel,
                          subtitle:
                              'Verify your identity to enable quick sign-in',
                          value: _bioEnabled,
                          onChanged: _toggleBiometric,
                        ),
                        Container(height: 1, color: CnColors.outlineVariant),
                      ],
                      HairlineRow(
                        icon: Symbols.lock,
                        label: 'Change Password',
                        onTap: () => context.push('/profile/password'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 26),
                const MonoSectionLabel('Notifications'),
                HairlineCard(
                  child: Column(
                    children: [
                      // iOS push is switched off for now (see NotificationService),
                      // so the toggle would promise something the app doesn't do.
                      if (defaultTargetPlatform != TargetPlatform.iOS) ...[
                        _SwitchRow(
                          label: 'Push notifications',
                          value: _push,
                          onChanged: (v) => _toggle(
                              'push', v, (x) => setState(() => _push = x)),
                        ),
                        Container(height: 1, color: CnColors.outlineVariant),
                      ],
                      _SwitchRow(
                        label: 'Email notifications',
                        value: _email,
                        onChanged: (v) => _toggle(
                            'email', v, (x) => setState(() => _email = x)),
                      ),
                      Container(height: 1, color: CnColors.outlineVariant),
                      _SwitchRow(
                        label: 'Order status updates',
                        value: _orders,
                        onChanged: (v) => _toggle(
                            'orders', v, (x) => setState(() => _orders = x)),
                      ),
                      Container(height: 1, color: CnColors.outlineVariant),
                      _SwitchRow(
                        label: 'Promotional alerts',
                        value: _promo,
                        onChanged: (v) => _toggle(
                            'promo', v, (x) => setState(() => _promo = x)),
                      ),
                    ],
                  ),
                ),
                if (user?.isBusinessOwner == true) ...[
                  const SizedBox(height: 26),
                  const MonoSectionLabel('Business (vendors)'),
                  HairlineRows(
                    rows: [
                      HairlineRow(
                        icon: Symbols.storefront,
                        label: 'My businesses',
                        onTap: () => context.go('/business/dashboard'),
                      ),
                      HairlineRow(
                        icon: Symbols.wallet,
                        label: 'Payouts & earnings',
                        onTap: () => context.push('/business/payouts'),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 26),
                const MonoSectionLabel('Danger zone',
                    color: CnColors.tertiaryContainer),
                CnButton.outlined(
                  label: 'Delete account',
                  color: CnColors.tertiaryContainer,
                  textStyle: CnText.bodySemibold.copyWith(
                      color: CnColors.tertiaryContainer,
                      fontWeight: FontWeight.w700),
                  onPressed: () => showDeleteAccountDialog(context),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A row of the settings frame: a bold label, an optional grey line under it,
/// and the design's switch on the right.
class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.label,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label,
                        style: CnText.bodySemibold
                            .copyWith(color: CnColors.primaryContainer)),
                    if (subtitle != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(subtitle!,
                            style: CnText.bodyMd
                                .copyWith(color: CnColors.onSurfaceVariant)),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              CnSwitch(value: value, onChanged: onChanged),
            ],
          ),
        ),
      ),
    );
  }
}
