import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_endpoints.dart';
import '../../core/api/api_exception.dart';
import '../../core/models/order_model.dart';
import '../../core/models/user_model.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/providers/cart_provider.dart';
import '../../core/providers/fulfillment_provider.dart';
import '../../core/providers/orders_provider.dart';
import '../../core/utils/app_features.dart';
import '../../core/utils/constants.dart';
import '../../core/utils/delivery_spot.dart';
import '../../core/utils/listing_display.dart';
import '../../ui/cn_tokens.dart';
import '../../ui/widgets/cn_top_bar.dart';
import '../../ui/widgets/cn_banner.dart';
import '../../ui/widgets/cn_button.dart';
import '../../ui/widgets/cn_phone_input.dart';
import '../payment/mobile_money_screens.dart';
import 'address_picker.dart';
import '../payment/payment_session.dart';

/// Payment (Stitch: "Payment" and "Choose how to pay"): the server's price for
/// the whole cart, where it is going (for a delivery), how to pay, and one
/// "Pay" button.
///
/// The server is the only source of truth for prices: this screen asks it for
/// a quote (the courier prices a delivery for the exact address, which can
/// take a while) and never adds fees of its own.
class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key});

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

/// The orders a checkout created.
class _Placed {
  _Placed(this.checkoutId, this.orders, this.total);
  final String? checkoutId;
  final List<Order> orders;
  final double total;
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  String _paymentMethod = 'momo';

  // Server-computed prices for the whole cart, one entry per vendor.
  Map<String, dynamic>? _quote;
  String? _quoteError;
  bool _quoteLoading = false;
  String? _quotedFor;

  final _recipientPhoneCtrl = TextEditingController();
  bool _phonePrefilled = false;

  // Starts on whatever was chosen in the cart.
  late final String _deliveryType = ref.read(effectiveFulfillmentProvider);
  bool _busy = false;
  String? _error;

  // The courier can take over a minute to price a delivery when it is slow, so a
  // delivery quote or checkout is given far longer than the app's usual 30 s.
  static const _courierTimeout = AppConstants.courierTimeout;

