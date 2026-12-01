import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_endpoints.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/models/business_model.dart';
import '../../../core/providers/business_provider.dart';
import '../../../core/providers/vendor_provider.dart';
import '../../../core/utils/rwanda_phone.dart';
import '../../../core/utils/vendor_dashboard.dart' show groupedNumber;
import '../../../core/utils/vendor_payouts.dart';
import '../../../ui/cn_tokens.dart';
import '../../../ui/widgets/cn_banner.dart';
import '../../../ui/widgets/cn_button.dart';
import '../../../ui/widgets/cn_code_input.dart';
import '../../../ui/widgets/cn_phone_input.dart';
import '../../../ui/widgets/cn_text_field.dart';

Future<T?> _sheet<T>(BuildContext context, Widget child) => showModalBottomSheet<T>(
      context: context,
      useRootNavigator: false,
      isScrollControlled: true,
      backgroundColor: CnColors.surfaceContainerLowest,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(CnRadius.lg))),
      builder: (_) => child,
    );

/// Opens "Request a payout". Returns true when one was requested.
Future<bool?> showRequestPayoutSheet(
  BuildContext context, {
  required PayoutSummary summary,
  required PayoutDestination destination,
  DateTime Function() clock = DateTime.now,
}) =>
    _sheet<bool>(context, _RequestSheet(summary: summary, destination: destination, clock: clock));

class _RequestSheet extends ConsumerStatefulWidget {
  const _RequestSheet({required this.summary, required this.destination, required this.clock});

  final PayoutSummary summary;
  final PayoutDestination destination;
  final DateTime Function() clock;

  @override
  ConsumerState<_RequestSheet> createState() => _RequestSheetState();
}

class _RequestSheetState extends ConsumerState<_RequestSheet> {
  final _amount = TextEditingController();
  bool _busy = false;
  bool _tried = false;
  String? _problem;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  num? get _value => int.tryParse(_amount.text.replaceAll(RegExp(r'[ ,]'), ''));

