import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_endpoints.dart';
import '../../core/api/api_exception.dart';
import '../../core/models/user_model.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/providers/platform_settings_provider.dart';
import '../../core/utils/app_links.dart';
import '../../core/utils/password_rules.dart' show isValidEmail;
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_banner.dart';
import '../../ui/widgets/cn_button.dart';
import '../../ui/widgets/cn_text_field.dart';
import '../profile/account_kit.dart';
import 'message_sent_screen.dart';

/// What the form says about itself, shared with its tests.
const contactTopics = [
  'General Inquiry / Order Support',
  'Partner Bakery or Store Inquiry',
  'Payment or Refund Inquiry',
  'Pickup & Delivery Question',
  'Product Feedback & Suggestions',
];

/// The limits the server enforces (Backend/controllers/contactController.js).
const contactMessageMin = 10;
const contactMessageMax = 2000;

/// The first problem with the form, or null. Pure so it can be tested.
({String? name, String? email, String? message}) contactProblems({
  required String name,
  required String email,
  required String message,
}) {
  final n = name.trim();
  final m = message.trim();
  return (
    name: n.length < 2 ? 'Please enter your name.' : null,
    email: isValidEmail(email) ? null : 'Please enter a valid email address.',
    message: m.length < contactMessageMin
        ? 'Please write at least $contactMessageMin characters.'
        : (m.length > contactMessageMax
            ? 'Please keep it under $contactMessageMax characters.'
            : null),
  );
}

/// Stitch flow 8B: Contact us. Sends `POST /contact`; the reply comes by email.
class ContactScreen extends ConsumerStatefulWidget {
  const ContactScreen({super.key, this.clock = DateTime.now});

  final DateTime Function() clock;

  @override
  ConsumerState<ContactScreen> createState() => _ContactScreenState();
}

