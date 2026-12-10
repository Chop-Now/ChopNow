import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_endpoints.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/models/business_model.dart';
import '../../../core/providers/business_provider.dart';
import '../../../ui/cn_tokens.dart';
import '../../../ui/widgets/cn_banner.dart';
import '../../../ui/widgets/cn_button.dart';
import '../../../ui/widgets/cn_sheet.dart';
import '../../../ui/widgets/cn_switch.dart';

const _weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday'
];

/// "08:00" must be before "20:00". Null when the pair is fine.
String? hoursProblem(String? from, String? to) {
  if (from == null || to == null) return 'Set both times.';
  final f = _mins(from), t = _mins(to);
  if (f < 0 || t < 0) return 'Set both times.';
  if (t <= f) return 'Closing time must be after opening time.';
  return null;
}

int _mins(String hhmm) {
  final p = hhmm.split(':');
  if (p.length < 2) return -1;
  final h = int.tryParse(p[0]), m = int.tryParse(p[1]);
  return (h == null || m == null) ? -1 : h * 60 + m;
}

/// Stitch flow 9B "Store Controls": the shop's weekly opening hours. The
/// dashboard says "Store Open" or "Closed" from these.
Future<void> showStoreHoursSheet(BuildContext context, Business shop) {
  return showCnSheet<void>(
    context,
    title: 'Store controls',
    builder: (_) => _HoursSheet(shop: shop),
  );
}

class _Day {
  _Day(this.name, {this.open = true, this.from = '08:00', this.to = '20:00'});

  final String name;
  bool open;
  String? from;
  String? to;
}

class _HoursSheet extends ConsumerStatefulWidget {
  const _HoursSheet({required this.shop});

  final Business shop;

  @override
  ConsumerState<_HoursSheet> createState() => _HoursSheetState();
}

class _HoursSheetState extends ConsumerState<_HoursSheet> {
  late final List<_Day> _days;
  bool _busy = false;
  String? _problem;
  late bool _accepting;
  bool _pausing = false;

  @override
  void initState() {
    super.initState();
    _accepting = widget.shop.acceptingOrders;
    final byDay = {for (final h in widget.shop.hours) h.day: h};
    _days = [
      for (final d in _weekdays)
        if (byDay[d] != null)
          _Day(d,
              open: !byDay[d]!.closed, from: byDay[d]!.from, to: byDay[d]!.to)
        else
          _Day(d, open: widget.shop.hours.isEmpty),
    ];
  }