  // The address for THIS order: the one picked in the cart (or here), else the
  // default. Kept in a provider so the cart and checkout always agree.
  UserAddress? _selectedAddress() => resolveDeliveryAddress(
      ref.read(currentUserProvider)?.addresses ?? const <UserAddress>[],
      ref.read(selectedAddressIdProvider));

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
      instructions: ref.read(deliveryNotesProvider),
    );
  }

  String _errorText(Object e) => e is DioException
      ? ApiException.fromDioError(e).message
      : e.toString().replaceAll('Exception: ', '');

  @override
  void dispose() {
    _recipientPhoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _refreshQuote(List<CartItem> items) async {
    final signature = _signature(items);
    setState(() => _quoteLoading = true);
    try {
      final details = _deliveryType == 'delivery'
          ? _deliveryDetails(withPhone: false)
          : null;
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
      if (mounted && signature == _quotedFor) {
        setState(() => _quoteLoading = false);
      }
    }
  }

  /// Creates the orders for the whole cart (the server splits it per vendor and
  /// prices everything itself), then empties the cart: the orders exist now.
  Future<_Placed> _place() async {
    final cartItems = ref.read(cartProvider);
    if (cartItems.isEmpty) throw Exception('Your cart is empty.');

    Map<String, dynamic>? deliveryDetails;
    if (_deliveryType == 'delivery') {
      final addr = _selectedAddress();
      if (addr == null) {
        throw Exception('Please add or select a delivery address.');
      }
      // A real map spot and a number the rider can call: the courier prices and
      // books for exactly this, so neither may be guessed.
      final spotIssue = deliverySpotProblem(addr.coordinates);
      if (spotIssue != null) throw Exception(spotIssue);
      final phoneIssue = recipientPhoneProblem(_recipientPhoneCtrl.text);
      if (phoneIssue != null) throw Exception(phoneIssue);
      deliveryDetails = _deliveryDetails(withPhone: true);
      if (deliveryDetails == null) {
        throw Exception(
            'Please choose a delivery address with a map location.');
      }
    }

    try {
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
      final total = ((data['totals'] as Map?)?['total'] as num?)?.toDouble() ??
          orders.fold<double>(0, (sum, o) => sum + o.total);

      HapticFeedback.heavyImpact();
      ref.read(cartProvider.notifier).clear();
      ref.invalidate(ordersProvider);
      return _Placed(data['checkoutId']?.toString(), orders, total);
    } on DioException catch (e) {
      throw Exception(ApiException.fromDioError(e).message);
    }
  }

  void _toConfirmation(List<Order> orders) {
    if (!mounted) return;
    if (orders.length == 1) {
      context.pushReplacement('/orders/${orders.first.id}/confirmation');
    } else {
      context.pushReplacement('/orders');
    }
  }

  Future<void> _pay(double total, List<SummaryLine> summary) async {
    if (_busy) return;
    setState(() => _error = null);

    // Paying in person: place the order and show it.
    if (_paymentMethod == 'cash') {
      setState(() => _busy = true);
      try {
        final placed = await _place();
        _toConfirmation(placed.orders);
      } catch (e) {
        if (mounted) setState(() => _error = _errorText(e));
      } finally {
        if (mounted) setState(() => _busy = false);
      }
      return;
    }

    // Mobile money: ask for the number first. Nothing is created until they
    // confirm it, so backing out of the sheet costs nothing.
    HapticFeedback.mediumImpact();
    final provider = MomoProvider.fromKey(_paymentMethod);
    final session = PaymentSession(
      total: total,
      provider: provider,
      deliveryType: _deliveryType,
      placeOrder: (s) async {
        final placed = await _place();
        s
          ..checkoutId = placed.checkoutId
          ..orderId = placed.checkoutId == null ? placed.orders.first.id : null
          ..orderIds = placed.orders.map((o) => o.id).toList()
          ..total = placed.total;
      },
    );
    final started = await showMomoNumberSheet(
      context,
      session: session,
      provider: provider,
      summary: summary,
    );
    if (!mounted) {
      session.dispose();
      return;
    }
    if (started) {
      context.pushReplacement('/payment/waiting', extra: session);
    } else if (session.orderIds.isNotEmpty) {
      // The order was created but the person closed the sheet before the
      // prompt went out: it is saved and can be paid from their orders.
      session.dispose();
      context.pushReplacement('/orders');
    } else {
      session.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cartItems = ref.watch(cartProvider);

    // Settle which address is selected BEFORE building the quote signature:
    // the signature includes the delivery spot, so computing it first would
    // ask the courier for a price twice on the first open.
    final user = ref.watch(currentUserProvider);
    final addresses = user?.addresses ?? const <UserAddress>[];
    ref.watch(selectedAddressIdProvider); // rebuild (and re-quote) when the picked address changes

    final signature = _signature(cartItems);
    if (cartItems.isNotEmpty && signature != _quotedFor) {
      _quotedFor = signature;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _refreshQuote(cartItems);
      });
    }

    final totals = (_quote?['totals'] as Map?)?.cast<String, dynamic>();
    final quoteTotal = (totals?['total'] as num?)?.toDouble();
    final vendors = (_quote?['vendors'] as List?) ?? const [];
    final options = (_quote?['options'] as Map?)?.cast<String, dynamic>();
    final cashEnabled =
        AppFeatures.payInPerson && options?['cashPaymentsEnabled'] == true;
    if (!cashEnabled && _paymentMethod == 'cash') _paymentMethod = 'momo';

    // The rider calls this number: start from the profile one so most people
    // never have to type it.
    if (!_phonePrefilled && (user?.phone ?? '').trim().isNotEmpty) {
      _phonePrefilled = true;
      _recipientPhoneCtrl.text = nationalNumber(user!.phone);
    }

    final delivery = _deliveryType == 'delivery';
    final selectedAddr = _selectedAddress();
    final needsLocation = options?['deliveryNeedsLocation'] == true;
    final phoneProblem = recipientPhoneProblem(_recipientPhoneCtrl.text);
    final deliveryReady = !delivery ||
        (selectedAddr != null &&
            deliverySpotProblem(selectedAddr.coordinates) == null &&
            phoneProblem == null &&
            !needsLocation);
    final canPay = !_busy &&
        !_quoteLoading &&
        _quote != null &&
        _quoteError == null &&
        deliveryReady;

    // Why the button is off, in words.
    String? blocker;
    if (cartItems.isEmpty) {
      blocker = 'Your cart is empty.';
    } else if (delivery && selectedAddr == null) {
      blocker = 'Add a delivery address to continue.';
    } else if (delivery &&
        deliverySpotProblem(selectedAddr?.coordinates) != null) {
      blocker = 'Choose an address that has a map location.';
    } else if (delivery && phoneProblem != null) {
      blocker = 'Add a phone number the rider can call.';
    } else if (needsLocation) {
      blocker = 'Choose your delivery address to see the price.';
    }

    final methods = <_Method>[
      const _Method('momo', 'MTN Mobile Money', 'Pay securely with MoMo',
          Symbols.smartphone),
      const _Method('airtel', 'Airtel Money', 'Pay securely with Airtel',
          Symbols.account_balance_wallet),
      if (cashEnabled)
        _Method(
          'cash',
          delivery ? 'Pay in person on delivery' : 'Pay in person at pickup',
          delivery ? 'Cash on Delivery' : 'Cash on Pickup',
          Symbols.payments,
        ),
    ];

    final payTotal = quoteTotal ?? 0;
    final cashPay = _paymentMethod == 'cash';
    final summaryLines = _summaryLines(totals, vendors, options, delivery);

    return Scaffold(
      backgroundColor: CnColors.surface,
      body: Column(
        children: [
          _Header(
              onBack: () =>
                  context.canPop() ? context.pop() : context.go('/cart')),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                  CnSpace.margin - 4, 20, CnSpace.margin - 4, 24),
              children: [
                Text('PAYMENT',
                    style: CnText.antonCustom(
                        size: 44, line: 44, color: CnColors.primaryContainer)),
                const SizedBox(height: CnSpace.md),
                if (delivery) ...[
                  _DeliveryCard(
                    addresses: addresses,
                    selectedId: selectedAddr?.id,
                    onSelect: (id) {
                      HapticFeedback.selectionClick();
                      ref.read(selectedAddressIdProvider.notifier).state = id;
                      setState(() {});
                    },
                    onAdd: () => addDeliveryAddress(context, ref),
                    phone: _recipientPhoneCtrl,
                    phoneProblem: phoneProblem,
                    onPhoneChanged: () => setState(() {}),
                  ),
                  const SizedBox(height: CnSpace.md),
                ],
                _SummaryCard(
                  itemCount: cartItems.fold<int>(0, (s, i) => s + i.quantity),
                  vendors: vendors,
                  totals: totals,
                  options: options,
                  loading:
                      _quoteLoading || (_quote == null && _quoteError == null),
                  error: _quoteError,
                  delivery: delivery,
                  courierPricing: delivery && selectedAddr != null,
                  onRetry: () => _refreshQuote(cartItems),
                ),
                const SizedBox(height: CnSpace.lg),
                Text('PAYMENT METHOD',
                    style: CnText.antonCustom(
                        size: 24, line: 26, color: CnColors.primaryContainer)),
                const SizedBox(height: 12),
                for (final m in methods) ...[
                  _MethodCard(
                    method: m,
                    selected: _paymentMethod == m.key,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _paymentMethod = m.key);
                    },
                  ),
                  const SizedBox(height: 12),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 4),
                  CnBanner.error(_error!),
                ],
              ],
            ),
          ),
          _PayBar(
            label: cashPay
                ? 'Place order'
                : (quoteTotal == null ? 'Pay' : 'Pay ${formatRwf(payTotal)}'),
            loading: _busy,
            enabled: canPay,
            blocker: canPay ? null : blocker,
            onPressed: () => _pay(payTotal, summaryLines),
          ),
        ],
      ),
    );
  }

  /// The money lines the number sheet repeats before the person confirms.
  List<SummaryLine> _summaryLines(
    Map<String, dynamic>? totals,
    List vendors,
    Map<String, dynamic>? options,
    bool delivery,
  ) {
    if (totals == null) return const [];
    final tax = (totals['tax'] as num?) ?? 0;
    final fee = (totals['deliveryFee'] as num?) ?? 0;
    return [
      SummaryLine('Subtotal', formatRwf((totals['subtotal'] as num?) ?? 0)),
      if (delivery)
        SummaryLine('Delivery fee', fee == 0 ? 'Free' : formatRwf(fee)),
      if (tax > 0)
        SummaryLine(options?['taxLabel']?.toString() ?? 'Tax', formatRwf(tax)),
    ];
  }
}