class _ContactScreenState extends ConsumerState<ContactScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _order = TextEditingController();
  final _message = TextEditingController();
  String _topic = contactTopics.first;

  bool _busy = false;
  bool _submitted = false;
  String? _problem;

  @override
  void initState() {
    super.initState();
    void prefill(AppUser? user) {
      if (user == null) return;
      if (_name.text.isEmpty) {
        _name.text = displayName(user.firstName, user.lastName, fallback: '');
      }
      if (_email.text.isEmpty) _email.text = user.email;
    }

    prefill(ref.read(currentUserProvider));
    // If the profile arrives after the screen opens, fill in what is still empty.
    ref.listenManual<AppUser?>(currentUserProvider, (_, next) {
      if (!mounted) return;
      prefill(next);
      setState(() {});
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _order.dispose();
    _message.dispose();
    super.dispose();
  }

  ({String? name, String? email, String? message}) get _errors =>
      contactProblems(
          name: _name.text, email: _email.text, message: _message.text);

  Future<void> _send() async {
    setState(() {
      _submitted = true;
      _problem = null;
    });
    final e = _errors;
    if (e.name != null || e.email != null || e.message != null) return;

    setState(() => _busy = true);
    try {
      final order = _order.text.trim();
      final res = await ApiClient.instance.post(AppEndpoints.contact, data: {
        'name': _name.text.trim(),
        'email': _email.text.trim(),
        'message': _message.text.trim(),
        'subject': _topic,
        if (order.isNotEmpty) 'orderNumber': order,
      });
      final data = res.data;
      final ref0 = data is Map ? data['reference']?.toString() : null;
      HapticFeedback.mediumImpact();
      if (!mounted) return;
      context.pushReplacement(
        '/contact/sent',
        extra: ContactReceipt(
          reference: ref0,
          email: _email.text.trim(),
          sentAt: widget.clock(),
        ),
      );
    } on DioException catch (err) {
      if (mounted) setState(() => _problem = ApiException.fromDioError(err).message);
    } catch (_) {
      if (mounted) {
        setState(() => _problem = "We couldn't send your message. Please try again.");
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _chooseTopic() async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: CnColors.surfaceContainerLowest,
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
              Text('Subject / Topic',
                  style: CnText.headlineMd.copyWith(color: CnColors.primary)),
              const SizedBox(height: 8),
              for (final t in contactTopics)
                SettingsRow(
                  icon: t == _topic
                      ? Symbols.radio_button_checked
                      : Symbols.radio_button_unchecked,
                  label: t,
                  chevron: false,
                  onTap: () => Navigator.pop(ctx, t),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked != null) setState(() => _topic = picked);
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(platformSettingsProvider).valueOrNull;
    final errors = _submitted ? _errors : (name: null, email: null, message: null);
    final len = _message.text.length;

    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          const AccountTopBar(title: 'Contact Us'),
          Expanded(
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(
                  CnSpace.margin, CnSpace.lg, CnSpace.margin, CnSpace.xl),
              children: [
                Text('CONTACT US',
                    style: CnText.displayMd
                        .copyWith(color: CnColors.primary, height: 1.2)),
                const SizedBox(height: CnSpace.sm),
                Text(
                  'Have a question, feedback, or need help with your order? '
                  'Send us a message. We will reply by email.',
                  style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
                ),
                const SizedBox(height: CnSpace.lg),
                CnTextField(
                  label: 'Your name',
                  controller: _name,
                  hint: 'Your name',
                  style: CnFieldStyle.pill,
                  height: 56,
                  horizontalPadding: 16,
                  leadingIcon: Symbols.person,
                  textInputAction: TextInputAction.next,
                  capitalization: TextCapitalization.words,
                  autofillHints: const [AutofillHints.name],
                  errorText: errors.name,
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: CnSpace.md),
                CnTextField(
                  label: 'Email address',
                  controller: _email,
                  hint: 'your.email@example.com',
                  style: CnFieldStyle.pill,
                  height: 56,
                  horizontalPadding: 16,
                  leadingIcon: Symbols.mail,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  errorText: errors.email,
                  onChanged: (_) => setState(() {}),
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 8, top: 4),
                  child: Text('We will reply to this address.',
                      style: CnText.labelSm.copyWith(
                          color: CnColors.onSurfaceVariant,
                          fontWeight: FontWeight.w500)),
                ),
                const SizedBox(height: CnSpace.md),
                CnTextField(
                  label: 'Order number (optional)',
                  controller: _order,
                  hint: 'e.g. CN-84920',
                  style: CnFieldStyle.pill,
                  height: 56,
                  horizontalPadding: 16,
                  leadingIcon: Symbols.receipt_long,
                  textInputAction: TextInputAction.next,
                  maxLength: 30,
                ),
                const SizedBox(height: CnSpace.md),
                Text('Subject / Topic',
                    style: CnText.labelMd.copyWith(color: CnColors.primary)),
                const SizedBox(height: 6),
                Semantics(
                  button: true,
                  label: 'Subject, $_topic',
                  excludeSemantics: true,
                  onTap: _chooseTopic,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _chooseTopic,
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 56),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: CnColors.surfaceContainer,
                        borderRadius: BorderRadius.circular(CnRadius.full),
                      ),
                      child: Row(
                        children: [
                          const Icon(Symbols.chat_bubble_outline,
                              size: 20, color: CnColors.onSurfaceVariant),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(_topic,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: CnText.bodyMd
                                    .copyWith(color: CnColors.onSurface)),
                          ),
                          const Icon(Symbols.expand_more,
                              size: 22, color: CnColors.onSurfaceVariant),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: CnSpace.md),
                Row(
                  children: [
                    Text('Message',
                        style:
                            CnText.labelMd.copyWith(color: CnColors.primary)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text('Minimum $contactMessageMin characters',
                          textAlign: TextAlign.end,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: CnText.labelSm.copyWith(
                              color: CnColors.onSurfaceVariant,
                              fontWeight: FontWeight.w500)),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: CnColors.surfaceContainer,
                    borderRadius: BorderRadius.circular(CnRadius.base),
                    border: errors.message == null
                        ? null
                        : Border.all(color: CnColors.orange, width: 2),
                  ),
                  child: TextField(
                    controller: _message,
                    minLines: 5,
                    maxLines: 8,
                    maxLength: contactMessageMax,
                    keyboardType: TextInputType.multiline,
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: (_) => setState(() {}),
                    style: CnText.bodyMd.copyWith(color: CnColors.onSurface),
                    cursorColor: CnColors.primaryContainer,
                    buildCounter: (_,
                            {required currentLength,
                            required isFocused,
                            maxLength}) =>
                        null,
                    decoration: InputDecoration(
                      isCollapsed: true,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      hintText: 'Type your message here...',
                      hintStyle: CnText.bodyMd
                          .copyWith(color: CnColors.onSurfaceVariant),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 8, right: 8, top: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          errors.message ?? 'We will reply by email.',
                          style: CnText.labelSm.copyWith(
                              color: errors.message == null
                                  ? CnColors.onSurfaceVariant
                                  : CnColors.error,
                              fontWeight: FontWeight.w500),
                        ),
                      ),
                      Text('$len / $contactMessageMax',
                          style: CnText.labelSm.copyWith(
                              color: CnColors.onSurfaceVariant,
                              fontWeight: FontWeight.w500)),
                    ],
                  ),
                ),
                if (_problem != null) ...[
                  const SizedBox(height: CnSpace.md),
                  CnBanner.error(_problem!),
                ],
                const SizedBox(height: CnSpace.lg),
                CnButton.cta(
                  label: 'Send message',
                  loading: _busy,
                  onPressed: _busy ? null : _send,
                  textStyle: CnText.labelLg,
                ),
                const SizedBox(height: CnSpace.lg),
                _SupportCard(
                  email: settings?.supportEmail,
                  phone: settings?.supportPhone,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SupportCard extends StatelessWidget {
  const _SupportCard({this.email, this.phone});

  final String? email;
  final String? phone;

  @override
  Widget build(BuildContext context) {
    return AccountCard(
      color: CnColors.surfaceContainerLow,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                  color: CnColors.primaryFixed,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Symbols.support_agent,
                    size: 22, color: CnColors.primaryContainer),
              ),
              const SizedBox(width: CnSpace.md - 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('ChopNow Support',
                        style:
                            CnText.titleSm.copyWith(color: CnColors.primary)),
                    Text('We will reply by email',
                        style: CnText.labelMd.copyWith(
                            color: CnColors.onSurfaceVariant,
                            fontWeight: FontWeight.w400)),
                  ],
                ),
              ),
            ],
          ),
          if (email != null) ...[
            const SizedBox(height: CnSpace.sm),
            _Line(
              icon: Symbols.alternate_email,
              label: 'Support email',
              value: email!,
              onTap: () => AppLinks.open('mailto:$email'),
            ),
          ],
          if (phone != null) ...[
            const SizedBox(height: 2),
            _Line(
              icon: Symbols.phone_in_talk,
              label: 'Phone',
              value: phone!,
              onTap: () => AppLinks.open('tel:${phone!.replaceAll(' ', '')}'),
            ),
          ],
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$label: $value',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(
            children: [
              Icon(icon, size: 20, color: CnColors.onSurfaceVariant),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label,
                        style: CnText.labelSm
                            .copyWith(color: CnColors.onSurfaceVariant)),
                    Text(value,
                        style: CnText.labelMd.copyWith(color: CnColors.primary)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