  Future<void> _send() async {
    final p = payoutProblem(widget.summary, _value, widget.clock(), hasDestination: true);
    setState(() {
      _tried = true;
      _problem = null;
    });
    if (p != null) return;
    setState(() => _busy = true);
    try {
      await ApiClient.instance.post(AppEndpoints.payoutsRequest, data: {
        'amount': _value,
        'method': widget.destination.method,
      });
      ref.invalidate(vendorPayoutsProvider);
      HapticFeedback.heavyImpact();
      if (mounted) Navigator.pop(context, true);
    } on DioException catch (e) {
      if (mounted) setState(() => _problem = ApiException.fromDioError(e).message);
    } catch (_) {
      if (mounted) setState(() => _problem = "We couldn't send your request. Please try again.");
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.summary;
    final live = payoutProblem(s, _value, widget.clock(), hasDestination: true);
    final showLive = _tried || _amount.text.isNotEmpty;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(CnSpace.margin, 0, CnSpace.margin, CnSpace.md + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('REQUEST A PAYOUT', style: CnText.headlineLg.copyWith(color: CnColors.primary)),
            const SizedBox(height: 4),
            Text('Available now: ${rwf(s.available)}', style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
            const SizedBox(height: CnSpace.md),
            CnTextField(
              label: 'Amount (RWF)',
              controller: _amount,
              hint: s.minimum > 0 ? 'At least ${groupedNumber(s.minimum)}' : '0',
              style: CnFieldStyle.card,
              height: 56,
              leadingIcon: Symbols.payments,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              maxLength: 9,
              errorText: showLive ? live : null,
              onChanged: (_) => setState(() => _problem = null),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: CnButton.text(
                label: 'Request everything available',
                expand: false,
                onPressed: s.available <= 0 ? null : () => setState(() => _amount.text = '${s.available.floor()}'),
              ),
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: CnColors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(CnRadius.base),
              ),
              child: Row(
                children: [
                  Icon(widget.destination.method == 'bank' ? Symbols.account_balance : Symbols.call,
                      size: 20, color: CnColors.primaryContainer),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Paid to', style: CnText.labelSm.copyWith(color: CnColors.onSurfaceVariant)),
                        Text(widget.destination.title, style: CnText.bodySemibold.copyWith(color: CnColors.primary)),
                        Text(widget.destination.detail,
                            style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (_problem != null) ...[
              const SizedBox(height: 12),
              CnBanner.error(_problem!),
            ],
            const SizedBox(height: CnSpace.md),
            CnButton.cta(
              label: _value == null || _value == 0 ? 'Request payout' : 'Request ${rwf(_value!)}',
              loading: _busy,
              onPressed: _busy ? null : _send,
            ),
          ],
        ),
      ),
    );
  }
}

/// Opens "Payout method". Saving needs a 6-digit code emailed to the owner.
Future<bool?> showPayoutMethodSheet(BuildContext context, Business shop) =>
    _sheet<bool>(context, _MethodSheet(shop: shop));

class _MethodSheet extends ConsumerStatefulWidget {
  const _MethodSheet({required this.shop});

  final Business shop;

  @override
  ConsumerState<_MethodSheet> createState() => _MethodSheetState();
}

class _MethodSheetState extends ConsumerState<_MethodSheet> {
  late String _method;
  late String _provider;
  final _phone = TextEditingController();
  final _accountName = TextEditingController();
  final _bank = TextEditingController();
  final _holder = TextEditingController();
  final _account = TextEditingController();
  final _swift = TextEditingController();
  final _code = TextEditingController();
  bool _submitted = false;
  bool _codeSent = false;
  bool _busy = false;
  String? _problem;
  String? _notice;

  @override
  void initState() {
    super.initState();
    final i = widget.shop.payoutInfo ?? const <String, dynamic>{};
    String t(String k) => '${i[k] ?? ''}'.trim();
    final dest = destinationOf(i);
    _method = dest?.method ?? (t('preferredMethod') == 'bank' ? 'bank' : 'mobile');
    _provider = t('mobileProvider').toUpperCase() == 'AIRTEL' ? 'Airtel' : 'MTN';
    final p = normalizeRwandaMobile(t('mobilePhone'));
    _phone.text = p == null ? t('mobilePhone') : '${p.substring(3, 6)} ${p.substring(6, 9)} ${p.substring(9)}';
    _accountName.text = t('mobileAccountName');
    _bank.text = t('bankName');
    _holder.text = t('accountHolder');
    _account.text = t('accountNumber');
    _swift.text = t('swiftCode');
  }

  @override
  void dispose() {
    for (final c in [_phone, _accountName, _bank, _holder, _account, _swift, _code]) {
      c.dispose();
    }
    super.dispose();
  }

  ({String? provider, String? phone, String? name, String? bank, String? holder, String? account}) get _errors =>
      payoutFormProblems(
        method: _method,
        phone: _phone.text,
        name: _accountName.text,
        bankName: _bank.text,
        holder: _holder.text,
        account: _account.text,
        phoneOk: isRwandaMobile(_phone.text),
      );

  bool get _valid {
    final e = _errors;
    return e.phone == null && e.name == null && e.bank == null && e.holder == null && e.account == null;
  }

  Future<void> _requestCode() async {
    setState(() {
      _submitted = true;
      _problem = null;
    });
    if (!_valid) return;
    setState(() => _busy = true);
    try {
      await ApiClient.instance.post(AppEndpoints.requestSensitiveChangeOtp, data: {'changeType': 'payout settings'});
      if (mounted) {
        setState(() {
          _codeSent = true;
          _notice = 'We emailed you a 6-digit code. Enter it to save.';
        });
      }
    } on DioException catch (e) {
      if (mounted) setState(() => _problem = ApiException.fromDioError(e).message);
    } catch (_) {
      if (mounted) setState(() => _problem = "We couldn't send the code. Please try again.");
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    final code = _code.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      setState(() => _problem = 'Enter the 6-digit code from your email.');
      return;
    }
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      await ApiClient.instance.post(AppEndpoints.verifySensitiveChangeOtp, data: {'otp': code});
      // Keep the other method's saved details; change only what this form edits.
      final info = Map<String, dynamic>.from(widget.shop.payoutInfo ?? const {});
      info['preferredMethod'] = _method;
      if (_method == 'mobile') {
        info['mobileProvider'] = _provider;
        info['mobilePhone'] = toInternationalRwandaMobile(_phone.text) ?? _phone.text.trim();
        info['mobileAccountName'] = _accountName.text.trim();
      } else {
        info['bankName'] = _bank.text.trim();
        info['accountHolder'] = _holder.text.trim();
        info['accountNumber'] = _account.text.trim();
        info['swiftCode'] = _swift.text.trim();
      }
      await ApiClient.instance.put(AppEndpoints.businessById(widget.shop.id), data: {'payoutInfo': info});
      ref.invalidate(myBusinessesProvider);
      HapticFeedback.heavyImpact();
      if (mounted) Navigator.pop(context, true);
    } on DioException catch (e) {
      // The server's own words: a wrong or expired code, a bad number.
      if (mounted) setState(() => _problem = ApiException.fromDioError(e).message);
    } catch (_) {
      if (mounted) setState(() => _problem = "We couldn't save your payout details. Please try again.");
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = _submitted ? _errors : (provider: null, phone: null, name: null, bank: null, holder: null, account: null);
    return SafeArea(
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(CnSpace.margin, 0, CnSpace.margin, CnSpace.md + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('PAYOUT METHOD', style: CnText.headlineLg.copyWith(color: CnColors.primary)),
            const SizedBox(height: 4),
            Text('Where ChopNow sends your money. To keep it safe, changes need a code we email to you.',
                style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
            const SizedBox(height: CnSpace.md),
            Row(
              children: [
                Expanded(child: _Choice(label: 'Mobile Money', on: _method == 'mobile', onTap: _codeSent ? null : () => setState(() => _method = 'mobile'))),
                const SizedBox(width: 10),
                Expanded(child: _Choice(label: 'Bank', on: _method == 'bank', onTap: _codeSent ? null : () => setState(() => _method = 'bank'))),
              ],
            ),
            const SizedBox(height: CnSpace.md),
            if (_method == 'mobile') ...[
              Row(
                children: [
                  Expanded(child: _Choice(label: 'MTN MoMo', on: _provider == 'MTN', onTap: _codeSent ? null : () => setState(() => _provider = 'MTN'))),
                  const SizedBox(width: 10),
                  Expanded(child: _Choice(label: 'Airtel Money', on: _provider == 'Airtel', onTap: _codeSent ? null : () => setState(() => _provider = 'Airtel'))),
                ],
              ),
              const SizedBox(height: CnSpace.md),
              Text('Mobile money number', style: CnText.labelLg.copyWith(color: CnColors.onSurface)),
              const SizedBox(height: 6),
              IgnorePointer(ignoring: _codeSent, child: CnPhoneInput(controller: _phone, hint: '788 123 456', errorText: e.phone)),
              const SizedBox(height: CnSpace.md),
              CnTextField(
                label: 'Name the number is registered in',
                controller: _accountName,
                hint: 'e.g. Brioche Artisan Bakery Ltd',
                style: CnFieldStyle.card,
                height: 56,
                leadingIcon: Symbols.person,
                capitalization: TextCapitalization.words,
                errorText: e.name,
                enabled: !_codeSent,
                onChanged: (_) => setState(() {}),
              ),
            ] else ...[
              CnTextField(
                label: 'Bank name',
                controller: _bank,
                hint: 'e.g. Bank of Kigali',
                style: CnFieldStyle.card,
                height: 56,
                leadingIcon: Symbols.account_balance,
                capitalization: TextCapitalization.words,
                errorText: e.bank,
                enabled: !_codeSent,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: CnSpace.md),
              CnTextField(
                label: 'Account holder',
                controller: _holder,
                style: CnFieldStyle.card,
                height: 56,
                leadingIcon: Symbols.person,
                capitalization: TextCapitalization.words,
                errorText: e.holder,
                enabled: !_codeSent,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: CnSpace.md),
              CnTextField(
                label: 'Account number',
                controller: _account,
                style: CnFieldStyle.card,
                height: 56,
                leadingIcon: Symbols.pin,
                keyboardType: TextInputType.number,
                errorText: e.account,
                enabled: !_codeSent,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: CnSpace.md),
              CnTextField(
                label: 'SWIFT code (optional)',
                controller: _swift,
                style: CnFieldStyle.card,
                height: 56,
                capitalization: TextCapitalization.characters,
                enabled: !_codeSent,
              ),
            ],
            if (_codeSent) ...[
              const SizedBox(height: CnSpace.lg),
              if (_notice != null) CnBanner.success(_notice!),
              const SizedBox(height: CnSpace.md),
              Text('6-digit code', style: CnText.labelLg.copyWith(color: CnColors.onSurface)),
              const SizedBox(height: 8),
              CnCodeInput(controller: _code, autofocus: false, hasError: _problem != null, enabled: !_busy, onChanged: (_) => setState(() => _problem = null)),
            ],
            if (_problem != null) ...[
              const SizedBox(height: 12),
              CnBanner.error(_problem!),
            ],
            const SizedBox(height: CnSpace.md),
            CnButton.cta(
              label: _codeSent ? 'Save payout method' : 'Send me a code',
              loading: _busy,
              onPressed: _busy ? null : (_codeSent ? _save : _requestCode),
            ),
            if (_codeSent)
              Center(child: CnButton.text(label: 'Send the code again', expand: false, onPressed: _busy ? null : _requestCode)),
          ],
        ),
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({required this.label, required this.on, required this.onTap});

  final String label;
  final bool on;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: on,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            constraints: const BoxConstraints(minHeight: 48),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: on ? CnColors.forest : CnColors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(CnRadius.full),
              border: Border.all(color: on ? CnColors.forest : CnColors.outlineVariant),
            ),
            child: Text(label,
                textAlign: TextAlign.center,
                style: CnText.labelMd.copyWith(color: on ? CnColors.onPrimary : (onTap == null ? CnColors.outline : CnColors.primary))),
          ),
        ),
      );
}
