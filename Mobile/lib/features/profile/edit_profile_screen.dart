import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/api/api_exception.dart';
import '../../core/models/user_model.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/utils/rwanda_phone.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_banner.dart';
import '../../ui/widgets/cn_button.dart';
import '../../ui/widgets/cn_phone_input.dart';
import '../../ui/widgets/cn_text_field.dart';
import 'account_kit.dart';

/// "788 123 456" from a stored "+250788123456" (empty when there is none), for
/// the phone field, which shows the +250 separately.
String nationalPart(String? stored) {
  final c = normalizeRwandaMobile(stored);
  if (c == null) return '';
  final n = c.substring(3);
  return '${n.substring(0, 3)} ${n.substring(3, 6)} ${n.substring(6)}';
}

/// Stitch flow 8A: Edit profile.
///
/// Not built from the design: "Country & City" (the app is Rwanda only), the
/// "Preferred Neighborhood" list (the server stores no such preference, so it
/// would have changed nothing), and the "MoMo Verified" badge (nothing verifies
/// a number with the mobile-money provider here). The email is shown but not
/// editable, as on the server.
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  late final TextEditingController _first;
  late final TextEditingController _last;
  late final TextEditingController _phone;
  final _email = TextEditingController();

  bool _busy = false;
  bool _photoBusy = false;
  bool _submitted = false;
  String? _problem;
  String? _done;

  @override
  void initState() {
    super.initState();
    final user = ref.read(currentUserProvider);
    _first = TextEditingController(text: user?.firstName ?? '');
    _last = TextEditingController(text: user?.lastName ?? '');
    _phone = TextEditingController(text: nationalPart(user?.phone));
    _email.text = user?.email ?? '';
    // If the profile arrives after the screen opens, fill in what is still empty.
    ref.listenManual<AppUser?>(currentUserProvider, (_, next) {
      if (next == null || !mounted) return;
      if (_first.text.isEmpty) _first.text = next.firstName;
      if (_last.text.isEmpty) _last.text = next.lastName;
      if (_phone.text.isEmpty) _phone.text = nationalPart(next.phone);
      if (_email.text.isEmpty) _email.text = next.email;
      setState(() {});
    });
  }

  @override
  void dispose() {
    _first.dispose();
    _last.dispose();
    _phone.dispose();
    _email.dispose();
    super.dispose();
  }

  String? get _firstError => _submitted && _first.text.trim().isEmpty
      ? 'Please enter your first name.'
      : null;
  String? get _lastError => _submitted && _last.text.trim().isEmpty
      ? 'Please enter your last name.'
      : null;
  String? get _phoneError {
    if (!_submitted) return null;
    final t = _phone.text.trim();
    if (t.isEmpty) return null; // blank leaves the saved number alone
    return isRwandaMobile(t)
        ? null
        : 'Enter a Rwandan mobile number, like 788 123 456.';
  }

  Future<void> _save() async {
    setState(() {
      _submitted = true;
      _problem = null;
      _done = null;
    });
    if (_firstError != null || _lastError != null || _phoneError != null) {
      return;
    }
    setState(() => _busy = true);
    try {
      final raw = _phone.text.trim();
      await ref.read(authProvider.notifier).updateProfile(
            firstName: _first.text.trim(),
            lastName: _last.text.trim(),
            phone: raw.isEmpty ? null : toInternationalRwandaMobile(raw),
          );
      HapticFeedback.mediumImpact();
      if (mounted) setState(() => _done = 'Profile updated.');
    } on ApiException catch (e) {
      if (mounted) setState(() => _problem = e.message);
    } catch (_) {
      if (mounted) {
        setState(() =>
            _problem = "We couldn't save your changes. Please try again.");
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickPhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: CnColors.surfaceContainerLowest,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(CnRadius.lg))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
              CnSpace.margin, 0, CnSpace.margin, CnSpace.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Change photo',
                  style: CnText.headlineMd.copyWith(color: CnColors.primary)),
              const SizedBox(height: 8),
              SettingsRow(
                icon: Symbols.photo_library,
                label: 'Choose from gallery',
                chevron: false,
                onTap: () => Navigator.pop(ctx, ImageSource.gallery),
              ),
              SettingsRow(
                icon: Symbols.photo_camera,
                label: 'Take a photo',
                chevron: false,
                onTap: () => Navigator.pop(ctx, ImageSource.camera),
              ),
            ],
          ),
        ),
      ),
    );
    if (source == null) return;

    setState(() {
      _photoBusy = true;
      _problem = null;
      _done = null;
    });
    try {
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 85,
      );
      if (file == null) return;
      await ref.read(authProvider.notifier).uploadAvatar(file.path);
      HapticFeedback.mediumImpact();
      if (mounted) setState(() => _done = 'Photo updated.');
    } on ApiException catch (e) {
      if (mounted) setState(() => _problem = e.message);
    } catch (_) {
      if (mounted) {
        setState(() =>
            _problem = "We couldn't upload that photo. Please try again.");
      }
    } finally {
      if (mounted) setState(() => _photoBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          const AccountTopBar(title: 'Edit Profile'),
          Expanded(
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(
                  CnSpace.margin - 4, 22, CnSpace.margin - 4, CnSpace.xl),
              children: [
                Center(
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      ProfileAvatar(
                        initials: initialsOf(user?.firstName, user?.lastName),
                        url: user?.avatar,
                        size: 96,
                        background: CnColors.secondaryContainer,
                        foreground: CnColors.primaryContainer,
                      ),
                      if (_photoBusy)
                        const SizedBox(
                          width: 32,
                          height: 32,
                          child: CircularProgressIndicator(
                              strokeWidth: 3, color: CnColors.sunnyYellow),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Center(
                  child: IntrinsicWidth(
                    child: CnButton.outlined(
                      label: 'Change photo',
                      leading: Symbols.photo_camera,
                      height: 48,
                      expand: false,
                      onPressed: _photoBusy ? null : _pickPhoto,
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: CnTextField(
                        label: 'First name',
                        controller: _first,
                        hint: 'First name',
                        style: CnFieldStyle.pill,
                        height: 56,
                        horizontalPadding: 16,
                        textInputAction: TextInputAction.next,
                        capitalization: TextCapitalization.words,
                        autofillHints: const [AutofillHints.givenName],
                        errorText: _firstError,
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: CnTextField(
                        label: 'Last name',
                        controller: _last,
                        hint: 'Last name',
                        style: CnFieldStyle.pill,
                        height: 56,
                        horizontalPadding: 16,
                        textInputAction: TextInputAction.next,
                        capitalization: TextCapitalization.words,
                        autofillHints: const [AutofillHints.familyName],
                        errorText: _lastError,
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: CnSpace.md),
                Text('Mobile number',
                    style: CnText.titleSm
                        .copyWith(color: CnColors.primaryContainer)),
                const SizedBox(height: 6),
                CnPhoneInput(
                  controller: _phone,
                  hint: '788 000 000',
                  errorText: _phoneError,
                  textInputAction: TextInputAction.done,
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => _busy ? null : _save(),
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 4, top: 6),
                  child: Text('MTN or Airtel',
                      style: CnText.bodyMd
                          .copyWith(color: CnColors.onSurfaceVariant)),
                ),
                const SizedBox(height: CnSpace.md),
                CnTextField(
                  label: 'Email address',
                  controller: _email,
                  style: CnFieldStyle.pill,
                  height: 56,
                  horizontalPadding: 16,
                  leadingIcon: Symbols.lock,
                  fill: CnColors.surfaceContainerLow,
                  enabled: false,
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 8, top: 6),
                  child: Text(
                    "Your email is how you log in, so it can't be changed here.",
                    style: CnText.labelSm.copyWith(
                        color: CnColors.onSurfaceVariant,
                        fontWeight: FontWeight.w500),
                  ),
                ),
                if (_problem != null) ...[
                  const SizedBox(height: CnSpace.md),
                  CnBanner.error(_problem!),
                ],
                if (_done != null) ...[
                  const SizedBox(height: CnSpace.md),
                  CnBanner.success(_done!),
                ],
                const SizedBox(height: CnSpace.lg),
                CnButton.cta(
                  label: 'Save changes',
                  trailing: Symbols.arrow_forward,
                  loading: _busy,
                  onPressed: (_busy || _photoBusy) ? null : _save,
                ),
                const SizedBox(height: 12),
                Center(
                  child: CnInlineLink(
                    label: 'Cancel changes',
                    style: CnText.bodySemibold.copyWith(
                      color: CnColors.primaryContainer,
                      decoration: TextDecoration.underline,
                    ),
                    onTap: () => context.canPop()
                        ? context.pop()
                        : context.go('/profile'),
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
