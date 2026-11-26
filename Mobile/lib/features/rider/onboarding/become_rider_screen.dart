import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_endpoints.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/models/user_model.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/providers/platform_settings_provider.dart';
import '../../../core/utils/rider_application.dart';
import '../../../core/utils/rwanda_phone.dart';
import '../../../core/utils/vendor_verification.dart' show documentProblem, fileSizeLabel, kDocumentExtensions;
import '../../../ui/cn_tokens.dart';
import '../../../ui/widgets/cn_banner.dart';
import '../../../ui/widgets/cn_button.dart';
import '../../../ui/widgets/cn_phone_input.dart';
import '../../../ui/widgets/cn_text_field.dart';
import '../../business/verification/verification_kit.dart' show StepHeader;
import '../../business/verification/verification_state.dart' show PickedDoc;
import '../../profile/account_kit.dart';
import '../../system/system_screens.dart' show SystemArt;

/// Picks a document: from the camera or from the phone's files. Replaceable in tests.
typedef RiderDocPicker = Future<PickedDoc?> Function({required bool camera});

final riderDocPickerProvider = Provider<RiderDocPicker>((ref) {
  return ({required bool camera}) async {
    if (camera) {
      final shot = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 85, maxWidth: 2000);
      return shot == null ? null : PickedDoc(path: shot.path, name: shot.name, bytes: await shot.length());
    }
    final r = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: kDocumentExtensions);
    final f = (r == null || r.files.isEmpty) ? null : r.files.first;
    return (f == null || f.path == null) ? null : PickedDoc(path: f.path!, name: f.name, bytes: f.size);
  };
});

/// Sends the application. Replaceable in tests (real file reads do not mix
/// with the fake clock).
typedef RiderApplicationSender = Future<void> Function({
  required Map<String, String> fields,
  required String vehiclePhotoPath,
  required String idPhotoPath,
});

final riderApplicationSenderProvider = Provider<RiderApplicationSender>((ref) {
  return ({required fields, required vehiclePhotoPath, required idPhotoPath}) async {
    final form = FormData();
    fields.forEach((k, v) => form.fields.add(MapEntry(k, v)));
    String name(String p) => p.split(RegExp(r'[\\/]')).last;
    form.files.add(MapEntry('vehiclePhoto', await MultipartFile.fromFile(vehiclePhotoPath, filename: name(vehiclePhotoPath))));
    form.files.add(MapEntry('nationalIdPhoto', await MultipartFile.fromFile(idPhotoPath, filename: name(idPhotoPath))));
    await ApiClient.instance.post(AppEndpoints.applyRider, data: form);
  };
});

/// Stitch flow 10A: becoming a rider. The landing page, three steps (vehicle,
/// identity, photos), then the application's status. What it shows follows the
/// account's `riderStatus`.
class BecomeRiderScreen extends ConsumerStatefulWidget {
  const BecomeRiderScreen({super.key, this.clock = DateTime.now});

  final DateTime Function() clock;

  @override
  ConsumerState<BecomeRiderScreen> createState() => _BecomeRiderState();
}

class _BecomeRiderState extends ConsumerState<BecomeRiderScreen> {
  /// 0 = landing, 1..3 = the steps.
  int _step = 0;
  String? _vehicle;
  final _id = TextEditingController();
  final _plate = TextEditingController();
  final _phone = TextEditingController();
  PickedDoc? _vehiclePhoto;
  PickedDoc? _idPhoto;
  bool _tried = false;
  bool _busy = false;
  bool _editing = false;
  String? _problem;
  String? _vehiclePhotoProblem;
  String? _idPhotoProblem;
  bool _filled = false;

