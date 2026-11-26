import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/api/api_exception.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/providers/business_provider.dart';
import '../../core/utils/app_links.dart';
import '../../core/utils/delivery_spot.dart';
import '../../core/utils/password_rules.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_banner.dart';
import '../../ui/widgets/cn_button.dart';
import '../../ui/widgets/cn_form_page.dart';
import '../../ui/widgets/cn_text_field.dart';
import 'vendor_business_screen.dart';
import 'verify_email_screen.dart';

/// A real place on the map: `[longitude, latitude]` and a readable address.
class ShopFix {
  const ShopFix({required this.coordinates, required this.address});

  final List<double> coordinates;
  final String address;
}

/// Why the phone could not give a location (the text is shown to the person).
class LocationUnavailable implements Exception {
  const LocationUnavailable(this.message);
  final String message;
}

/// Reads the phone's GPS and turns it into an address.
typedef ShopLocator = Future<ShopFix> Function();

/// Turns typed address text into `[longitude, latitude]`, or null if it cannot
/// be found in Rwanda. Never guesses.
typedef ShopGeocoder = Future<List<double>?> Function(String address);

Future<ShopFix> locateWithGps() async {
  if (!await Geolocator.isLocationServiceEnabled()) {
    throw const LocationUnavailable(
      'Location is turned off. Turn it on, or type your address below.',
    );
  }
  var permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
  }
  if (permission == LocationPermission.denied) {
    throw const LocationUnavailable(
      'Location permission was declined. You can type your address below instead.',
    );
  }
  if (permission == LocationPermission.deniedForever) {
    throw const LocationUnavailable(
      'Location access is blocked for ChopNow. Allow it in your phone settings, '
      'or type your address below.',
    );
  }

  final position = await Geolocator.getCurrentPosition(
    locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
  );
  final coords = [position.longitude, position.latitude];

  var address = '';
  try {
    final marks =
        await placemarkFromCoordinates(position.latitude, position.longitude);
    if (marks.isNotEmpty) {
      final pm = marks.first;
      address = [pm.street, pm.subLocality, pm.locality]
          .where((s) => s != null && s.trim().isNotEmpty)
          .join(', ');
    }
  } catch (e) {
    if (kDebugMode) debugPrint('Reverse geocoding failed');
  }
  return ShopFix(coordinates: coords, address: address);
}

Future<List<double>?> geocodeInRwanda(String address) async {
  try {
    final query = address.toLowerCase().contains('rwanda')
        ? address
        : '$address, Kigali, Rwanda';
    final found = await locationFromAddress(query);
    if (found.isNotEmpty) {
      final coords = [found.first.longitude, found.first.latitude];
      if (shopLocationProblem(coords) == null) return coords;
    }
  } catch (e) {
    if (kDebugMode) debugPrint('Geocoding failed for the shop address');
  }
  return null;
}

/// Vendor sign-up, step 2 of 2 (Stitch: "Vendor Account - Step 2 of 2").
///
/// Creates the owner's account and then the shop. If the account is created
/// but the shop is not (a network error, say), the account stays signed in and
/// pressing the button again only retries the shop, never the sign-up.
class VendorLocationScreen extends ConsumerStatefulWidget {
  const VendorLocationScreen({
    super.key,
    required this.draft,
    this.locate = locateWithGps,
    this.geocode = geocodeInRwanda,
  });

  final VendorDraft draft;
  final ShopLocator locate;
  final ShopGeocoder geocode;

  @override
  ConsumerState<VendorLocationScreen> createState() =>
      _VendorLocationScreenState();
}

class _VendorLocationScreenState extends ConsumerState<VendorLocationScreen> {
  final _address = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  List<double>? _coords;
  String? _coordsFor;

  bool _submitted = false;
  bool _busy = false;
  bool _locating = false;
  bool _accountCreated = false;
  String? _error;
  String? _locationNote;

  late final TapGestureRecognizer _termsTap = TapGestureRecognizer()
    ..onTap = () => AppLinks.open(AppLinks.termsOfService);