class _Method {
  const _Method(this.key, this.title, this.subtitle, this.icon);
  final String key;
  final String title;
  final String subtitle;
  final IconData icon;
}

class _Header extends StatelessWidget {
  const _Header({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) =>
      CnTopBar(caption: 'Payment', onBack: onBack);
}

class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: CnColors.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(CnRadius.lg),
          border: Border.all(color: CnColors.outlineVariant),
        ),
        child: child,
      );
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.itemCount,
    required this.vendors,
    required this.totals,
    required this.options,
    required this.loading,
    required this.error,
    required this.delivery,
    required this.courierPricing,
    required this.onRetry,
  });

  final int itemCount;
  final List vendors;
  final Map<String, dynamic>? totals;
  final Map<String, dynamic>? options;
  final bool loading;
  final String? error;
  final bool delivery;
  final bool courierPricing;
  final VoidCallback onRetry;

  Widget _line(String label, String value, {Color? valueColor}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 2,
              child: Text(label,
                  style: CnText.bodyMd.copyWith(
                      color: CnColors.onSurfaceVariant,
                      fontWeight: FontWeight.w400)),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 3,
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: CnText.bodySemibold
                    .copyWith(color: valueColor ?? CnColors.onSurface),
              ),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                  child: Text('ORDER SUMMARY',
                      style: CnText.antonCustom(
                          size: 24,
                          line: 26,
                          color: CnColors.primaryContainer))),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: CnColors.surfaceContainer,
                  borderRadius: BorderRadius.circular(CnRadius.full),
                ),
                child: Text(
                  itemCount == 1 ? '1 item' : '$itemCount items',
                  style: CnText.labelSm.copyWith(color: CnColors.primary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (error != null) ...[
            CnBanner.error(error!),
            const SizedBox(height: 8),
            CnInlineLink(
                label: 'Try again', style: CnText.labelLg, onTap: onRetry),
          ] else if (loading || totals == null)
            Row(
              children: [
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: CnColors.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    courierPricing
                        ? 'Getting your delivery price from our courier. This can take up to a minute...'
                        : 'Calculating your total...',
                    style: CnText.bodyMd.copyWith(
                        color: CnColors.onSurfaceVariant,
                        fontWeight: FontWeight.w400),
                  ),
                ),
              ],
            )
          else
            ..._loaded(),
        ],
      ),
    );
  }

  List<Widget> _loaded() {
    final t = totals!;
    final needsLocation = options?['deliveryNeedsLocation'] == true;
    final taxPercent = (options?['taxPercent'] as num?) ?? 0;
    final taxLabel = options?['taxLabel']?.toString() ?? 'Tax';
    final fee = (t['deliveryFee'] as num?) ?? 0;
    final tax = (t['tax'] as num?) ?? 0;

    final courier = <String>[];
    for (final raw in vendors) {
      final c = (raw as Map)['courier'];
      if (c is Map) {
        if (c['distanceKm'] is num) {
          courier
              .add('About ${(c['distanceKm'] as num).toStringAsFixed(1)} km');
        }
        if (c['estMinutes'] is num) {
          courier.add('around ${(c['estMinutes'] as num).round()} min');
        }
        break;
      }
    }

    return [
      if (vendors.length > 1)
        for (final raw in vendors) ...[
          Builder(builder: (_) {
            final v = Map<String, dynamic>.from(raw as Map);
            final name =
                ((v['business'] as Map?)?['name'] ?? 'Vendor').toString();
            final items = (v['items'] as List?) ?? const [];
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Symbols.storefront,
                          size: 16, color: CnColors.primary),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(name,
                            style: CnText.labelMd
                                .copyWith(color: CnColors.primary)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  for (final item in items)
                    Padding(
                      padding: const EdgeInsets.only(left: 22, top: 2),
                      child: Text(
                        '${(item as Map)['title']} × ${item['quantity']}  •  ${formatRwf((item['subtotal'] as num?) ?? 0)}',
                        style: CnText.labelSm.copyWith(
                            color: CnColors.onSurfaceVariant,
                            fontWeight: FontWeight.w400),
                      ),
                    ),
                ],
              ),
            );
          }),
        ],
      _line('Subtotal', formatRwf((t['subtotal'] as num?) ?? 0)),
      if (delivery) ...[
        _line(
          vendors.length > 1
              ? 'Delivery fee (${vendors.length} vendors)'
              : 'Delivery fee',
          needsLocation
              ? 'Choose your address'
              : (fee == 0 ? 'Free' : formatRwf(fee)),
        ),
        if (courier.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              courier.join(' · '),
              style: CnText.labelSm.copyWith(
                  color: CnColors.onSurfaceVariant,
                  fontWeight: FontWeight.w400),
            ),
          ),
      ],
      if (tax > 0) _line('$taxLabel ($taxPercent%)', formatRwf(tax)),
      Container(
        margin: const EdgeInsets.only(top: 2),
        padding: const EdgeInsets.only(top: 12),
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: CnColors.surfaceContainerHigh)),
        ),
        child: Row(
          children: [
            Expanded(
                child: Text('Total',
                    style: CnText.titleSm.copyWith(color: CnColors.primary))),
            Text(formatRwf((t['total'] as num?) ?? 0),
                style: CnText.priceDisplay.copyWith(color: CnColors.primary)),
          ],
        ),
      ),
      if (vendors.length > 1)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text(
            'One payment covers all ${vendors.length} vendors. Each vendor '
            'prepares and hands over their part separately.',
            style: CnText.labelSm.copyWith(
                color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400),
          ),
        ),
    ];
  }
}