  @override
  void dispose() {
    _id.dispose();
    _plate.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _fillFrom(AppUser u) {
    if (_filled) return;
    _filled = true;
    final d = u.riderDetails ?? const {};
    _vehicle ??= d['vehicleType'] as String?;
    final p = normalizeRwandaMobile(u.phone);
    if (p != null) _phone.text = '${p.substring(3, 6)} ${p.substring(6, 9)} ${p.substring(9)}';
  }

  bool _phoneOnFile(AppUser u) => normalizeRwandaMobile(u.phone) != null;

  void _back() {
    if (_step > 1) {
      setState(() {
        _step--;
        _problem = null;
      });
    } else if (_step == 1) {
      setState(() => _step = _editing ? 1 : 0);
      if (_editing) context.canPop() ? context.pop() : context.go('/profile');
    } else {
      context.canPop() ? context.pop() : context.go('/profile');
    }
  }

  void _next(AppUser u) {
    setState(() {
      _tried = true;
      _problem = null;
    });
    if (_step == 1) {
      if (_vehicle == null) return;
      setState(() {
        _step = 2;
        _tried = false;
      });
    } else if (_step == 2) {
      final idP = nationalIdProblem(_id.text);
      final plateP = plateProblem(_plate.text, _vehicle);
      final phoneP = _phoneOnFile(u) || isRwandaMobile(_phone.text) ? null : 'Enter a Rwandan mobile number, like 788 123 456.';
      if (idP != null || plateP != null || phoneP != null) {
        HapticFeedback.mediumImpact();
        return;
      }
      setState(() {
        _step = 3;
        _tried = false;
      });
    }
  }

  Future<void> _pick(bool vehicle, bool camera) async {
    setState(() {
      _problem = null;
      if (vehicle) {
        _vehiclePhotoProblem = null;
      } else {
        _idPhotoProblem = null;
      }
    });
    try {
      final doc = await ref.read(riderDocPickerProvider)(camera: camera);
      if (doc == null) return;
      final issue = documentProblem(name: doc.name, bytes: doc.bytes);
      if (issue != null) {
        setState(() => vehicle ? _vehiclePhotoProblem = issue : _idPhotoProblem = issue);
        return;
      }
      HapticFeedback.selectionClick();
      setState(() => vehicle ? _vehiclePhoto = doc : _idPhoto = doc);
    } catch (_) {
      if (mounted) {
        setState(() => _problem = camera
            ? "We couldn't open the camera. Allow camera access in your phone's settings, or upload a file."
            : "We couldn't open that file. Please try another.");
      }
    }
  }

  Future<void> _submit(AppUser u) async {
    setState(() {
      _tried = true;
      _problem = null;
    });
    final p = applicationProblems(
      vehicle: _vehicle,
      nationalId: _id.text,
      plate: _plate.text,
      hasVehiclePhoto: _vehiclePhoto != null,
      hasIdPhoto: _idPhoto != null,
    );
    if (p.vehiclePhoto != null || p.idPhoto != null) {
      HapticFeedback.mediumImpact();
      return;
    }
    setState(() => _busy = true);
    try {
      final phone = toInternationalRwandaMobile(_phoneOnFile(u) ? u.phone : _phone.text) ?? '';
      await ref.read(riderApplicationSenderProvider)(
        fields: {
          'phone': phone,
          'vehicleType': _vehicle!,
          'nationalId': cleanNationalId(_id.text),
          if (needsPlate(_vehicle)) 'licensePlate': cleanPlate(_plate.text),
        },
        vehiclePhotoPath: _vehiclePhoto!.path,
        idPhotoPath: _idPhoto!.path,
      );
      await ref.read(authProvider.notifier).refreshProfile();
      HapticFeedback.heavyImpact();
      if (mounted) setState(() => _editing = false);
    } on DioException catch (e) {
      if (mounted) setState(() => _problem = ApiException.fromDioError(e).message);
    } catch (_) {
      if (mounted) setState(() => _problem = "We couldn't send your application. Please check your connection and try again.");
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openDashboard(AppUser u) async {
    try {
      if (!u.roles.contains('rider')) {
        await ref.read(authProvider.notifier).addRiderRole();
      } else if (u.activeRole != 'rider') {
        await ref.read(authProvider.notifier).switchRole('rider');
      }
      if (mounted) context.go('/rider/dashboard');
    } catch (_) {
      if (mounted) setState(() => _problem = "We couldn't open your rider account. Please try again.");
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    if (user == null) {
      return const Scaffold(backgroundColor: CnColors.surface, body: Center(child: CircularProgressIndicator(color: CnColors.primaryContainer)));
    }
    _fillFrom(user);
    final status = user.riderStatus;
    final settings = ref.watch(platformSettingsProvider).valueOrNull;
    final help = settings?.supportPhone ?? settings?.courierHelpPhone ?? '';

    if (status == 'approved') {
      return _Approved(onOpen: () => _openDashboard(user), problem: _problem);
    }
    if (status == 'pending' && !_editing) {
      return _Pending(user: user, now: widget.clock(), help: help, onHome: () => context.go('/home'), onRefresh: () => ref.read(authProvider.notifier).refreshProfile());
    }
    if (status == 'rejected' && !_editing) {
      return _NotApproved(
        user: user,
        help: help,
        email: settings?.supportEmail,
        onUpdate: () => setState(() {
          _editing = true;
          _step = 1;
          _vehicle ??= (user.riderDetails ?? const {})['vehicleType'] as String?;
        }),
        onHome: () => context.go('/home'),
      );
    }

    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          AccountTopBar(
            title: switch (_step) {
              1 => 'Vehicle Selection',
              2 => 'Personal Details',
              3 => 'Document Upload',
              _ => 'Deliver and Earn',
            },
            fallback: '/profile',
            onBackOverride: _back,
          ),
          Expanded(child: _body(user)),
        ],
      ),
    );
  }

  Widget _body(AppUser u) {
    switch (_step) {
      case 1:
        return _vehicleStep(u);
      case 2:
        return _detailsStep(u);
      case 3:
        return _docsStep(u);
      default:
        return _landing();
    }
  }

  Widget _landing() => ListView(
        padding: const EdgeInsets.fromLTRB(CnSpace.margin, CnSpace.lg, CnSpace.margin, CnSpace.xl),
        children: [
          const Center(child: SystemArt(icon: Symbols.two_wheeler)),
          const SizedBox(height: CnSpace.md),
          Center(
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                for (final v in kVehicles)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(color: CnColors.primaryFixed, borderRadius: BorderRadius.circular(CnRadius.full)),
                    child: Text(v.label, style: CnText.labelMd.copyWith(color: CnColors.onPrimaryFixedVariant)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: CnSpace.lg),
          Text('Deliver and earn', textAlign: TextAlign.center, style: CnText.displayMd.copyWith(color: CnColors.primary)),
          const SizedBox(height: 8),
          Text('Deliver surplus food orders around Kigali.',
              textAlign: TextAlign.center, style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
          const SizedBox(height: CnSpace.lg),
          CnButton.cta(
            label: 'Become a rider',
            trailing: Symbols.arrow_forward,
            onPressed: () => setState(() {
              _step = 1;
              _tried = false;
            }),
          ),
          const SizedBox(height: CnSpace.md),
          Center(
            child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('Already registered as a delivery partner? ', style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
                CnButton.text(label: 'Log in', expand: false, onPressed: () => context.go('/auth/login')),
              ],
            ),
          ),
        ],
      );

  Widget _vehicleStep(AppUser u) => ListView(
        padding: const EdgeInsets.fromLTRB(CnSpace.margin, CnSpace.md, CnSpace.margin, CnSpace.xl),
        children: [
          const StepHeader(step: 1, label: 'Vehicle Type'),
          const SizedBox(height: CnSpace.lg),
          Text('Choose your vehicle', style: CnText.displayMd.copyWith(color: CnColors.primary, height: 1.2)),
          const SizedBox(height: 4),
          Text('Select how you will deliver surplus meals and groceries across Kigali.',
              style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
          const SizedBox(height: CnSpace.md),
          for (final v in kVehicles)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _VehicleCard(
                option: v,
                selected: _vehicle == v.key,
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _vehicle = v.key);
                },
              ),
            ),
          if (_tried && _vehicle == null) Text('Choose how you will deliver.', style: CnText.labelMd.copyWith(color: CnColors.error)),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Symbols.info, size: 18, color: CnColors.onSurfaceVariant),
              const SizedBox(width: 8),
              Expanded(
                child: Text('You can change or add vehicle types later in your rider profile.',
                    style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
              ),
            ],
          ),
          const SizedBox(height: CnSpace.lg),
          CnButton.cta(label: 'Continue to Step 2', trailing: Symbols.arrow_forward, onPressed: () => _next(u)),
        ],
      );

  Widget _detailsStep(AppUser u) {
    final idOk = nationalIdProblem(_id.text) == null;
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(CnSpace.margin, CnSpace.md, CnSpace.margin, CnSpace.xl),
      children: [
        const StepHeader(step: 2, label: 'Identity & Details'),
        const SizedBox(height: CnSpace.lg),
        Text('Your identity & contact', style: CnText.displayMd.copyWith(color: CnColors.primary, height: 1.2)),
        const SizedBox(height: 4),
        Text('Provide your National ID number and, for a motorcycle or car, your license plate.',
            style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
        const SizedBox(height: CnSpace.lg),
        CnTextField(
          label: 'National ID number (NIDA) *',
          controller: _id,
          hint: '1199080012345678',
          style: CnFieldStyle.card,
          height: 56,
          leadingIcon: Symbols.badge,
          keyboardType: TextInputType.number,
          showValidTick: idOk,
          errorText: _tried ? nationalIdProblem(_id.text) : null,
          maxLength: 20,
          onChanged: (_) => setState(() {}),
        ),
        if (!_tried || idOk)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('Must be a valid 16-digit Rwandan National ID',
                style: CnText.labelMd.copyWith(color: idOk ? CnColors.primaryContainer : CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
          ),
        if (needsPlate(_vehicle)) ...[
          const SizedBox(height: CnSpace.md),
          CnTextField(
            label: 'Vehicle plate number *',
            controller: _plate,
            hint: 'RA 123 A',
            style: CnFieldStyle.card,
            height: 56,
            leadingIcon: _vehicle == 'car' ? Symbols.directions_car : Symbols.two_wheeler,
            capitalization: TextCapitalization.characters,
            errorText: _tried ? plateProblem(_plate.text, _vehicle) : null,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 6),
          Text('Required for Motorcycle or Car delivery partners.',
              style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
        ],
        if (!_phoneOnFile(u)) ...[
          const SizedBox(height: CnSpace.md),
          Text('Your phone number *', style: CnText.labelLg.copyWith(color: CnColors.onSurface)),
          const SizedBox(height: 6),
          CnPhoneInput(
            controller: _phone,
            hint: '788 123 456',
            errorText: _tried && !isRwandaMobile(_phone.text) ? 'Enter a Rwandan mobile number, like 788 123 456.' : null,
            onChanged: (_) => setState(() {}),
          ),
        ],
        const SizedBox(height: CnSpace.lg),
        CnButton.cta(label: 'Continue to Step 3', trailing: Symbols.arrow_forward, onPressed: () => _next(u)),
        const SizedBox(height: CnSpace.md),
        Center(child: Text('ChopNow Partner Network • Kigali, Rwanda', style: CnText.labelSm.copyWith(color: CnColors.outline))),
      ],
    );
  }

  Widget _docsStep(AppUser u) => ListView(
        padding: const EdgeInsets.fromLTRB(CnSpace.margin, CnSpace.md, CnSpace.margin, CnSpace.xl),
        children: [
          const StepHeader(step: 3, label: 'Verification Photos'),
          const SizedBox(height: CnSpace.lg),
          Text('Upload verification photos', style: CnText.displayMd.copyWith(color: CnColors.primary, height: 1.2)),
          const SizedBox(height: 4),
          Text('Provide clear photos of your vehicle and your national ID or passport to complete your rider identity verification.',
              style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
          const SizedBox(height: CnSpace.md),
          _DocCard(
            icon: Symbols.two_wheeler,
            title: 'Vehicle Photo or Proof',
            subtitle: 'Vehicle photo or registration document',
            doc: _vehiclePhoto,
            error: _vehiclePhotoProblem ?? (_tried && _vehiclePhoto == null ? 'Add a photo of your vehicle or its registration.' : null),
            onCamera: () => _pick(true, true),
            onFile: () => _pick(true, false),
          ),
          const SizedBox(height: 12),
          _DocCard(
            icon: Symbols.badge,
            title: 'National ID or Passport',
            subtitle: 'National ID / passport front & back',
            doc: _idPhoto,
            error: _idPhotoProblem ?? (_tried && _idPhoto == null ? 'Add a photo of your National ID or passport.' : null),
            onCamera: () => _pick(false, true),
            onFile: () => _pick(false, false),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: CnColors.secondaryFixed.withValues(alpha: 0.5), borderRadius: BorderRadius.circular(CnRadius.base)),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Symbols.info, size: 20, color: CnColors.primaryContainer),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Photo requirements', style: CnText.titleSm.copyWith(color: CnColors.primary)),
                      Text('Please ensure documents are clear, well-lit, fully visible, and not blurred.',
                          style: CnText.labelMd.copyWith(color: CnColors.onSurface, fontWeight: FontWeight.w400)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (_problem != null) ...[
            const SizedBox(height: CnSpace.md),
            CnBanner.error(_problem!),
          ],
          const SizedBox(height: CnSpace.lg),
          CnButton.cta(label: 'Submit for verification', trailing: Symbols.arrow_forward, loading: _busy, onPressed: _busy ? null : () => _submit(u)),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Symbols.security, size: 16, color: CnColors.onSurfaceVariant),
              const SizedBox(width: 6),
              Flexible(
                child: Text('Documents are securely encrypted and verified',
                    style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
              ),
            ],
          ),
        ],
      );
}