  Future<void> _pick(_Day d, bool from) async {
    final current = (from ? d.from : d.to) ?? (from ? '08:00' : '20:00');
    final parts = current.split(':');
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
          hour: int.tryParse(parts[0]) ?? 8,
          minute: int.tryParse(parts[1]) ?? 0),
    );
    if (t == null) return;
    final text =
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    setState(() {
      if (from) {
        d.from = text;
      } else {
        d.to = text;
      }
    });
  }

  /// The pause switch takes effect at once (a shop that is out of food should not have
  /// to remember to press Save), and is undone again if the server says no.
  Future<void> _setAccepting(bool value) async {
    if (_pausing) return;
    // Pausing stops every new order at once, so a stray tap must not do it.
    if (!value) {
      final ok = await showCnConfirm(context,
          title: 'Pause new orders?',
          message:
              'Customers will still see your shop but cannot order until you turn this back on. Orders already placed are not affected.',
          cancelLabel: 'Keep taking orders',
          confirmLabel: 'Pause orders');
      if (!ok || !mounted) return;
    }
    setState(() {
      _pausing = true;
      _accepting = value;
      _problem = null;
    });
    try {
      await ApiClient.instance.put(AppEndpoints.businessById(widget.shop.id),
          data: {'acceptingOrders': value});
      ref.invalidate(myBusinessesProvider);
    } on DioException catch (e) {
      if (mounted) {
        setState(() {
          _accepting = !value;
          _problem = ApiException.fromDioError(e).message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _accepting = !value;
          _problem = "We couldn't change that. Please try again.";
        });
      }
    } finally {
      if (mounted) setState(() => _pausing = false);
    }
  }

  Future<void> _save() async {
    for (final d in _days) {
      if (!d.open) continue;
      final p = hoursProblem(d.from, d.to);
      if (p != null) {
        setState(() => _problem = '${d.name}: $p');
        return;
      }
    }
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      await ApiClient.instance
          .put(AppEndpoints.businessById(widget.shop.id), data: {
        'businessHours': [
          for (final d in _days)
            d.open
                ? {'day': d.name, 'from': d.from, 'to': d.to, 'closed': false}
                : {'day': d.name, 'closed': true},
        ],
      });
      ref.invalidate(myBusinessesProvider);
      if (mounted) Navigator.pop(context);
    } on DioException catch (e) {
      if (mounted) {
        setState(() => _problem = ApiException.fromDioError(e).message);
      }
    } catch (_) {
      if (mounted) {
        setState(
            () => _problem = "We couldn't save your hours. Please try again.");
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          decoration: BoxDecoration(
            color: CnColors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(CnRadius.md),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Take new orders',
                        style: CnText.titleSm
                            .copyWith(color: CnColors.primaryContainer)),
                    const SizedBox(height: 2),
                    Text(
                      _accepting
                          ? 'Customers can order from you.'
                          : 'Paused: customers can see your shop but cannot order. Orders already placed are not affected.',
                      style: CnText.bodyMd
                          .copyWith(color: CnColors.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              CnSwitch(
                value: _accepting,
                label: 'Take new orders',
                onChanged: _pausing ? null : _setAccepting,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
            'Set the hours customers see. Your dashboard shows Open or Closed from these.',
            style: CnText.bodyMd.copyWith(color: CnColors.onSurfaceVariant)),
        const SizedBox(height: 12),
        for (final d in _days)
          Container(
            constraints: const BoxConstraints(minHeight: 52),
            padding: const EdgeInsets.symmetric(vertical: 4),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: CnColors.hairline)),
            ),
            child: Row(
              children: [
                // Three letters so no day breaks across two lines; a screen
                // reader still hears the whole name.
                SizedBox(
                  width: 52,
                  child: Semantics(
                    label: d.name,
                    excludeSemantics: true,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(d.name.substring(0, 3),
                          maxLines: 1,
                          style: CnText.titleSm
                              .copyWith(color: CnColors.primaryContainer)),
                    ),
                  ),
                ),
                if (d.open) ...[
                  Expanded(
                      child: _TimeChip(
                          label: d.from ?? 'Set', onTap: () => _pick(d, true))),
                  const SizedBox(width: 6),
                  Expanded(
                      child: _TimeChip(
                          label: d.to ?? 'Set', onTap: () => _pick(d, false))),
                ] else
                  Expanded(
                    child: Text('Closed',
                        style: CnText.bodyMd
                            .copyWith(color: CnColors.onSurfaceVariant)),
                  ),
                Semantics(
                  label: '${d.name} open',
                  toggled: d.open,
                  child: Switch.adaptive(
                    value: d.open,
                    onChanged: (v) => setState(() => d.open = v),
                    activeThumbColor: CnColors.secondaryContainer,
                    activeTrackColor: CnColors.primaryContainer,
                    inactiveThumbColor: Colors.white,
                    inactiveTrackColor: CnColors.outlineVariant,
                  ),
                ),
              ],
            ),
          ),
        if (_problem != null) ...[
          const SizedBox(height: 8),
          CnBanner.error(_problem!),
        ],
        const SizedBox(height: 16),
        CnButton.dark(
          label: 'Save hours',
          loading: _busy,
          onPressed: _busy ? null : _save,
        ),
      ],
    );
  }
}

class _TimeChip extends StatelessWidget {
  const _TimeChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Time $label',
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44, minWidth: 64),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: CnColors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(CnRadius.full),
            ),
            child: Text(label,
                style:
                    CnText.labelMd.copyWith(color: CnColors.primaryContainer)),
          ),
        ),
      );
}
