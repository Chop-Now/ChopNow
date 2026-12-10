import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/models/user_model.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/utils/delivery_spot.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_button.dart';
import '../../ui/widgets/cn_sheet.dart';
import '../../ui/widgets/cn_text_field.dart';
import '../../ui/widgets/cn_top_bar.dart';

/// My addresses (design H3): saved delivery addresses with Edit and Delete,
/// and "Add Address" opening the S09 sheet.
class AddressesScreen extends ConsumerStatefulWidget {
  const AddressesScreen({super.key});

  @override
  ConsumerState<AddressesScreen> createState() => _AddressesScreenState();
}

class _AddressesScreenState extends ConsumerState<AddressesScreen> {
  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final addresses = user?.addresses ?? [];

    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          CnTopBar(
            caption: 'My addresses',
            onBack: () =>
                context.canPop() ? context.pop() : context.go('/profile'),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                  CnSpace.margin - 4, 18, CnSpace.margin - 4, CnSpace.xl),
              children: [
                Semantics(
                  header: true,
                  child: Text('MY ADDRESSES',
                      style: CnText.antonCustom(
                          size: 50,
                          line: 52,
                          color: CnColors.primaryContainer)),
                ),
                const SizedBox(height: 16),
                for (final a in addresses) ...[
                  _AddressCard(
                    address: a,
                    onEdit: () => showAddressSheet(context, ref, existing: a),
                    onDelete: () => _deleteAddress(a),
                    onMakeDefault:
                        a.isDefault || a.id == null ? null : () => _makeDefault(a),
                  ),
                  const SizedBox(height: 12),
                ],
                CnButton.dark(
                  label: 'Add Address',
                  onPressed: () => showAddressSheet(context, ref),
                ),
                if (addresses.isEmpty) ...[
                  const SizedBox(height: 16),
                  const _EmptyAddresses(),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }


  Future<void> _makeDefault(UserAddress a) async {
    try {
      await ref
          .read(authProvider.notifier)
          .updateAddress(a.id!, {'isDefault': true});
      HapticFeedback.selectionClick();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(e.toString().replaceAll('Exception: ', ''))));
    }
  }

  Future<void> _deleteAddress(UserAddress a) async {
    final confirmed = await showCnConfirm(
      context,
      title: 'Remove this address?',
      message:
          '${a.street}${a.city != null ? ', ${a.city}' : ''} will be removed from your saved addresses.',
      cancelLabel: 'Cancel',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (confirmed) {
      try {
        await ref.read(authProvider.notifier).deleteAddress(a.id!);
        HapticFeedback.lightImpact();
      } catch (_) {}
    }
  }
}

class _AddressCard extends StatelessWidget {
  final UserAddress address;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback? onMakeDefault;
  const _AddressCard(
      {required this.address,
      required this.onEdit,
      required this.onDelete,
      this.onMakeDefault});