class _VehicleCard extends StatelessWidget {
  const _VehicleCard({required this.option, required this.selected, required this.onTap});

  final VehicleOption option;
  final bool selected;
  final VoidCallback onTap;

  static IconData _icon(String name) => switch (name) {
        'pedal_bike' => Symbols.pedal_bike,
        'two_wheeler' => Symbols.two_wheeler,
        _ => Symbols.directions_car,
      };

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        label: option.label,
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            constraints: const BoxConstraints(minHeight: 72),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: selected ? CnColors.primaryFixed.withValues(alpha: 0.6) : CnColors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(CnRadius.lg),
              border: Border.all(color: selected ? CnColors.primaryContainer : Colors.transparent, width: 2),
              boxShadow: CnShadow.sm,
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: selected ? CnColors.primaryContainer : CnColors.primaryFixed, shape: BoxShape.circle),
                  child: Icon(_icon(option.icon), size: 24, color: selected ? CnColors.onPrimary : CnColors.primaryContainer),
                ),
                const SizedBox(width: 14),
                Expanded(child: Text(option.label, style: CnText.titleSm.copyWith(color: CnColors.primary))),
                if (selected) const Icon(Symbols.check_circle, size: 24, fill: 1, color: CnColors.primaryContainer),
              ],
            ),
          ),
        ),
      );
}

