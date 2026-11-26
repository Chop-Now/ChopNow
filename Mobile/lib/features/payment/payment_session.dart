import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_endpoints.dart';
import '../../core/api/api_exception.dart';
import '../../core/services/socket_service.dart';
import '../../core/utils/rwanda_phone.dart';

/// Where a mobile-money payment is.
enum MomoPhase {
  /// Nothing sent yet (or the person backed out of waiting).
  input,

  /// Placing the order and asking the network for the approval prompt.
  starting,

  /// The prompt is on their phone; waiting for the PIN.
  waiting,

  /// Paid.
  paid,

  /// Did not complete; see [PaymentSession.failure].
  failed,
}

/// Why a payment did not complete. Only [declined] means we know nothing was
/// taken; for the others the screen says to check the order, because an
/// approval can still arrive after our wait is over.
enum MomoFailure { rejected, declined, timedOut, cancelled }

/// The mobile-money providers the app can start a payment with.
enum MomoProvider {
  mtn('momo', 'MTN Mobile Money', 'MTN_MOMO_RWA'),
  airtel('airtel', 'Airtel Money', 'AIRTEL_RWA');

  const MomoProvider(this.key, this.label, this.correspondent);

  /// The key checkout uses (`momo` / `airtel`).
  final String key;
  final String label;

  /// The code the payment API expects.
  final String correspondent;

  static MomoProvider fromKey(String? key) =>
      key == 'airtel' ? MomoProvider.airtel : MomoProvider.mtn;
}

/// A mobile-money number problem, or null when [input] suits [provider].
///
/// MTN numbers start 78/79 and Airtel 72/73; a number on the other network
/// would only ever fail at the provider, so say so up front.
String? momoNumberProblem(String input, MomoProvider provider) {
  if (input.trim().isEmpty) return 'Please enter your Mobile Money number.';
  final canonical = normalizeRwandaMobile(input);
  if (canonical == null) {
    return 'Enter a Rwandan mobile number, like 788 123 456.';
  }
  final prefix = canonical.substring(3, 5);
  final isMtn = prefix == '78' || prefix == '79';
  final isAirtel = prefix == '72' || prefix == '73';
  if (provider == MomoProvider.mtn && isAirtel) {
    return 'That looks like an Airtel number. Choose Airtel Money instead.';
  }
  if (provider == MomoProvider.airtel && isMtn) {
    return 'That looks like an MTN number. Choose MTN Mobile Money instead.';
  }
  return null;
}

/// One mobile-money payment: asks the provider to prompt the customer's
/// phone, then watches for the result (the live order feed and, as a backup,
/// polling) until it is paid, declined, or the wait runs out.
///
/// The order can be created lazily: pass [placeOrder] and it runs once, just
/// before the first request, so nothing is created if the person never gets
/// that far.
class PaymentSession extends ChangeNotifier {
  PaymentSession({
    required this.total,
    required MomoProvider provider,
    this.checkoutId,
    this.orderId,
    List<String> orderIds = const [],
    this.placeOrder,
    this.deliveryType = 'pickup',
    Stream<Map<String, dynamic>>? statusStream,
    this.window = const Duration(minutes: 2),
    this.pollEvery = const Duration(seconds: 3),
  })  : _provider = provider,
        orderIds = List.of(orderIds),
        _statusStream = statusStream;

  /// The whole checkout's id, or the single unpaid order's id.
  String? checkoutId;
  String? orderId;

  /// Every order this payment covers.
  List<String> orderIds;

  double total;
  final String deliveryType;
  final Duration window;
  final Duration pollEvery;

  /// Creates the order(s); must set [checkoutId]/[orderId]/[orderIds]/[total]
  /// on this session (or throw with a message for the customer).
  final Future<void> Function(PaymentSession session)? placeOrder;

  final Stream<Map<String, dynamic>>? _statusStream;

  MomoProvider _provider;
  MomoProvider get provider => _provider;

  String phone = '';
  MomoPhase phase = MomoPhase.input;
  MomoFailure? failure;

  /// What went wrong, in words for the customer.
  String? message;
  Duration remaining = Duration.zero;

  StreamSubscription<Map<String, dynamic>>? _sub;
  Timer? _poll;
  Timer? _tick;
  int _secondsLeft = 0;
  bool _polling = false;
  bool _disposed = false;

  Stream<Map<String, dynamic>> get _events =>
      _statusStream ?? SocketService().orderStatusStream;

  /// The orders this payment covers, once created.
  String? get firstOrderId => orderIds.isEmpty ? null : orderIds.first;

  void _set(void Function() change) {
    if (_disposed) return;
    change();
    notifyListeners();
  }