  @override
  Widget build(BuildContext context) {
    final unlocated = deliverySpotProblem(address.coordinates) != null;
    Widget link(String label, Color color, VoidCallback onTap) => Semantics(
          button: true,
          label: '$label ${address.label}',
          excludeSemantics: true,
          onTap: onTap,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
              child: Align(
                alignment: Alignment.centerLeft,
                widthFactor: 1,
                child: Text(label,
                    style: CnText.bodySemibold.copyWith(
                      color: color,
                      decoration: TextDecoration.underline,
                    )),
              ),
            ),
          ),
        );

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(CnRadius.xl),
        border: Border.all(color: CnColors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: const BoxDecoration(
                  color: CnColors.surfaceContainerLow,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Symbols.location_on,
                    size: 28, color: CnColors.primaryContainer),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(address.label,
                              style: CnText.headlineMd
                                  .copyWith(color: CnColors.primaryContainer)),
                        ),
                        if (address.isDefault)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 6),
                            decoration: BoxDecoration(
                              color: CnColors.secondaryContainer,
                              borderRadius:
                                  BorderRadius.circular(CnRadius.full),
                            ),
                            child: Text('Default',
                                style: CnText.labelMd.copyWith(
                                    color: CnColors.primaryContainer,
                                    fontWeight: FontWeight.w700)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      address.street +
                          (address.city != null ? ', ${address.city}' : ''),
                      style: CnText.bodyLg
                          .copyWith(color: CnColors.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(left: 2),
            child: Wrap(
              spacing: 22,
              children: [
                link('Edit', CnColors.primaryContainer, onEdit),
                if (onMakeDefault != null)
                  link('Set as default', CnColors.primaryContainer,
                      onMakeDefault!),
                link('Delete', CnColors.tertiaryContainer, onDelete),
              ],
            ),
          ),
          if (unlocated) ...[
            const SizedBox(height: 4),
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFDEADE),
                borderRadius: BorderRadius.circular(CnRadius.base),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Symbols.location_on,
                      size: 22, color: CnColors.tertiaryContainer),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Not located on the map. Tap edit and use the GPS button, or add more detail.',
                      style: CnText.bodyMd
                          .copyWith(color: CnColors.tertiaryContainer),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _EmptyAddresses extends StatelessWidget {
  const _EmptyAddresses();

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(22, 28, 22, 28),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(CnRadius.xl),
          border: Border.all(color: CnColors.hairline),
        ),
        child: Column(
          children: [
            Container(
              width: 104,
              height: 104,
              decoration: const BoxDecoration(
                color: CnColors.surfaceContainerLow,
                shape: BoxShape.circle,
              ),
              child: const Icon(Symbols.location_on,
                  size: 52, fill: 1, color: CnColors.primaryContainer),
            ),
            const SizedBox(height: 18),
            Semantics(
              header: true,
              child: Text('NO ADDRESSES YET',
                  textAlign: TextAlign.center,
                  style: CnText.antonCustom(
                      size: 32, line: 34, color: CnColors.primaryContainer)),
            ),
            const SizedBox(height: 8),
            Text('Add a delivery address to make checkout faster',
                textAlign: TextAlign.center,
                style:
                    CnText.bodyLg.copyWith(color: CnColors.onSurfaceVariant)),
          ],
        ),
      );
}

// ── Shared add / edit sheet ───────────────────────────────────────────────────
/// [longitude, latitude] for a typed address, or null when it cannot be
/// found. It never guesses: a made-up spot would be priced and sent a rider.
Future<List<double>?> _resolveAddressCoordinates(String street, String city) async {
  try {
    final query = '$street, $city';
    final locations =
        await locationFromAddress(query).timeout(const Duration(seconds: 12));
    if (locations.isNotEmpty) {
      return [locations.first.longitude, locations.first.latitude];
    }
  } catch (e) {
    if (kDebugMode) debugPrint('Geocoding failed for a saved address');
  }
  return null;
}

Future<List<double>> _fillWithCurrentLocation(
  TextEditingController streetCtrl,
  TextEditingController cityCtrl,
  void Function(void Function()) ss,
) async {
  bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
  if (!serviceEnabled) {
    throw Exception(
        'Location services are off. Turn them on or type the street.');
  }

  LocationPermission permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied) {
      throw Exception('Location permission denied.');
    }
  }

  if (permission == LocationPermission.deniedForever) {
    throw Exception('Location permissions are permanently denied.');
  }

  final Position position;
  try {
    position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 20),
      ),
    );
  } on TimeoutException {
    throw Exception(
        'We could not get your location. Try again, or type the street.');
  }

  // Turning a point into a street name needs the phone's address service,
  // which can be slow or missing. Never leave the sheet spinning for it.
  List<Placemark> placemarks = const [];
  try {
    placemarks = await placemarkFromCoordinates(
            position.latitude, position.longitude)
        .timeout(const Duration(seconds: 8));
  } catch (_) {
    placemarks = const [];
  }
  if (placemarks.isNotEmpty) {
    final pm = placemarks.first;
    final street = [pm.street, pm.subLocality, pm.locality]
        .where((s) => s != null && s.isNotEmpty)
        .join(', ');
    final city = pm.subAdministrativeArea ??
        pm.administrativeArea ??
        pm.locality ??
        'Kigali';
    ss(() {
      streetCtrl.text = street.isEmpty ? 'Unnamed Street' : street;
      cityCtrl.text = city.isEmpty ? 'Kigali' : city;
    });
  } else {
    ss(() {
      streetCtrl.text =
          'Location near Lat: ${position.latitude.toStringAsFixed(4)}';
      cityCtrl.text = 'Kigali';
    });
  }
  return [position.longitude, position.latitude];
}

