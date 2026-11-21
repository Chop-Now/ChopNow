import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import '../../core/api/api_client.dart';
import '../../core/api/api_endpoints.dart';
import '../../core/api/api_exception.dart';
import '../../core/models/order_model.dart';
import '../../core/models/user_model.dart';
import '../../core/providers/cart_provider.dart';
import '../../core/providers/orders_provider.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/delivery_spot.dart';
import 'mobile_money_payment_sheet.dart';
import '../../shared/widgets/buttons/cn_buttons.dart';
import '../../shared/widgets/inputs/cn_text_field.dart';
import '../../shared/animations/scale_tap.dart';

class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key});

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  String _paymentMethod = 'momo';

  // Server-computed prices for the whole cart, one entry per vendor. The
  // server is the only source of truth for fees, tax and totals.
  Map<String, dynamic>? _quote;
  String? _quoteError;
  bool _quoteLoading = false;
  String? _quotedFor;
  final _recipientPhoneCtrl = TextEditingController();
  bool _phonePrefilled = false;

  UserAddress? _selectedAddress() => ref
      .read(currentUserProvider)
      ?.addresses
      .where((a) => a.id == _selectedAddressId)
      .firstOrNull;

  /// A delivery is priced by the courier for the exact spot, so a different
  /// spot is a different quote.
  String _spotKey() {
    if (_deliveryType != 'delivery') return '';
    final c = _selectedAddress()?.coordinates;
    return deliverySpotFrom(c) == null ? 'nospot' : '${c![0]},${c[1]}';
  }

  String _signature(List<CartItem> items) =>
      '$_deliveryType|${_spotKey()}|${items.map((i) => '${i.listing.id}x${i.quantity}').join(',')}';

  /// What the server expects for the delivery, or null when there is no real
  /// map spot yet (never a guessed one).
  Map<String, dynamic>? _deliveryDetails({required bool withPhone}) {
    final addr = _selectedAddress();
    if (addr == null) return null;
    final user = ref.read(currentUserProvider);
    final name = '${user?.firstName ?? ''} ${user?.lastName ?? ''}'.trim();
    return buildDeliveryDetails(
      addressText: '${addr.street}, ${addr.city ?? 'Kigali'}',
      coordinates: addr.coordinates,
      recipientPhone: withPhone ? _recipientPhoneCtrl.text : null,
      recipientName: name,
    );
  }

  String _errorText(Object e) => e is DioException
      ? ApiException.fromDioError(e).message
      : e.toString().replaceAll('Exception: ', '');

  // The courier can take up to ~10 s per shop to price a delivery, so a delivery
  // quote or checkout is given far longer than the app's usual 30 s.
  static const _courierTimeout = Duration(seconds: 90);

  @override
  void dispose() {
    _recipientPhoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _refreshQuote(List<CartItem> items) async {
    final signature = _signature(items);
    setState(() => _quoteLoading = true);
    try {
      final details =
          _deliveryType == 'delivery' ? _deliveryDetails(withPhone: false) : null;
      final response = await ApiClient.instance.post(
        AppEndpoints.ordersQuote,
        data: {
          'items': items
              .map((i) => {'listing': i.listing.id, 'quantity': i.quantity})
              .toList(),
          'fulfillmentType': _deliveryType,
          if (details != null) 'deliveryDetails': details,
        },
        options: _deliveryType == 'delivery'
            ? Options(receiveTimeout: _courierTimeout)
            : null,
      );
      if (!mounted || signature != _quotedFor) return;
      setState(() {
        _quote = Map<String, dynamic>.from(response.data as Map);
        _quoteError = null;
      });
    } catch (e) {
      if (!mounted || signature != _quotedFor) return;
      setState(() {
        _quote = null;
        _quoteError = _errorText(e);
      });
    } finally {
      if (mounted && signature == _quotedFor) setState(() => _quoteLoading = false);
    }
  }
  String _deliveryType = 'pickup';
  bool _isLoading = false;
  String? _error;
  String? _selectedAddressId;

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
      if (kDebugMode) debugPrint('Geocoding failed for $street, $city: $e');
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

  void _showAddAddressBottomSheet(BuildContext context) {
    final labelCtrl = TextEditingController();
    final streetCtrl = TextEditingController();
    final cityCtrl = TextEditingController();
    bool isAdding = false;
    String? addError;
    // The exact point from "Autofill GPS", used as long as the street text is
    // left as filled in (typing a different address means looking it up again).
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
                        const Text('Add Address',
                            style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary)),
                        TextButton.icon(
                          onPressed: isAdding
                              ? null
                              : () async {
                                  ss(() {
                                    isAdding = true;
                                    addError = null;
                                  });
                                  try {
                                    gpsCoords = await _fillWithCurrentLocation(
                                        streetCtrl, cityCtrl, ss);
                                    gpsStreet = streetCtrl.text;
                                    HapticFeedback.selectionClick();
                                  } catch (e) {
                                    ss(() {
                                      final str = e.toString().toLowerCase();
                                      if (str.contains('permissiondenied') || str.contains('permission denied')) {
                                        addError = 'Location permission denied. Please allow location access to autofill.';
                                      } else if (str.contains('permanently denied')) {
                                        addError = 'Location permissions are permanently denied. Please enable them in app settings.';
                                      } else if (str.contains('disabled') || str.contains('services are disabled')) {
                                        addError = 'Location services (GPS) are disabled. Please enable them in settings.';
                                      } else if (str.contains('timeout')) {
                                        addError = 'Location request timed out. Please try again.';
                                      } else {
                                        addError = e.toString().replaceAll('Exception: ', '');
                                      }
                                    });
                                  } finally {
                                    ss(() {
                                      isAdding = false;
                                    });
                                  }
                                },
                          icon: const Icon(Icons.my_location,
                              size: 16, color: AppColors.primary),
                          label: const Text('Autofill GPS',
                              style: TextStyle(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    CnTextField(
                        label: 'Label',
                        controller: labelCtrl,
                        hint: 'Home, Work, Other…'),
                    const SizedBox(height: 12),
                    CnTextField(
                        label: 'Street Address',
                        controller: streetCtrl,
                        hint: 'KN 5 Rd, Nyarugenge'),
                    const SizedBox(height: 12),
                    CnTextField(
                        label: 'City', controller: cityCtrl, hint: 'Kigali'),
                    if (addError != null) ...[
                      const SizedBox(height: 8),
                      Text(addError!,
                          style: const TextStyle(
                              color: AppColors.error, fontSize: 13)),
                    ],
                    const SizedBox(height: 20),
                    CnPrimaryButton(
                      label: 'Add Address',
                      isLoading: isAdding,
                      onTap: isAdding
                          ? null
                          : () async {
                              if (streetCtrl.text.trim().isEmpty) {
                                ss(() {
                                  addError = 'Street address is required';
                                });
                                return;
                              }
                              ss(() {
                                isAdding = true;
                                addError = null;
                              });
                              try {
                                final streetVal = streetCtrl.text.trim();
                                final cityVal = cityCtrl.text.trim().isEmpty
                                    ? 'Kigali'
                                    : cityCtrl.text.trim();
                                final coords = (gpsCoords != null &&
                                        streetVal == gpsStreet)
                                    ? gpsCoords
                                    : await _resolveCoordinates(
                                        streetVal, cityVal);
                                final spotIssue = coords == null
                                    ? 'We could not find that address on the map. Tap "Autofill GPS" while you are there, or add more detail (street and area).'
                                    : deliverySpotProblem(coords);
                                if (spotIssue != null) {
                                  ss(() {
                                    addError = spotIssue;
                                    isAdding = false;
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
                                await ref
                                    .read(authProvider.notifier)
                                    .addAddress(data);
                                HapticFeedback.heavyImpact();

                                // Auto-select the newly added address
                                final updatedUser =
                                    ref.read(currentUserProvider);
                                final newAddr = updatedUser?.addresses.last;
                                if (newAddr != null) {
                                  setState(() {
                                    _selectedAddressId = newAddr.id;
                                  });
                                }

                                if (ctx.mounted) Navigator.pop(ctx);
                              } catch (e) {
                                ss(() {
                                  addError = e
                                      .toString()
                                      .replaceAll('Exception: ', '');
                                  isAdding = false;
                                });
                              }
                            },
                    ),
                  ],
                ),
              )),
    );
  }

  static const _methods = [
    {
      'key': 'momo',
      'label': 'MTN Mobile Money',
      'icon': Icons.phone_android_rounded,
      'color': 0xFFFFCC00
    },
    {
      'key': 'airtel',
      'label': 'Airtel Money',
      'icon': Icons.phonelink_ring_rounded,
      'color': 0xFFFF0000
    },
    // {
    //   'key': 'card',
    //   'label': 'Visa / Mastercard',
    //   'icon': Icons.credit_card_rounded,
    //   'color': 0xFF1A56DB
    // },
    {
      'key': 'cash',
      'label': 'Cash on Pickup',
      'icon': Icons.payments_rounded,
      'color': 0xFF22C55E
    },
  ];

  @override
  Widget build(BuildContext context) {
    final cartItems = ref.watch(cartProvider);
    final signature = _signature(cartItems);
    if (cartItems.isNotEmpty && signature != _quotedFor) {
      _quotedFor = signature;
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _refreshQuote(cartItems));
    }
    final totals = (_quote?['totals'] as Map?)?.cast<String, dynamic>();
    final quoteTotal = (totals?['total'] as num?)?.toDouble();
    final vendors = (_quote?['vendors'] as List?) ?? const [];
    final options = (_quote?['options'] as Map?)?.cast<String, dynamic>();
    final cashEnabled = options?['cashPaymentsEnabled'] == true;
    final deliveryFeePerVendor =
        (options?['deliveryFeePerVendor'] as num?)?.toDouble();
    final methods =
        _methods.where((m) => m['key'] != 'cash' || cashEnabled).toList();
    if (!cashEnabled && _paymentMethod == 'cash') _paymentMethod = 'momo';

    final user = ref.watch(currentUserProvider);
    final addresses = user?.addresses ?? [];
    if (_selectedAddressId == null && addresses.isNotEmpty) {
      final defAddr = addresses.firstWhere((a) => a.isDefault,
          orElse: () => addresses.first);
      _selectedAddressId = defAddr.id;
    }
    // The rider calls this number: start from the profile one so most people
    // never have to type it.
    if (!_phonePrefilled && (user?.phone ?? '').trim().isNotEmpty) {
      _phonePrefilled = true;
      _recipientPhoneCtrl.text = user!.phone!.trim();
    }

    final selectedAddr = _selectedAddress();
    final courierPriced = options?['courierDelivery'] == true;
    final needsLocation = options?['deliveryNeedsLocation'] == true;
    final phoneProblem = recipientPhoneProblem(_recipientPhoneCtrl.text);
    final deliveryReady = _deliveryType != 'delivery' ||
        (selectedAddr != null &&
            deliverySpotProblem(selectedAddr.coordinates) == null &&
            phoneProblem == null &&
            !needsLocation);
    final canPlace = !_isLoading &&
        !_quoteLoading &&
        _quote != null &&
        _quoteError == null &&
        deliveryReady;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Checkout',
            style: TextStyle(
                fontWeight: FontWeight.w900,
                color: AppColors.textPrimary,
                fontSize: 20)),
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.border),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Order Summary ──
            _SectionCard(
              title: 'Order Summary',
              icon: Icons.shopping_bag_outlined,
              child: _QuoteSummary(
                vendors: vendors,
                totals: totals,
                options: options,
                loading: _quoteLoading || (_quote == null && _quoteError == null),
                error: _quoteError,
                courierPricing: _deliveryType == 'delivery' && selectedAddr != null,
                onRetry: () => _refreshQuote(cartItems),
              ),
            ),
            const SizedBox(height: 14),

            // ── Delivery Type ──
            _SectionCard(
              title: 'Delivery Type',
              icon: Icons.local_shipping_outlined,
              child: Column(
                children: [
                  _DeliveryOption(
                    icon: Icons.shopping_bag_outlined,
                    label: 'Self-Pickup',
                    subtitle: 'Pick up from the restaurant — Free!',
                    value: 'pickup',
                    groupValue: _deliveryType,
                    onChanged: (v) {
                      setState(() => _deliveryType = v!);
                      HapticFeedback.selectionClick();
                    },
                  ),
                  const SizedBox(height: 8),
                  _DeliveryOption(
                    icon: Icons.delivery_dining_rounded,
                    label: 'Delivery',
                    subtitle: courierPriced
                        ? 'Delivered to your door by our courier — priced for your address'
                        : deliveryFeePerVendor == null
                            ? 'Delivered to your door'
                            : 'Delivered to your door — +RWF ${deliveryFeePerVendor.toStringAsFixed(0)}${vendors.length > 1 ? ' per vendor' : ''}',
                    value: 'delivery',
                    groupValue: _deliveryType,
                    onChanged: (v) {
                      setState(() => _deliveryType = v!);
                      HapticFeedback.selectionClick();
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            if (_deliveryType == 'delivery') ...[
              _SectionCard(
                title: 'Delivery Address',
                icon: Icons.pin_drop_outlined,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (addresses.isEmpty) ...[
                      const Text(
                        'No addresses saved yet. Please add a delivery address.',
                        style: TextStyle(
                            fontSize: 13, color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 12),
                      CnPrimaryButton(
                        label: 'Add Address',
                        onTap: () => _showAddAddressBottomSheet(context),
                      ),
                    ] else ...[
                      ...addresses.map((addr) {
                        final isSel = _selectedAddressId == addr.id;
                        return GestureDetector(
                          onTap: () {
                            setState(() {
                              _selectedAddressId = addr.id;
                            });
                            HapticFeedback.selectionClick();
                          },
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: isSel
                                  ? AppColors.primarySurface
                                  : AppColors.background,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isSel
                                    ? AppColors.primary
                                    : AppColors.border,
                                width: isSel ? 1.5 : 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.location_on_rounded,
                                  color: isSel
                                      ? AppColors.primary
                                      : AppColors.textSecondary,
                                  size: 20,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        addr.label,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                          color: isSel
                                              ? AppColors.primary
                                              : AppColors.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        addr.street +
                                            (addr.city != null
                                                ? ', ${addr.city}'
                                                : ''),
                                        style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.textSecondary),
                                      ),
                                      if (deliverySpotProblem(addr.coordinates) !=
                                          null)
                                        Padding(
                                          padding:
                                              const EdgeInsets.only(top: 4),
                                          child: Text(
                                            deliverySpotProblem(
                                                addr.coordinates)!,
                                            style: const TextStyle(
                                                fontSize: 11.5,
                                                color: AppColors.error),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                if (isSel)
                                  const Icon(Icons.check_circle,
                                      color: AppColors.primary, size: 20)
                                else
                                  const Icon(Icons.circle_outlined,
                                      color: AppColors.border, size: 20),
                              ],
                            ),
                          ),
                        );
                      }),
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: () => _showAddAddressBottomSheet(context),
                        icon: const Icon(Icons.add,
                            size: 16, color: AppColors.primary),
                        label: const Text('Add Another Address',
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppColors.primary)),
                      ),
                    ],
                    const SizedBox(height: 14),
                    CnTextField(
                      label: 'Phone the rider can call',
                      controller: _recipientPhoneCtrl,
                      hint: '0788 123 456',
                      keyboardType: TextInputType.phone,
                      prefixIcon: Icons.phone_outlined,
                      onChanged: (_) => setState(() {}),
                    ),
                    if (_recipientPhoneCtrl.text.trim().isNotEmpty &&
                        phoneProblem != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(phoneProblem,
                            style: const TextStyle(
                                fontSize: 12, color: AppColors.error)),
                      ),
                    const SizedBox(height: 6),
                    const Text(
                      'Our courier rider will call this number when they arrive.',
                      style: TextStyle(
                          fontSize: 11.5, color: AppColors.textTertiary),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],

            // ── Payment Method ──
            _SectionCard(
              title: 'Payment Method',
              icon: Icons.payment_outlined,
              child: Column(
                children: methods.asMap().entries.map((e) {
                  final i = e.key;
                  final m = e.value;
                  return Column(
                    children: [
                      _PaymentTile(
                        icon: m['icon'] as IconData,
                        label: m['label'] as String,
                        accentColor: Color(m['color'] as int),
                        value: m['key'] as String,
                        groupValue: _paymentMethod,
                        onChanged: (v) {
                          setState(() => _paymentMethod = v!);
                          HapticFeedback.selectionClick();
                        },
                      ),
                      if (i < methods.length - 1)
                        const Divider(height: 12, color: AppColors.border),
                    ],
                  );
                }).toList(),
              ),
            ),

            if (_error != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.errorSurface,
                  borderRadius: BorderRadius.circular(12),
                  border:
                      Border.all(color: AppColors.error.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline_rounded,
                        color: AppColors.error, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                        child: Text(_error!,
                            style: const TextStyle(
                                color: AppColors.error, fontSize: 13))),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 24),

            // CTA
            CnPrimaryButton(
              label: _isLoading
                  ? 'Placing Order...'
                  : quoteTotal == null
                      ? 'Place Order'
                      : vendors.length > 1
                          ? 'Place ${vendors.length} Orders · RWF ${quoteTotal.toStringAsFixed(0)}'
                          : 'Place Order · RWF ${quoteTotal.toStringAsFixed(0)}',
              isLoading: _isLoading,
              onTap: canPlace ? _placeOrder : null,
            ),

            const SizedBox(height: 12),

            // Trust indicator
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.lock_outline_rounded,
                    size: 14, color: AppColors.textTertiary),
                SizedBox(width: 5),
                Text('Secure checkout · Your data is protected',
                    style:
                        TextStyle(fontSize: 11, color: AppColors.textTertiary)),
              ],
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Future<void> _placeOrder() async {
    final cartItems = ref.read(cartProvider);
    if (cartItems.isEmpty) return;

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      Map<String, dynamic>? deliveryDetails;
      if (_deliveryType == 'delivery') {
        // Use where+firstOrNull to avoid StateError if selection is stale
        final addr = _selectedAddress();
        if (addr == null) {
          throw Exception('Please add or select a delivery address.');
        }
        // A real map spot and a number the rider can call: the courier prices
        // and books for exactly this, so neither may be guessed.
        final spotIssue = deliverySpotProblem(addr.coordinates);
        if (spotIssue != null) throw Exception(spotIssue);
        final phoneIssue = recipientPhoneProblem(_recipientPhoneCtrl.text);
        if (phoneIssue != null) throw Exception(phoneIssue);
        deliveryDetails = _deliveryDetails(withPhone: true);
        if (deliveryDetails == null) {
          throw Exception('Please choose a delivery address with a map location.');
        }
      }

      // One checkout for the whole cart: the server splits it into one order
      // per vendor and prices everything itself.
      final response = await ApiClient.instance.post(
        AppEndpoints.ordersCheckout,
        data: {
          'items': cartItems
              .map((i) => {'listing': i.listing.id, 'quantity': i.quantity})
              .toList(),
          'fulfillmentType': _deliveryType,
          if (deliveryDetails != null) 'deliveryDetails': deliveryDetails,
          'payment': {
            'paymentMethod': _paymentMethod == 'cash' ? 'cash' : 'mobile_money',
          },
        },
        options: _deliveryType == 'delivery'
            ? Options(receiveTimeout: _courierTimeout)
            : null,
      );
      final data = Map<String, dynamic>.from(response.data as Map);
      final orders = ((data['orders'] as List?) ?? const [])
          .map((o) => Order.fromJson(Map<String, dynamic>.from(o as Map)))
          .toList();
      if (orders.isEmpty) throw Exception('Order could not be placed.');
      final checkoutId = data['checkoutId']?.toString();
      final total = ((data['totals'] as Map?)?['total'] as num?)?.toDouble() ??
          orders.fold<double>(0, (sum, o) => sum + o.total);

      HapticFeedback.heavyImpact();
      // The orders exist now - the cart is done either way.
      ref.read(cartProvider.notifier).clear();
      ref.invalidate(ordersProvider);
      if (!mounted) return;

      void goToOrders() {
        if (!mounted) return;
        if (orders.length == 1) {
          context.pushReplacement('/orders/${orders.first.id}/confirmation');
        } else {
          context.pushReplacement('/orders');
        }
      }

      if (_paymentMethod == 'cash') {
        goToOrders();
        return;
      }
      await showMobileMoneyPaymentSheet(
        context: context,
        ref: ref,
        checkoutId: checkoutId,
        orderId: checkoutId == null ? orders.first.id : null,
        orderIds: orders.map((o) => o.id).toList(),
        total: total,
        initialProvider: _paymentMethod,
        onPaid: () {
          ref.invalidate(ordersProvider);
          goToOrders();
        },
        onLater: () {
          if (mounted) context.pushReplacement('/orders');
        },
      );
    } catch (e) {
      setState(() {
        _error = _errorText(e);
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }
}

/// Per-vendor breakdown of the server quote.
class _QuoteSummary extends StatelessWidget {
  final List vendors;
  final Map<String, dynamic>? totals;
  final Map<String, dynamic>? options;
  final bool loading;
  final String? error;

  /// A delivery is being priced by the courier (slower than a normal quote).
  final bool courierPricing;
  final VoidCallback? onRetry;
  const _QuoteSummary({
    required this.vendors,
    required this.totals,
    required this.options,
    required this.loading,
    required this.error,
    this.courierPricing = false,
    this.onRetry,
  });

  String _rwf(num? v) => 'RWF ${(v ?? 0).toStringAsFixed(0)}';

  Widget _line(String label, String value, {bool muted = true}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            Expanded(
              child: Text(label,
                  style: TextStyle(
                      fontSize: 13,
                      color: muted ? AppColors.textSecondary : AppColors.textPrimary,
                      fontWeight: muted ? FontWeight.w500 : FontWeight.w700)),
            ),
            Text(value,
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary)),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (error != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(error!,
              style: const TextStyle(color: AppColors.error, fontSize: 13)),
          if (onRetry != null)
            TextButton(
              onPressed: onRetry,
              child: const Text('Try again',
                  style: TextStyle(
                      color: AppColors.primary, fontWeight: FontWeight.w700)),
            ),
        ],
      );
    }
    if (loading || totals == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                  courierPricing
                      ? 'Getting your delivery price from our courier. This can take up to a minute…'
                      : 'Calculating your total…',
                  style: const TextStyle(
                      fontSize: 13, color: AppColors.textSecondary)),
            ),
          ],
        ),
      );
    }
    final needsLocation = options?['deliveryNeedsLocation'] == true;
    final taxPercent = (options?['taxPercent'] as num?) ?? 0;
    final taxLabel = options?['taxLabel']?.toString() ?? 'Tax';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final raw in vendors) ...[
          Builder(builder: (_) {
            final vendor = Map<String, dynamic>.from(raw as Map);
            final business = (vendor['business'] as Map?) ?? const {};
            final pricing = (vendor['pricing'] as Map?) ?? const {};
            final items = (vendor['items'] as List?) ?? const [];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.storefront_outlined,
                        size: 15, color: AppColors.primary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(business['name']?.toString() ?? 'Vendor',
                          style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary)),
                    ),
                  ],
                ),
                for (final item in items)
                  _line('${(item as Map)['title']} × ${item['quantity']}',
                      _rwf(item['subtotal'] as num?)),
                if (((pricing['deliveryFee'] as num?) ?? 0) > 0)
                  _line('Delivery', _rwf(pricing['deliveryFee'] as num?)),
                if (vendor['courier'] is Map &&
                    (vendor['courier']['distanceKm'] != null ||
                        vendor['courier']['estMinutes'] != null))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Text(
                      [
                        if (vendor['courier']['distanceKm'] is num)
                          'About ${(vendor['courier']['distanceKm'] as num).toStringAsFixed(1)} km',
                        if (vendor['courier']['estMinutes'] is num)
                          'around ${(vendor['courier']['estMinutes'] as num).round()} min',
                      ].join(' · '),
                      style: const TextStyle(
                          fontSize: 11.5, color: AppColors.textTertiary),
                    ),
                  ),
                const SizedBox(height: 8),
              ],
            );
          }),
        ],
        const Divider(color: AppColors.border, height: 16),
        _line('Subtotal', _rwf(totals!['subtotal'] as num?)),
        _line(
            vendors.length > 1 ? 'Delivery (${vendors.length} vendors)' : 'Delivery',
            needsLocation
                ? 'Choose your address'
                : ((totals!['deliveryFee'] as num?) ?? 0) == 0
                    ? 'Free'
                    : _rwf(totals!['deliveryFee'] as num?)),
        if (((totals!['tax'] as num?) ?? 0) > 0)
          _line('$taxLabel ($taxPercent%)', _rwf(totals!['tax'] as num?)),
        const SizedBox(height: 4),
        _line('Total', _rwf(totals!['total'] as num?), muted: false),
        if (vendors.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
                'One payment covers all ${vendors.length} vendors. Each vendor '
                'prepares and hands over their part separately.',
                style: const TextStyle(fontSize: 11, color: AppColors.textTertiary)),
          ),
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;
  const _SectionCard(
      {required this.title, required this.icon, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
              color: AppColors.char.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                    color: AppColors.primarySurface,
                    borderRadius: BorderRadius.circular(10)),
                child: Icon(icon, size: 16, color: AppColors.primary),
              ),
              const SizedBox(width: 10),
              Text(title,
                  style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary)),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(color: AppColors.border, height: 1),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _DeliveryOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final String value;
  final String groupValue;
  final void Function(String?) onChanged;
  const _DeliveryOption({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.value,
    required this.groupValue,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final selected = value == groupValue;
    return ScaleTap(
      onTap: () => onChanged(value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? AppColors.primarySurface : AppColors.background,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: selected ? AppColors.primary : AppColors.border,
              width: selected ? 1.5 : 1),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 22,
              color: selected ? AppColors.primary : AppColors.textSecondary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: selected
                              ? AppColors.primary
                              : AppColors.textPrimary)),
                  Text(subtitle,
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.textSecondary)),
                ],
              ),
            ),
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                    color: selected ? AppColors.primary : AppColors.border,
                    width: 2),
                color: selected ? AppColors.primary : Colors.transparent,
              ),
              child: selected
                  ? const Icon(Icons.check, size: 12, color: Colors.white)
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _PaymentTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color accentColor;
  final String value;
  final String groupValue;
  final void Function(String?) onChanged;
  const _PaymentTile({
    required this.icon,
    required this.label,
    required this.accentColor,
    required this.value,
    required this.groupValue,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final selected = value == groupValue;
    return InkWell(
      onTap: () => onChanged(value),
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Center(
                  child: Icon(
                icon,
                color: accentColor,
                size: 20,
              )),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected
                        ? AppColors.textPrimary
                        : AppColors.textSecondary,
                  )),
            ),
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                    color: selected ? AppColors.primary : AppColors.border,
                    width: 2),
                color: selected ? AppColors.primary : Colors.transparent,
              ),
              child: selected
                  ? const Icon(Icons.check, size: 12, color: Colors.white)
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}