import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import '../../core/models/user_model.dart';
import '../../core/providers/auth_provider.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_button.dart';
import '../../ui/widgets/cn_text_field.dart';
import '../../core/utils/delivery_spot.dart';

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
      appBar: AppBar(
        title: const Text('My Addresses',
            style: TextStyle(
                fontWeight: FontWeight.w800, color: CnColors.onSurface)),
        backgroundColor: CnColors.surfaceContainerLowest,
        foregroundColor: CnColors.onSurface,
        elevation: 0,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddressSheet(context),
        backgroundColor: CnColors.primaryContainer,
        icon: const Icon(Icons.add_location_alt_rounded, color: Colors.white),
        label: const Text('Add Address',
            style: TextStyle(
                color: CnColors.surfaceContainerLowest,
                fontWeight: FontWeight.w700)),
      ),
      body: addresses.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.location_on_outlined,
                        size: 48, color: CnColors.outline),
                    const SizedBox(height: 12),
                    Text('No addresses yet',
                        textAlign: TextAlign.center,
                        style: CnText.headlineMd
                            .copyWith(color: CnColors.primary)),
                    const SizedBox(height: 6),
                    Text('Add a delivery address to make checkout faster',
                        textAlign: TextAlign.center,
                        style: CnText.bodyMd
                            .copyWith(color: CnColors.onSurfaceVariant)),
                  ],
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: addresses.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (_, i) => _AddressCard(
                address: addresses[i],
                onEdit: () =>
                    _showAddressSheet(context, existing: addresses[i]),
                onDelete: () => _deleteAddress(addresses[i].id!),
              ),
            ),
    );
  }

  /// [longitude, latitude] for a typed address, or null when it cannot be
  /// found. It never guesses: a made-up spot would be priced and sent a rider.
  Future<List<double>?> _resolveCoordinates(String street, String city) async {
    try {
      final query = '$street, $city';
      final locations = await locationFromAddress(query);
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
      throw Exception('Location services are disabled.');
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

    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
    );

    final placemarks =
        await placemarkFromCoordinates(position.latitude, position.longitude);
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

  void _showAddressSheet(BuildContext context, {UserAddress? existing}) {
    final labelCtrl = TextEditingController(text: existing?.label ?? '');
    final streetCtrl = TextEditingController(text: existing?.street ?? '');
    final cityCtrl = TextEditingController(text: existing?.city ?? '');
    bool isLoading = false;
    String? error;
    // The exact point from "Autofill GPS", used while the street text is left
    // as filled in (typing a different address means looking it up again).
    List<double>? gpsCoords;
    String? gpsStreet;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
          builder: (ctx, ss) => Padding(
                padding: EdgeInsets.fromLTRB(
                    20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(existing == null ? 'Add Address' : 'Edit Address',
                            style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: CnColors.onSurface)),
                        TextButton.icon(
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
                                      error = e
                                          .toString()
                                          .replaceAll('Exception: ', '');
                                    });
                                  } finally {
                                    ss(() {
                                      isLoading = false;
                                    });
                                  }
                                },
                          icon: const Icon(Icons.my_location,
                              size: 16, color: CnColors.primaryContainer),
                          label: const Text('Autofill GPS',
                              style: TextStyle(
                                  color: CnColors.primaryContainer,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    CnTextField(
                        label: 'Label',
                        controller: labelCtrl,
                        hint: 'Home, Work, Other…',
                        style: CnFieldStyle.card,
                        height: 56),
                    const SizedBox(height: 12),
                    CnTextField(
                        label: 'Street Address',
                        controller: streetCtrl,
                        hint: 'KN 5 Rd, Nyarugenge',
                        style: CnFieldStyle.card,
                        height: 56),
                    const SizedBox(height: 12),
                    CnTextField(
                        label: 'City',
                        controller: cityCtrl,
                        hint: 'Kigali',
                        style: CnFieldStyle.card,
                        height: 56),
                    if (error != null) ...[
                      const SizedBox(height: 8),
                      Text(error!,
                          style: const TextStyle(
                              color: CnColors.error, fontSize: 13)),
                    ],
                    const SizedBox(height: 20),
                    CnButton.cta(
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
                                // Keep the spot already on file when only the
                                // label changed; use the GPS point when the
                                // street is as filled in; otherwise look it up.
                                final unchanged = existing != null &&
                                    streetVal == existing.street &&
                                    cityVal == (existing.city ?? 'Kigali') &&
                                    deliverySpotProblem(existing.coordinates) ==
                                        null;
                                final coords = unchanged
                                    ? existing.coordinates
                                    : (gpsCoords != null &&
                                            streetVal == gpsStreet)
                                        ? gpsCoords
                                        : await _resolveCoordinates(
                                            streetVal, cityVal);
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
                                  error = e
                                      .toString()
                                      .replaceAll('Exception: ', '');
                                  isLoading = false;
                                });
                              }
                            },
                    ),
                  ],
                ),
              )),
    );
  }

  Future<void> _deleteAddress(String id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('DELETE ADDRESS'),
        content: const Text('Remove this address?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete',
                  style: TextStyle(color: CnColors.error))),
        ],
      ),
    );
    if (confirmed == true) {
      try {
        await ref.read(authProvider.notifier).deleteAddress(id);
        HapticFeedback.lightImpact();
      } catch (_) {}
    }
  }
}

class _AddressCard extends StatelessWidget {
  final UserAddress address;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  const _AddressCard(
      {required this.address, required this.onEdit, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: CnColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: address.isDefault
                ? CnColors.primaryContainer
                : CnColors.outlineVariant,
            width: address.isDefault ? 1.5 : 1),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
                color: CnColors.primaryFixed,
                borderRadius: BorderRadius.circular(8)),
            child: const Icon(Icons.location_on_rounded,
                color: CnColors.primaryContainer, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
              child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Text(address.label,
                    style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: CnColors.onSurface)),
                if (address.isDefault) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                        color: CnColors.primaryFixed,
                        borderRadius: BorderRadius.circular(100)),
                    child: const Text('Default',
                        style: TextStyle(
                            fontSize: 10,
                            color: CnColors.primaryContainer,
                            fontWeight: FontWeight.w700)),
                  ),
                ],
              ]),
              const SizedBox(height: 2),
              Text(
                  address.street +
                      (address.city != null ? ', ${address.city}' : ''),
                  style: const TextStyle(
                      fontSize: 13, color: CnColors.onSurfaceVariant)),
              if (deliverySpotProblem(address.coordinates) != null)
                const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: Text(
                      'Not located on the map - tap edit and use the GPS button, or add more detail.',
                      style: TextStyle(fontSize: 12, color: CnColors.error)),
                ),
            ],
          )),
          IconButton(
              icon: const Icon(Icons.edit_outlined,
                  color: CnColors.primaryContainer, size: 20),
              onPressed: onEdit),
          IconButton(
              icon: const Icon(Icons.delete_outline_rounded,
                  color: CnColors.error, size: 20),
              onPressed: onDelete),
        ],
      ),
    );
  }
}