  @override
  void dispose() {
    _termsTap.dispose();
    _address.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  // ── Validation ──
  String? get _addressError =>
      _submitted && _address.text.trim().length < 3
          ? 'Please enter your shop address.'
          : null;
  String? get _emailError {
    if (!_submitted || _accountCreated) return null;
    if (_email.text.trim().isEmpty) return 'Please enter your business email.';
    if (!isValidEmail(_email.text)) {
      return 'Enter a valid email, like business@example.com.';
    }
    return null;
  }

  String? get _passwordError => _submitted && !_accountCreated
      ? PasswordRules.problem(_password.text)
      : null;
  String? get _confirmError =>
      _submitted && !_accountCreated && _confirm.text != _password.text
          ? 'The passwords do not match.'
          : null;

  bool get _formValid =>
      _address.text.trim().length >= 3 &&
      (_accountCreated ||
          (isValidEmail(_email.text) &&
              PasswordRules.isValid(_password.text) &&
              _confirm.text == _password.text));

  // ── Actions ──
  Future<void> _useCurrentLocation() async {
    if (_locating) return;
    HapticFeedback.selectionClick();
    setState(() {
      _locating = true;
      _locationNote = null;
    });
    try {
      final fix = await widget.locate();
      if (shopLocationProblem(fix.coordinates) != null) {
        throw LocationUnavailable(shopLocationProblem(fix.coordinates)!);
      }
      if (!mounted) return;
      setState(() {
        _coords = fix.coordinates;
        if (fix.address.isNotEmpty) _address.text = fix.address;
        _coordsFor = _address.text.trim();
        _locationNote = fix.address.isEmpty
            ? 'Location found. Add your street name so riders can find you.'
            : null;
      });
    } on LocationUnavailable catch (e) {
      if (mounted) setState(() => _locationNote = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _locationNote =
            'We could not get your location. Please type your address instead.');
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() {
      _submitted = true;
      _error = null;
    });
    if (!_formValid) return;
    HapticFeedback.mediumImpact();
    setState(() => _busy = true);

    final auth = ref.read(authProvider.notifier);
    try {
      // 1. The owner's account (skipped when a previous try already made it).
      if (ref.read(authProvider) is! AuthAuthenticated) {
        await auth.registerAsBusinessOwner(
          firstName: widget.draft.firstName,
          lastName: widget.draft.lastName.isEmpty
              ? widget.draft.firstName
              : widget.draft.lastName,
          email: _email.text.trim(),
          password: _password.text,
          phone: widget.draft.phone,
        );
      }
      final signedIn = ref.read(authProvider);
      if (signedIn is! AuthAuthenticated) {
        // register() left the reason in the auth state, shown below.
        return;
      }
      if (mounted) setState(() => _accountCreated = true);

      // The role is added right after sign-up; if that call failed, try again.
      if (!signedIn.user.roles.contains('business_owner')) {
        await auth.addBusinessOwnerRole();
      }

      // 2. Where the shop is: a point only when a real one was found.
      final coords = await pickShopLocation(
        current: _coords,
        currentFor: _coordsFor,
        typedAddress: _address.text,
        lookup: widget.geocode,
      );

      final data = {
        'name': widget.draft.businessName,
        'type': widget.draft.type,
        'contact': {
          'email': signedIn.user.email,
          'phone': widget.draft.phone,
        },
        'address': {
          'street': _address.text.trim(),
          'city': 'Kigali',
          if (coords != null)
            'location': {'type': 'Point', 'coordinates': coords},
        },
      };
      await ref.read(businessNotifierProvider.notifier).createBusiness(data);

      HapticFeedback.heavyImpact();
      if (!mounted) return;
      const next = '/business/dashboard';
      final user = (ref.read(authProvider) as AuthAuthenticated).user;
      if (user.isEmailVerified) {
        context.go(next);
      } else {
        context.go(
          '/auth/verify-email',
          extra: VerifyEmailArgs(email: user.email, next: next),
        );
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = _shopFailure(e.message));
    } catch (_) {
      if (mounted) {
        setState(() => _error = _shopFailure(
            'Something went wrong. Please check your connection and try again.'));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// After the account exists, a failure is about the shop; say so, so the
  /// person knows pressing the button again will not create a second account.
  String _shopFailure(String message) => _accountCreated
      ? 'Your account is ready, but we could not save your shop. $message '
          'Tap the button to try again.'
      : message;

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final authError = _submitted && auth is AuthError ? auth.message : null;
    final banner = _error ?? authError;
    final addressChip = _address.text.trim().isEmpty
        ? 'Set your shop address below'
        : _address.text.trim();

    const pillFill = CnColors.surfaceContainerHigh;
    const pillFocus = CnColors.surfaceContainerHighest;

    return CnFormPage(
      onBack: () => context.canPop() ? context.pop() : context.go('/auth/register'),
      topGap: 8,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'STEP 2 OF 2',
                style: CnText.labelSm.copyWith(
                  color: CnColors.onSurfaceVariant,
                  letterSpacing: 0.05 * 11,
                ),
              ),
              Text(
                'Final Step',
                style: CnText.labelSm.copyWith(color: CnColors.primary),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const CnStepBar(fraction: 1),
          const SizedBox(height: CnSpace.md),
          Text(
            'Where is your business',
            style: CnText.custom(
              size: 28,
              line: 33.6,
              weight: FontWeight.w800,
              color: CnColors.primary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Where customers and riders will collect surplus orders.',
            style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant),
          ),
          const SizedBox(height: CnSpace.lg),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  'Store Location in Kigali',
                  style: CnText.labelMd.copyWith(color: CnColors.onSurface),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Kigali, Rwanda',
                style: CnText.labelSm.copyWith(
                  color: CnColors.onSurfaceVariant,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ),
          const SizedBox(height: CnSpace.sm),
          _MapCard(address: addressChip, located: _coords != null),
          const SizedBox(height: CnSpace.sm),
          _LocateButton(loading: _locating, onTap: _useCurrentLocation),
          if (_locationNote != null) ...[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                _locationNote!,
                style: CnText.labelMd.copyWith(
                  color: CnColors.onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          CnTextField(
            label: 'Shop address',
            hideLabel: true,
            controller: _address,
            hint: 'e.g. KG 9 Ave, Nyarutarama',
            style: CnFieldStyle.pill,
            fill: pillFill,
            focusFill: pillFocus,
            horizontalPadding: 16,
            leadingIcon: Symbols.location_on,
            textInputAction: TextInputAction.next,
            capitalization: TextCapitalization.words,
            autofillHints: const [AutofillHints.fullStreetAddress],
            errorText: _addressError,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: CnSpace.lg),
          Text(
            'Your login details',
            style: CnText.titleSm.copyWith(color: CnColors.primary),
          ),
          const SizedBox(height: CnSpace.md),
          CnTextField(
            label: 'Business Email',
            controller: _email,
            hint: 'business@example.com',
            style: CnFieldStyle.pill,
            fill: pillFill,
            focusFill: pillFocus,
            horizontalPadding: 16,
            labelInset: 4,
            labelStyle: CnText.labelMd,
            leadingIcon: Symbols.mail,
            enabled: !_accountCreated,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email],
            errorText: _emailError,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: CnSpace.md),
          CnTextField(
            label: 'Password',
            controller: _password,
            hint: 'At least 8 characters',
            style: CnFieldStyle.pill,
            fill: pillFill,
            focusFill: pillFocus,
            horizontalPadding: 16,
            labelInset: 4,
            leadingIcon: Symbols.lock,
            password: true,
            enabled: !_accountCreated,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.newPassword],
            errorText: _passwordError,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: CnSpace.md),
          CnTextField(
            label: 'Confirm Password',
            controller: _confirm,
            hint: 'Re-enter password',
            style: CnFieldStyle.pill,
            fill: pillFill,
            focusFill: pillFocus,
            horizontalPadding: 16,
            labelInset: 4,
            leadingIcon: Symbols.verified_user,
            password: true,
            enabled: !_accountCreated,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.newPassword],
            errorText: _confirmError,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _submit(),
          ),
          if (banner != null) ...[
            const SizedBox(height: CnSpace.md),
            CnBanner.error(banner),
          ],
          const SizedBox(height: CnSpace.xl),
          CnButton.cta(
            label: _accountCreated ? 'Save my shop' : 'Create vendor account',
            trailing: Symbols.arrow_forward,
            shadow: CnShadow.md,
            textStyle: CnText.titleSm,
            loading: _busy,
            onPressed: _busy ? null : _submit,
          ),
          const SizedBox(height: CnSpace.sm),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text.rich(
              TextSpan(
                style: CnText.labelSm.copyWith(
                  color: CnColors.onSurfaceVariant,
                  fontWeight: FontWeight.w400,
                  height: 1.45,
                ),
                children: [
                  const TextSpan(
                    text: 'By signing up as a vendor you agree to the ChopNow ',
                  ),
                  TextSpan(
                    text: 'Merchant Terms',
                    recognizer: _termsTap,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: CnColors.primary,
                      decoration: TextDecoration.underline,
                      decorationColor: CnColors.secondary,
                    ),
                  ),
                  const TextSpan(text: '.'),
                ],
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}

class _LocateButton extends StatelessWidget {
  const _LocateButton({required this.loading, required this.onTap});

  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: !loading,
      label: 'Use my current location',
      excludeSemantics: true,
      onTap: loading ? null : onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: loading ? null : onTap,
        child: Container(
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: CnColors.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(CnRadius.full),
            boxShadow: CnShadow.sm,
          ),
          child: loading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    valueColor: AlwaysStoppedAnimation(CnColors.primary),
                  ),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Symbols.my_location,
                      size: 20,
                      color: CnColors.primary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Use my current location',
                      style: CnText.labelLg.copyWith(color: CnColors.primary),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// The map preview: a drawn street map with the shop pin and the address on a
/// chip. It is a picture of where the shop will appear, not a live map.
class _MapCard extends StatelessWidget {
  const _MapCard({required this.address, required this.located});

  final String address;
  final bool located;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: located
          ? 'Map preview. Your shop location is set to $address'
          : 'Map preview. Address: $address',
      excludeSemantics: true,
      child: Container(
        height: 140,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(CnRadius.lg),
          boxShadow: CnShadow.sm,
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            const CustomPaint(painter: _StreetMapPainter()),
            ColoredBox(color: CnColors.primary.withValues(alpha: 0.06)),
            Center(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: const BoxDecoration(
                        color: CnColors.primary,
                        shape: BoxShape.circle,
                        boxShadow: CnShadow.md,
                      ),
                      child: const Icon(
                        Symbols.storefront,
                        size: 22,
                        fill: 1,
                        color: CnColors.secondaryContainer,
                      ),
                    ),
                    Transform.translate(
                      offset: const Offset(0, -5),
                      child: Transform.rotate(
                        angle: 0.785398,
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: CnColors.primary,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 10,
              right: 10,
              bottom: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: CnColors.surface.withValues(alpha: 0.95),
                  borderRadius: BorderRadius.circular(CnRadius.full),
                  boxShadow: CnShadow.sm,
                ),
                child: Row(
                  children: [
                    const Icon(
                      Symbols.pin_drop,
                      size: 18,
                      fill: 1,
                      color: CnColors.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        address,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CnText.labelSm.copyWith(
                          color: CnColors.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (located)
                      const Icon(
                        Symbols.check_circle,
                        size: 16,
                        fill: 1,
                        color: CnColors.primaryContainer,
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StreetMapPainter extends CustomPainter {
  const _StreetMapPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFEFE9D8),
    );

    // A green block (park) and a pale block.
    final park = Paint()..color = CnColors.primaryFixed.withValues(alpha: 0.7);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(size.width * 0.06, size.height * 0.12,
            size.width * 0.26, size.height * 0.42),
        const Radius.circular(14),
      ),
      park,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(size.width * 0.68, size.height * 0.5,
            size.width * 0.26, size.height * 0.34),
        const Radius.circular(14),
      ),
      park,
    );

    final minor = Paint()
      ..color = Colors.white
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    final major = Paint()
      ..color = Colors.white
      ..strokeWidth = 11
      ..strokeCap = StrokeCap.round;

    // Streets.
    canvas.drawLine(Offset(0, size.height * 0.62),
        Offset(size.width, size.height * 0.34), major);
    canvas.drawLine(Offset(size.width * 0.38, 0),
        Offset(size.width * 0.5, size.height), major);
    canvas.drawLine(Offset(0, size.height * 0.2),
        Offset(size.width * 0.9, size.height * 0.05), minor);
    canvas.drawLine(Offset(size.width * 0.72, 0),
        Offset(size.width * 0.84, size.height), minor);
    canvas.drawLine(Offset(size.width * 0.1, size.height),
        Offset(size.width * 0.28, size.height * 0.5), minor);
    canvas.drawLine(Offset(0, size.height * 0.92),
        Offset(size.width, size.height * 0.8), minor);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