  /// Starts the payment. Returns a message for the customer when it could not
  /// be started (a bad number, the order refused, the provider said no), or
  /// null once the prompt is on their phone.
  Future<String?> start({
    required String phone,
    required MomoProvider provider,
  }) async {
    final problem = momoNumberProblem(phone, provider);
    if (problem != null) return problem;
    final canonical = normalizeRwandaMobile(phone)!;

    _stopWatching();
    _set(() {
      _provider = provider;
      this.phone = canonical;
      phase = MomoPhase.starting;
      failure = null;
      message = null;
    });

    try {
      if (checkoutId == null && orderId == null) {
        await placeOrder?.call(this);
      }
      if (checkoutId == null && orderId == null) {
        throw StateError('no order');
      }
      final response = await ApiClient.instance.post(
        AppEndpoints.paymentDeposit,
        data: {
          if (checkoutId != null) 'checkoutId': checkoutId else 'orderId': orderId,
          'phoneNumber': canonical,
          'correspondent': provider.correspondent,
        },
      );
      final data = response.data;
      if (data is! Map || data['success'] != true) {
        _set(() => phase = MomoPhase.input);
        return 'The provider did not accept this payment. Check the number '
            'and try again.';
      }
      final covered = ((data['orders'] as List?) ?? orderIds)
          .map((e) => e.toString())
          .toList();
      if (covered.isNotEmpty) orderIds = covered;

      _beginWaiting();
      return null;
    } on DioException catch (e) {
      _set(() => phase = MomoPhase.input);
      return ApiException.fromDioError(e).message;
    } on StateError {
      _set(() => phase = MomoPhase.input);
      return 'We could not place your order. Please try again.';
    } catch (e) {
      _set(() => phase = MomoPhase.input);
      return e.toString().replaceAll('Exception: ', '');
    }
  }

  void _beginWaiting() {
    _secondsLeft = window.inSeconds;
    _set(() {
      phase = MomoPhase.waiting;
      remaining = window;
    });

    _sub = _events.listen((event) {
      if (orderIds.contains(event['_id']?.toString()) &&
          event['status'] == 'paid') {
        _succeed();
      }
    });
    _poll = Timer.periodic(pollEvery, (_) => _checkStatus());
    // One tick per second rather than a wall-clock deadline: it counts the
    // same on every device, and if the phone sleeps the server still settles
    // the payment (by the live feed and polling) whatever this label says.
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      _secondsLeft--;
      if (_secondsLeft <= 0) {
        _timeOut();
      } else {
        _set(() => remaining = Duration(seconds: _secondsLeft));
      }
    });
  }

  Future<void> _checkStatus() async {
    if (_polling || phase != MomoPhase.waiting || firstOrderId == null) return;
    _polling = true;
    try {
      final res = await ApiClient.instance
          .get(AppEndpoints.paymentStatus(firstOrderId!));
      final data = res.data;
      final status = data is Map ? data['status'] : null;
      if (status == 'completed') {
        _succeed();
      } else if (status == 'failed') {
        final reason = data is Map ? data['failureReason'] : null;
        final description =
            reason is Map ? reason['description']?.toString() : null;
        _fail(
          MomoFailure.declined,
          description == null || description.isEmpty
              ? 'The request was declined.'
              : description,
        );
      }
    } catch (_) {
      // A hiccup while polling: keep waiting until the deadline.
    } finally {
      _polling = false;
    }
  }

  void _succeed() {
    if (phase == MomoPhase.paid || phase == MomoPhase.failed) return;
    _stopWatching();
    _set(() {
      phase = MomoPhase.paid;
      remaining = Duration.zero;
    });
  }

  void _fail(MomoFailure why, String text) {
    if (phase == MomoPhase.paid || phase == MomoPhase.failed) return;
    _stopWatching();
    _set(() {
      phase = MomoPhase.failed;
      failure = why;
      message = text;
    });
  }

  Future<void> _timeOut() async {
    if (phase != MomoPhase.waiting) return;
    // One last look, in case the approval landed in the final moments.
    await _checkStatus();
    if (phase == MomoPhase.waiting) {
      _fail(
        MomoFailure.timedOut,
        'We did not get your approval in time. If you did approve, your order '
        'will update on its own.',
      );
    }
  }

  /// Stops waiting. The prompt already on their phone cannot be recalled; if
  /// it is approved anyway, the order updates by itself.
  void cancel() {
    _fail(
      MomoFailure.cancelled,
      'You cancelled the payment request.',
    );
  }

  /// After a failure, back to picking a number and method.
  void reset() {
    _stopWatching();
    _set(() {
      phase = MomoPhase.input;
      failure = null;
      message = null;
    });
  }

  void _stopWatching() {
    _sub?.cancel();
    _poll?.cancel();
    _tick?.cancel();
    _sub = null;
    _poll = null;
    _tick = null;
  }

  @override
  void dispose() {
    _disposed = true;
    _stopWatching();
    super.dispose();
  }
}

/// "1:45" for a countdown.
String formatCountdown(Duration d) {
  final total = d.inSeconds < 0 ? 0 : d.inSeconds;
  final m = total ~/ 60;
  final s = (total % 60).toString().padLeft(2, '0');
  return '$m:$s';
}