class _DocCard extends StatelessWidget {
  const _DocCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.doc,
    required this.error,
    required this.onCamera,
    required this.onFile,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final PickedDoc? doc;
  final String? error;
  final VoidCallback onCamera;
  final VoidCallback onFile;

  @override
  Widget build(BuildContext context) => AccountCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 22, color: CnColors.primaryContainer),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: CnText.titleSm.copyWith(color: CnColors.primary)),
                      Text(subtitle, style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: doc != null ? CnColors.primaryFixed : CnColors.secondaryFixed,
                    borderRadius: BorderRadius.circular(CnRadius.full),
                  ),
                  child: Text(doc != null ? 'Ready' : 'Required',
                      style: CnText.labelSm.copyWith(color: doc != null ? CnColors.onPrimaryFixedVariant : CnColors.onSecondaryContainer)),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (doc != null)
              Row(
                children: [
                  const Icon(Symbols.image, size: 20, color: CnColors.onSurfaceVariant),
                  const SizedBox(width: 8),
                  Expanded(child: Text(doc!.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: CnText.bodyMd.copyWith(color: CnColors.onSurface))),
                  const SizedBox(width: 6),
                  Text('(${fileSizeLabel(doc!.bytes)})', style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant)),
                  const SizedBox(width: 4),
                  const Icon(Symbols.check_circle, size: 20, fill: 1, color: CnColors.primaryContainer),
                ],
              ),
            if (doc == null)
              Text('PNG, JPG or PDF up to 10MB', style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                CnButton.outlined(label: doc == null ? 'Take photo' : 'Retake photo', leading: Symbols.photo_camera, height: 44, expand: false, onPressed: onCamera),
                CnButton.outlined(label: doc == null ? 'Upload file' : 'Change file', leading: Symbols.folder_open, height: 44, expand: false, onPressed: onFile),
              ],
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Symbols.error, size: 16, color: CnColors.error),
                    const SizedBox(width: 6),
                    Expanded(child: Text(error!, style: CnText.labelMd.copyWith(color: CnColors.error))),
                  ],
                ),
              ),
          ],
        ),
      );
}