class _DeliveryCard extends StatelessWidget {
  const _DeliveryCard({
    required this.addresses,
    required this.selectedId,
    required this.onSelect,
    required this.onAdd,
    required this.phone,
    required this.phoneProblem,
    required this.onPhoneChanged,
  });

  final List<UserAddress> addresses;
  final String? selectedId;
  final ValueChanged<String?> onSelect;
  final VoidCallback onAdd;
  final TextEditingController phone;
  final String? phoneProblem;
  final VoidCallback onPhoneChanged;

  @override
  Widget build(BuildContext context) {
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Symbols.location_on,
                  size: 22, color: CnColors.secondary),
              const SizedBox(width: 8),
              Expanded(
                  child: Text('DELIVERY DETAILS',
                      style: CnText.antonCustom(
                          size: 24,
                          line: 26,
                          color: CnColors.primaryContainer))),
              CnInlineLink(
                label: addresses.isEmpty ? 'Add address' : 'Add another',
                color: CnColors.secondary,
                style: CnText.labelMd,
                onTap: onAdd,
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (addresses.isEmpty)
            Text(
              'No addresses saved yet. Add a delivery address to continue.',
              style: CnText.bodyMd.copyWith(
                  color: CnColors.onSurfaceVariant,
                  fontWeight: FontWeight.w400),
            ),
          for (final a in addresses) ...[
            Builder(builder: (_) {
              final sel = a.id == selectedId;
              final problem = deliverySpotProblem(a.coordinates);
              return Semantics(
                button: true,
                selected: sel,
                label: '${a.label}, ${a.street}',
                excludeSemantics: true,
                onTap: () => onSelect(a.id),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onSelect(a.id),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: CnColors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(CnRadius.base),
                      border: sel
                          ? Border.all(color: CnColors.primary, width: 2)
                          : null,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: const BoxDecoration(
                              color: CnColors.surfaceContainer,
                              shape: BoxShape.circle),
                          child: Icon(
                              a.label.toLowerCase() == 'work'
                                  ? Symbols.work
                                  : Symbols.home,
                              size: 18,
                              color: CnColors.onSurface),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(a.label,
                                  style: CnText.bodySemibold
                                      .copyWith(color: CnColors.onSurface)),
                              Text(
                                a.street +
                                    (a.city != null ? ', ${a.city}' : ''),
                                style: CnText.bodyMd.copyWith(
                                    color: CnColors.onSurfaceVariant,
                                    fontWeight: FontWeight.w400),
                              ),
                              if (problem != null)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(problem,
                                      style: CnText.labelSm
                                          .copyWith(color: CnColors.orange)),
                                ),
                            ],
                          ),
                        ),
                        Icon(
                          sel
                              ? Symbols.check_circle
                              : Symbols.radio_button_unchecked,
                          size: 22,
                          fill: sel ? 1 : 0,
                          color: sel ? CnColors.primary : CnColors.outline,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ],
          const SizedBox(height: 8),
          Text('Phone the rider can call',
              style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant)),
          const SizedBox(height: 6),
          CnPhoneInput(
            controller: phone,
            semanticLabel: 'Phone the rider can call',
            errorText: phone.text.trim().isNotEmpty ? phoneProblem : null,
            onChanged: (_) => onPhoneChanged(),
          ),
          const SizedBox(height: 6),
          Text(
            'Our courier rider will call this number when they arrive.',
            style: CnText.labelSm.copyWith(
                color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400),
          ),
        ],
      ),
    );
  }
}