/// The add / edit address sheet, shared by My addresses and the cart.
Future<void> showAddressSheet(BuildContext context, WidgetRef ref,
    {UserAddress? existing}) {
  final labelCtrl = TextEditingController(text: existing?.label ?? '');
  final streetCtrl = TextEditingController(text: existing?.street ?? '');
  final cityCtrl = TextEditingController(text: existing?.city ?? '');
  bool isLoading = false;
  String? error;
  // The exact point from "Autofill GPS", used while the street text is left
  // as filled in (typing a different address means looking it up again).
  List<double>? gpsCoords;
  String? gpsStreet;

  return showCnSheet<void>(
    context,
    title: existing == null ? 'Add address' : 'Edit address',
    builder: (_) => StatefulBuilder(
      builder: (ctx, ss) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CnButton.outlined(
            label: 'Autofill GPS',
            leading: Symbols.my_location,
            onPressed: isLoading
                ? null
                : () async {
                    ss(() {
                      isLoading = true;
                      error = null;
                    });
                    try {
                      gpsCoords = await _fillWithCurrentLocation(
                          streetCtrl, cityCtrl, ss);
                      gpsStreet = streetCtrl.text;
                      HapticFeedback.selectionClick();
                    } catch (e) {
                      ss(() {
                        error = e.toString().replaceAll('Exception: ', '');
                      });
                    } finally {
                      ss(() {
                        isLoading = false;
                      });
                    }
                  },
          ),
          const SizedBox(height: 16),
          CnTextField(
            label: 'Label',
            controller: labelCtrl,
            hint: 'Home, Work, Other…',
            style: CnFieldStyle.card,
            height: 56,
          ),
          const SizedBox(height: 12),
          CnTextField(
            label: 'Street Address',
            controller: streetCtrl,
            hint: 'KN 5 Rd, Nyarugenge',
            style: CnFieldStyle.card,
            height: 56,
          ),
          const SizedBox(height: 12),
          CnTextField(
            label: 'City',
            controller: cityCtrl,
            hint: 'Kigali',
            style: CnFieldStyle.card,
            height: 56,
          ),
          if (error != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: CnColors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(CnRadius.base),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Symbols.location_on,
                      size: 22, color: CnColors.primaryContainer),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(error!,
                        style: CnText.bodyMd
                            .copyWith(color: CnColors.primaryContainer)),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 18),
          CnButton.dark(
            label: existing == null ? 'Add Address' : 'Save Changes',
            loading: isLoading,
            onPressed: isLoading
                ? null
                : () async {
                    if (streetCtrl.text.trim().isEmpty) {
                      ss(() {
                        error = 'Street address is required';
                      });
                      return;
                    }
                    ss(() {
                      isLoading = true;
                      error = null;
                    });
                    try {
                      final streetVal = streetCtrl.text.trim();
                      final cityVal = cityCtrl.text.trim().isEmpty
                          ? 'Kigali'
                          : cityCtrl.text.trim();
                      // Keep the spot already on file when only the label
                      // changed; use the GPS point when the street is as
                      // filled in; otherwise look it up.
                      final unchanged = existing != null &&
                          streetVal == existing.street &&
                          cityVal == (existing.city ?? 'Kigali') &&
                          deliverySpotProblem(existing.coordinates) == null;
                      final coords = unchanged
                          ? existing.coordinates
                          : (gpsCoords != null && streetVal == gpsStreet)
                              ? gpsCoords
                              : await _resolveAddressCoordinates(streetVal, cityVal);
                      final spotIssue = coords == null
                          ? 'We could not find that address on the map. Tap "Autofill GPS" while you are there, or add more detail (street and area).'
                          : deliverySpotProblem(coords);
                      if (spotIssue != null) {
                        ss(() {
                          error = spotIssue;
                          isLoading = false;
                        });
                        return;
                      }
                      final data = {
                        'label': labelCtrl.text.trim().isEmpty
                            ? 'Home'
                            : labelCtrl.text.trim(),
                        'street': streetVal,
                        'city': cityVal,
                        'coordinates': coords,
                      };
                      if (existing == null) {
                        await ref
                            .read(authProvider.notifier)
                            .addAddress(data);
                      } else {
                        await ref
                            .read(authProvider.notifier)
                            .updateAddress(existing.id!, data);
                      }
                      HapticFeedback.heavyImpact();
                      if (ctx.mounted) Navigator.pop(ctx);
                    } catch (e) {
                      ss(() {
                        error = e.toString().replaceAll('Exception: ', '');
                        isLoading = false;
                      });
                    }
                  },
          ),
        ],
      ),
    ),
  );
}