class _Pending extends StatelessWidget {
  const _Pending({required this.user, required this.now, required this.help, required this.onHome, required this.onRefresh});

  final AppUser user;
  final DateTime now;
  final String help;
  final VoidCallback onHome;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final d = user.riderDetails ?? const {};
    final vehicle = d['vehicleType'] as String?;
    final plate = '${d['licensePlate'] ?? ''}'.trim();
    final applied = DateTime.tryParse('${d['appliedAt']}');
    return Scaffold(
      backgroundColor: CnColors.surface,
      body: SafeArea(
        child: RefreshIndicator(
          color: CnColors.primaryContainer,
          onRefresh: onRefresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(CnSpace.margin, CnSpace.lg, CnSpace.margin, CnSpace.xl),
            children: [
              const Center(child: SystemArt(icon: Symbols.hourglass_top, size: 150)),
              const SizedBox(height: CnSpace.md),
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(color: CnColors.secondaryFixed, borderRadius: BorderRadius.circular(CnRadius.full)),
                  child: Text('APPLICATION UNDER REVIEW', style: CnText.labelSm.copyWith(color: CnColors.onSecondaryContainer)),
                ),
              ),
              const SizedBox(height: 10),
              Text('Application pending review', textAlign: TextAlign.center, style: CnText.displayMd.copyWith(color: CnColors.primary)),
              const SizedBox(height: 6),
              Text('We will notify you in the app once reviewed.', textAlign: TextAlign.center, style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
              const SizedBox(height: CnSpace.lg),
              AccountCard(
                padding: const EdgeInsets.all(CnSpace.md),
                child: Column(
                  children: [
                    _Line(icon: Symbols.verified_user, label: 'Reference ID', value: '#${riderReference(user.id)}'),
                    const Divider(height: 24),
                    _Line(
                      icon: Symbols.two_wheeler,
                      label: 'Assigned Vehicle',
                      value: [vehicleLabel(vehicle), if (plate.isNotEmpty) plate].join(' • '),
                    ),
                    const Divider(height: 24),
                    _Line(icon: Symbols.schedule, label: 'Submission Time', value: '${appliedLabel(applied, now)} Kigali'),
                  ],
                ),
              ),
              if (help.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: CnColors.surfaceContainerLow, borderRadius: BorderRadius.circular(CnRadius.base)),
                  child: Row(
                    children: [
                      const Icon(Symbols.support_agent, size: 22, color: CnColors.primaryContainer),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text('Need assistance? Contact support at $help',
                            style: CnText.labelMd.copyWith(color: CnColors.onSurface, fontWeight: FontWeight.w400)),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: CnSpace.lg),
              CnButton.cta(label: 'Back to home', leading: Symbols.home, onPressed: onHome),
            ],
          ),
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Icon(icon, size: 22, color: CnColors.primaryContainer),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant)),
                Text(value, style: CnText.bodySemibold.copyWith(color: CnColors.primary)),
              ],
            ),
          ),
        ],
      );
}

