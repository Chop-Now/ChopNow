import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geocoding/geocoding.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/api/api_exception.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/providers/business_provider.dart';
import '../../core/utils/delivery_spot.dart';
import '../../core/utils/password_rules.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_banner.dart';
import '../../ui/widgets/cn_button.dart';
import '../../ui/widgets/cn_form_page.dart';
import '../../ui/widgets/cn_text_field.dart';
import '../../ui/widgets/shop_location_map.dart';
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

  /// The person put the pin there themselves, so typing the street afterwards must not move it.
  bool _pinPlaced = false;

  bool _submitted = false;
  bool _busy = false;
  bool _locating = false;
  bool _accountCreated = false;
  String? _error;
  String? _locationNote;

  late final TapGestureRecognizer _termsTap = TapGestureRecognizer()
    ..onTap = () => context.push('/legal/terms');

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
  String? get _addressError => _submitted && _address.text.trim().length < 3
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
        _pinPlaced = false;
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

  /// The person tapped the map: the pin moves there, if that is a real place in Rwanda.
  void _pickOnMap(LatLng at) {
    final coords = [at.longitude, at.latitude];
    final issue = shopLocationProblem(coords);
    HapticFeedback.selectionClick();
    setState(() {
      if (issue != null) {
        _locationNote = issue;
        return;
      }
      _coords = coords;
      _pinPlaced = true;
      _coordsFor = _address.text.trim();
      _locationNote = _address.text.trim().length < 3
          ? 'Pin set. Add your street name so riders can find you.'
          : null;
    });
  }

  /// A typed address puts the pin on the map, so the vendor can check it.
  Future<void> _showTypedAddress() async {
    final text = _address.text.trim();
    if (text.length < 3 || (_coords != null && _coordsFor == text)) return;
    final found = await widget.geocode(text);
    if (!mounted || found == null || _address.text.trim() != text) return;
    if (shopLocationProblem(found) != null) return;
    setState(() {
      _coords = found;
      _pinPlaced = false;
      _coordsFor = text;
    });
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
      final coords = _pinPlaced && _coords != null
          ? _coords
          : await pickShopLocation(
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

    return CnFormPage(
      onBack: () =>
          context.canPop() ? context.pop() : context.go('/auth/register'),
      eyebrow: 'Step 2 of 2 · Final step',
      step: 2,
      stepCount: 2,
      headline: 'Where you are.',
      headlineSize: 42,
      topGap: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ShopLocationMap(
            point: _coords == null ? null : LatLng(_coords![1], _coords![0]),
            addressLabel: addressChip,
            onPick: _pickOnMap,
          ),
          const SizedBox(height: 12),
          _LocateButton(loading: _locating, onTap: _useCurrentLocation),
          const SizedBox(height: 22),
          CnTextField(
            label: 'Shop address',
            controller: _address,
            hint: 'KG 9 Ave, Nyarutarama',
            textInputAction: TextInputAction.next,
            capitalization: TextCapitalization.words,
            autofillHints: const [AutofillHints.fullStreetAddress],
            errorText: _addressError,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _showTypedAddress(),
          ),
          if (_locationNote != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              decoration: BoxDecoration(
                color: CnColors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(CnRadius.md),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Symbols.location_on,
                    size: 20,
                    weight: 500,
                    color: CnColors.primaryContainer,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _locationNote!,
                      style: CnText.bodyMd
                          .copyWith(color: CnColors.primaryContainer),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 22),
          CnTextField(
            label: 'Business email',
            controller: _email,
            hint: 'shop@example.com',
            enabled: !_accountCreated,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email],
            errorText: _emailError,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 22),
          CnTextField(
            label: 'Password',
            controller: _password,
            hint: 'Min. 8 characters',
            password: true,
            enabled: !_accountCreated,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.newPassword],
            errorText: _passwordError,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 22),
          CnTextField(
            label: 'Confirm password',
            controller: _confirm,
            hint: 'Type it again',
            password: true,
            enabled: !_accountCreated,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.newPassword],
            errorText: _confirmError,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _submit(),
          ),
          if (banner != null) ...[
            const SizedBox(height: 16),
            CnBanner.error(banner),
          ],
          const SizedBox(height: 16),
          CnButton.cta(
            label: _accountCreated ? 'Save my shop' : 'Create vendor account',
            trailing: Symbols.arrow_forward,
            loading: _busy,
            onPressed: _busy ? null : _submit,
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text.rich(
              TextSpan(
                style: CnText.bodyMd.copyWith(
                  color: CnColors.onSurfaceVariant,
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
                      fontWeight: FontWeight.w600,
                      color: CnColors.primary,
                      decoration: TextDecoration.underline,
                    ),
                  ),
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
          height: 54,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: CnColors.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(CnRadius.base),
            border: Border.all(color: CnColors.primaryContainer, width: 1.5),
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
              : Text(
                  'Use my current location',
                  style: CnText.labelLg.copyWith(
                    color: CnColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
        ),
      ),
    );
  }
}