class _MethodCard extends StatelessWidget {
  const _MethodCard(
      {required this.method, required this.selected, required this.onTap});

  final _Method method;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '${method.title}. ${method.subtitle}',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: selected
                ? CnColors.surfaceContainerLow
                : CnColors.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(CnRadius.lg),
            // Always a 2px border so choosing a card does not nudge its
            // contents.
            border: Border.all(
              color: selected
                  ? CnColors.primaryContainer
                  : CnColors.outlineVariant,
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: selected
                      ? CnColors.primaryContainer
                      : CnColors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(CnRadius.md - 2),
                ),
                child: Icon(
                  method.icon,
                  size: 24,
                  color: selected
                      ? CnColors.secondaryContainer
                      : CnColors.primaryContainer,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(method.title,
                        style: CnText.titleSm
                            .copyWith(color: CnColors.primaryContainer)),
                    Text(
                      method.subtitle,
                      style: CnText.bodyMd
                          .copyWith(color: CnColors.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected
                        ? CnColors.primaryContainer
                        : CnColors.outlineVariant,
                    width: 2,
                  ),
                ),
                child: selected
                    ? Container(
                        width: 12,
                        height: 12,
                        decoration: const BoxDecoration(
                          color: CnColors.primaryContainer,
                          shape: BoxShape.circle,
                        ),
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

class _PayBar extends StatelessWidget {
  const _PayBar({
    required this.label,
    required this.loading,
    required this.enabled,
    required this.blocker,
    required this.onPressed,
  });

  final String label;
  final bool loading;
  final bool enabled;
  final String? blocker;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: CnColors.surfaceContainerLowest,
        border: Border(top: BorderSide(color: CnColors.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding:
              const EdgeInsets.fromLTRB(CnSpace.margin, 16, CnSpace.margin, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (blocker != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    blocker!,
                    textAlign: TextAlign.center,
                    style: CnText.labelMd
                        .copyWith(color: CnColors.tertiaryContainer),
                  ),
                ),
              CnButton.cta(
                label: label,
                trailing: Symbols.arrow_forward,
                loading: loading,
                onPressed: enabled ? onPressed : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
