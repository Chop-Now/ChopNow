import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_button.dart';
import '../../ui/widgets/cn_form_page.dart';
import '../../ui/widgets/cn_logo.dart';

/// Which kind of account to create (Stitch: "Choose How You Will Use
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
      showBack: false,
      topGap: 48,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(
            child: CnLogoLockup(
              fontSize: 24,
              markColor: CnColors.forest,
              textColor: CnColors.forest,
            ),
          ),
          const SizedBox(height: CnSpace.lg),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              'Choose how you will use ChopNow',
              textAlign: TextAlign.center,
              style: CnText.custom(
                size: 28,
                line: 33.6,
                weight: FontWeight.w800,
                tracking: -0.025,
                color: CnColors.primary,
              ),
            ),
          ),
          const SizedBox(height: CnSpace.sm),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 280),
              child: Text(
                'Select your role to get started with tailored features.',
                textAlign: TextAlign.center,
                style: CnText.bodyMd.copyWith(color: CnColors.onSurface),
              ),
            ),
          ),
          const SizedBox(height: CnSpace.lg),
          RadioGroupSemantics(
            label: 'Select your role',
            child: Column(
              children: [
                _RoleCard(
                  icon: Symbols.shopping_bag,
                  filled: true,
                  title: 'Customer',
                  subtitle: 'Buy fresh surplus food at great prices',
                  selected: _role == 'customer',
                  onTap: () => setState(() => _role = 'customer'),
                ),
                const SizedBox(height: 14),
                _RoleCard(
                  icon: Symbols.storefront,
                  title: 'Vendor',
                  subtitle: 'Sell surplus food and reduce waste',
                  selected: _role == 'vendor',
                  onTap: () => setState(() => _role = 'vendor'),
                ),
                const SizedBox(height: 14),
                _RoleCard(
                  icon: Symbols.two_wheeler,
                  title: 'Rider',
                  subtitle: 'Deliver orders and earn flexibly',
                  selected: _role == 'rider',
                  onTap: () => setState(() => _role = 'rider'),
                ),
              ],
            ),
          ),
          const SizedBox(height: CnSpace.xl),
          CnButton.cta(
            label: 'Continue',
            shadow: CnShadow.md,
            textStyle: CnText.titleSm,
            onPressed: _continue,
          ),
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
    this.filled = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final bool filled;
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
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: selected
                ? CnColors.surfaceContainerLowest
                : CnColors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(CnRadius.lg),
            boxShadow: selected ? CnShadow.md : CnShadow.sm,
          ),
          child: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: selected
                      ? CnColors.secondaryContainer
                      : CnColors.surfaceContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  size: 26,
                  fill: filled ? 1 : 0,
                  color: selected
                      ? CnColors.onSecondaryFixed
                      : CnColors.primary,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: CnText.headlineMd.copyWith(color: CnColors.primary),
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
              const SizedBox(width: 8),
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: selected
                      ? CnColors.primary
                      : CnColors.surfaceContainerHigh,
                  shape: BoxShape.circle,
                ),
                child: selected
                    ? const Icon(
                        Symbols.check,
                        size: 16,
                        weight: 700,
                        color: CnColors.onPrimary,
                      )
                    : null,
              ),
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
          style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
        ),
        const SizedBox(width: 6),
        CnInlineLink(label: 'Log in', onTap: onLogin),
      ],
    );
  }
}
