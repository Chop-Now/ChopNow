import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_button.dart';
import '../../ui/widgets/cn_form_page.dart';
import '../../core/utils/app_features.dart';

/// Which kind of account to create (design B2: "Choose how you will use
/// ChopNow"). Customers and riders share the personal sign-up form; vendors
/// get the two-step business form.
class ChooseRoleScreen extends StatefulWidget {
  const ChooseRoleScreen({super.key});

  @override
  State<ChooseRoleScreen> createState() => _ChooseRoleScreenState();
}

class _ChooseRoleScreenState extends State<ChooseRoleScreen> {
  String _role = 'customer';

  void _continue() {
    if (_role == 'vendor') {
      context.push('/auth/register/vendor');
    } else {
      context.push('/auth/register/account', extra: _role);
    }
  }

  @override
  Widget build(BuildContext context) {
    return CnFormPage(
      fillBody: true,
      onBack: () => context.canPop() ? context.pop() : context.go('/welcome'),
      eyebrow: 'Create account',
      headline: 'Choose how you\nwill use ChopNow.',
      topGap: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RadioGroupSemantics(
            label: 'Select your role',
            child: Column(
              children: [
                _RoleCard(
                  icon: Symbols.shopping_bag,
                  title: 'Customer',
                  subtitle: 'Buy fresh surplus food at great prices',
                  selected: _role == 'customer',
                  onTap: () => setState(() => _role = 'customer'),
                ),
                const SizedBox(height: 12),
                _RoleCard(
                  icon: Symbols.storefront,
                  title: 'Vendor',
                  subtitle: 'Sell surplus food and reduce waste',
                  selected: _role == 'vendor',
                  onTap: () => setState(() => _role = 'vendor'),
                ),
                if (AppFeatures.riderApp) ...[
                  const SizedBox(height: 12),
                  _RoleCard(
                    icon: Symbols.deployed_code,
                    title: 'Rider',
                    subtitle: 'Deliver orders and earn',
                    selected: _role == 'rider',
                    onTap: () => setState(() => _role = 'rider'),
                  ),
                ],
              ],
            ),
          ),
          const Spacer(),
          const SizedBox(height: CnSpace.lg),
          CnButton.dark(label: 'Continue', onPressed: _continue),
          const SizedBox(height: CnSpace.md),
          _LoginPrompt(onLogin: () => context.go('/auth/login')),
        ],
      ),
    );
  }
}

/// Groups the role cards for screen readers.
class RadioGroupSemantics extends StatelessWidget {
  const RadioGroupSemantics({
    super.key,
    required this.label,
    required this.child,
  });

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Semantics(container: true, label: label, child: child);
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      button: true,
      label: '$title. $subtitle',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: selected
                ? CnColors.surfaceContainerLow
                : CnColors.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(CnRadius.lg),
            border: Border.all(
              color:
                  selected ? CnColors.primaryContainer : CnColors.outlineVariant,
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: selected
                      ? CnColors.primaryContainer
                      : CnColors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(CnRadius.md),
                ),
                child: Icon(
                  icon,
                  size: 26,
                  color: selected
                      ? CnColors.secondaryContainer
                      : CnColors.primaryContainer,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: CnText.headlineMd
                          .copyWith(color: CnColors.primaryContainer),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: CnText.bodyMd
                          .copyWith(color: CnColors.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              if (selected) ...[
                const SizedBox(width: 8),
                Container(
                  width: 26,
                  height: 26,
                  decoration: const BoxDecoration(
                    color: CnColors.secondaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Symbols.check,
                    size: 16,
                    weight: 700,
                    color: CnColors.primaryContainer,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _LoginPrompt extends StatelessWidget {
  const _LoginPrompt({required this.onLogin});

  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) {
    // A Wrap, not a Row: with large text on a narrow phone the link drops to a
    // second line instead of running off the screen.
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          'Already have an account?',
          style: CnText.bodyLg.copyWith(color: CnColors.primary),
        ),
        const SizedBox(width: 6),
        CnInlineLink(
          label: 'Log in',
          style: CnText.bodyLg.copyWith(
            fontWeight: FontWeight.w700,
            decoration: TextDecoration.underline,
          ),
          onTap: onLogin,
        ),
      ],
    );
  }
}