class _NotApproved extends StatelessWidget {
  const _NotApproved({required this.user, required this.help, required this.email, required this.onUpdate, required this.onHome});

  final AppUser user;
  final String help;
  final String? email;
  final VoidCallback onUpdate;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) {
    final reason = '${(user.riderDetails ?? const {})['rejectedReason'] ?? ''}'.trim();
    return Scaffold(
      backgroundColor: CnColors.surface,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(CnSpace.margin, CnSpace.lg, CnSpace.margin, CnSpace.xl),
          children: [
            Center(
              child: Container(
                width: 96,
                height: 96,
                decoration: const BoxDecoration(color: CnColors.errorContainer, shape: BoxShape.circle),
                child: const Icon(Symbols.priority_high, size: 44, color: CnColors.error),
              ),
            ),
            const SizedBox(height: CnSpace.md),
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(color: CnColors.errorContainer, borderRadius: BorderRadius.circular(CnRadius.full)),
                child: Text('ACTION REQUIRED', style: CnText.labelSm.copyWith(color: CnColors.onErrorContainer)),
              ),
            ),
            const SizedBox(height: 10),
            Text('Application not approved', textAlign: TextAlign.center, style: CnText.displayMd.copyWith(color: CnColors.primary)),
            const SizedBox(height: 6),
            Text("We couldn't verify your delivery partner credentials with the photos provided.",
                textAlign: TextAlign.center, style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
            if (reason.isNotEmpty) ...[
              const SizedBox(height: CnSpace.md),
              AccountCard(
                padding: const EdgeInsets.all(CnSpace.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Symbols.rate_review, size: 20, color: CnColors.primaryContainer),
                        const SizedBox(width: 8),
                        Expanded(child: Text('Message from reviewer', style: CnText.titleSm.copyWith(color: CnColors.primary))),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text('ChopNow Verification Team • Ref #${riderReference(user.id)}',
                        style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                    const SizedBox(height: 8),
                    Text('“$reason”', style: CnText.bodyMd.copyWith(color: CnColors.onSurface)),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            Text('Your profile information and vehicle records are saved. Update your details and add your photos again.',
                style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
            const SizedBox(height: CnSpace.lg),
            CnButton.cta(label: 'Update my details', trailing: Symbols.arrow_forward, onPressed: onUpdate),
            const SizedBox(height: 4),
            Center(child: CnButton.text(label: 'Back to home', expand: false, onPressed: onHome)),
            if (help.isNotEmpty || email != null) ...[
              const SizedBox(height: CnSpace.sm),
              Center(
                child: Text(
                  ['Need help with your application?', if (help.isNotEmpty) 'Helpline $help', if (email != null) email!].join(' • '),
                  textAlign: TextAlign.center,
                  style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Approved extends StatelessWidget {
  const _Approved({required this.onOpen, required this.problem});

  final VoidCallback onOpen;
  final String? problem;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: CnColors.surface,
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(CnSpace.margin, CnSpace.xl, CnSpace.margin, CnSpace.xl),
            children: [
              const Center(child: SystemArt(icon: Symbols.verified, size: 160)),
              const SizedBox(height: CnSpace.md),
              Text("You're approved!", textAlign: TextAlign.center, style: CnText.displayMd.copyWith(color: CnColors.primary)),
              const SizedBox(height: 6),
              Text('Go online to start receiving delivery requests.',
                  textAlign: TextAlign.center, style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
              if (problem != null) ...[const SizedBox(height: 12), CnBanner.error(problem!)],
              const SizedBox(height: CnSpace.lg),
              CnButton.cta(label: 'Open rider home', trailing: Symbols.arrow_forward, onPressed: onOpen),
            ],
          ),
        ),
      );
}
