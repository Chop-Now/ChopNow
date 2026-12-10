import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_endpoints.dart';
import '../../../core/models/listing_model.dart';
import '../../../core/providers/vendor_provider.dart';
import '../../../core/utils/vendor_dashboard.dart' show kigaliTime;
import '../../../core/utils/vendor_listing.dart';
import '../../../ui/cn_tokens.dart';
import '../../../ui/widgets/cn_banner.dart';
import '../../../ui/widgets/cn_button.dart';
import '../../../ui/widgets/cn_image.dart';
import '../../../ui/widgets/cn_text_field.dart';
import '../../profile/account_kit.dart';
import 'listing_form_kit.dart';
import 'listing_form_state.dart';
import '../../../ui/widgets/cn_sheet.dart';

/// Loads one of the shop's listings: from the list when it is there, else
/// from the server.
final vendorListingProvider = FutureProvider.family<Map<String, dynamic>?, String>((ref, id) async {
  final all = await ref.watch(vendorListingsProvider.future);
  for (final l in all) {
    if ('${l['_id']}' == id) return l;
  }
  try {
    final res = await ApiClient.instance.get(AppEndpoints.listingById(id));
    return res.data is Map ? Map<String, dynamic>.from(res.data as Map) : null;
  } catch (_) {
    return null;
  }
});

/// Stitch flow 9B: Edit listing, and "Relist" for a sold-out or expired batch.
class EditListingScreen extends ConsumerWidget {
  const EditListingScreen({super.key, required this.listingId, this.relist = false, this.clock = DateTime.now});

  final String listingId;
  final bool relist;
  final DateTime Function() clock;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(vendorListingProvider(listingId));
    return Scaffold(
      backgroundColor: Colors.white,
      // The shop's listings are re-read in the background (new order, 45 s
      // poll). A reload must not swap the form for a spinner: that rebuilt it
      // and threw away what the person had typed (stock, window, price).
      body: async.when(
        skipLoadingOnReload: true,
        skipError: true,
        loading: () => const Column(children: [
          AccountTopBar(title: 'Edit Listing', fallback: '/business/listings'),
          Expanded(child: Center(child: CircularProgressIndicator(color: CnColors.primaryContainer))),
        ]),
        error: (_, __) => _Missing(onRetry: () => ref.invalidate(vendorListingProvider(listingId))),
        data: (l) => l == null
            ? _Missing(onRetry: () => ref.invalidate(vendorListingProvider(listingId)))
            : _EditForm(listing: l, relist: relist, clock: clock),
      ),
    );
  }
}

class _Missing extends StatelessWidget {
  const _Missing({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          const AccountTopBar(title: 'Edit Listing', fallback: '/business/listings'),
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(CnSpace.margin),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Symbols.inventory_2, size: 48, color: CnColors.outline),
                    const SizedBox(height: 12),
                    Text("We couldn't find this listing",
                        textAlign: TextAlign.center, style: CnText.headlineMd.copyWith(color: CnColors.primary)),
                    const SizedBox(height: 16),
                    CnButton.filled(label: 'Try again', expand: false, onPressed: onRetry),
                    CnButton.text(label: 'Back to listings', onPressed: () => context.go('/business/listings')),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
}

class _EditForm extends ConsumerStatefulWidget {
  const _EditForm({required this.listing, required this.relist, required this.clock});

  final Map<String, dynamic> listing;
  final bool relist;
  final DateTime Function() clock;

  @override
  ConsumerState<_EditForm> createState() => _EditFormState();
}

class _EditFormState extends ConsumerState<_EditForm> {
  late final TextEditingController _name;
  late final TextEditingController _description;
  late final TextEditingController _original;
  late final TextEditingController _offer;
  late int _stock;
  late bool _soldOut;
  late bool _paused;
  late bool _delivery;
  late DateTime _day;
  late DateTime _endDay;
  late TimeOfDayLite _from;
  late TimeOfDayLite _to;
  bool _windowTouched = false;
  TakenPhoto? _photo;
  bool _busy = false;
  bool _submitted = false;
  String? _problem;

  String get _id => '${widget.listing['_id']}';
  String get _status => statusOf(widget.listing);
  bool get _isDraft => _status == 'draft';

  @override
  void initState() {
    super.initState();
    final l = widget.listing;
    _name = TextEditingController(text: '${l['title']}');
    _description = TextEditingController(text: '${l['description'] ?? ''}');
    _original = TextEditingController(text: '${originalPriceOf(l).round()}');
    _offer = TextEditingController(text: '${offerPriceOf(l).round()}');
    _stock = widget.relist ? 0 : stockOf(l);
    _soldOut = !widget.relist && _status == 'sold_out';
    _paused = !widget.relist && _status == 'inactive';
    _delivery = '${l['fulfillment']}' == 'delivery';
    final now = widget.clock();
    final until = closesAt(l), from = opensAt(l);
    if (widget.relist || until == null || from == null) {
      final w = defaultWindow(now);
      _day = defaultStartDay(now, w.to);
      _endDay = _day;
      _from = w.from;
      _to = w.to;
      _windowTouched = widget.relist;
    } else {
      final f = kigaliTime(from), u = kigaliTime(until);
      _day = from;
      _endDay = until;
      _from = TimeOfDayLite(f.hour, f.minute);
      _to = TimeOfDayLite(u.hour, u.minute);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _original.dispose();
    _offer.dispose();
    super.dispose();
  }

  Future<void> _takePhoto() async {
    try {
      final shot = await ref.read(listingPhotoTakerProvider)();
      if (shot != null && mounted) setState(() => _photo = shot);
    } catch (_) {
      if (mounted) {
        setState(() => _problem =
            "We couldn't open the camera. Allow camera access for ChopNow in your phone's settings and try again.");
      }
    }
  }

  Future<void> _editWindow() async {
    final r = await showCnSheet<({DateTime day, DateTime endDay, TimeOfDayLite from, TimeOfDayLite to})>(
      context,
      title: 'When is it available?',
      builder: (_) => _WindowSheet(day: _day, endDay: _endDay, from: _from, to: _to, clock: widget.clock),
    );
    if (r != null && mounted) {
      setState(() {
        _day = r.day;
        _endDay = r.endDay;
        _from = r.from;
        _to = r.to;
        _windowTouched = true;
        _problem = null;
      });
    }
  }

  Future<void> _save({bool publish = false}) async {
    setState(() {
      _submitted = true;
      _problem = null;
    });
    final p = step1Problems(
      hasPhoto: true,
      name: _name.text,
      category: '${widget.listing['category']}',
      description: '${widget.listing['description'] ?? 'ok ok ok ok ok'}',
      original: _original.text,
      offer: _offer.text,
      stock: _stock < 1 ? '1' : '$_stock',
    );
    if (p.name != null || p.original != null || p.offer != null) return;
    final relisting = widget.relist;
    if ((relisting || publish) && _stock < 1) {
      setState(() => _problem = 'Set how many you have left (at least 1).');
      return;
    }
    final w = pickupWindowFor(_day, _from, _to, endDay: _endDay);
    if (_windowTouched || publish) {
      final issue = windowProblem(w.from, w.until, widget.clock());
      if (issue != null) {
        setState(() => _problem = issue);
        return;
      }
    }

    // Which status the listing ends up with.
    String status;
    if (publish || relisting) {
      status = 'active';
    } else if (_isDraft) {
      status = 'draft';
    } else if (_paused) {
      status = 'inactive';
    } else if (_soldOut || _stock <= 0) {
      status = 'sold_out';
    } else {
      status = 'active';
    }

    setState(() => _busy = true);
    try {
      final service = ref.read(listingServiceProvider);
      if (_photo != null) await service.replacePhoto(_id, _photo!.path);
      await service.update(_id, {
        'title': _name.text.trim(),
        if (_description.text.trim().isNotEmpty) 'description': _description.text.trim(),
        'pricing': {
          'price': int.parse(_offer.text.replaceAll(RegExp(r'[ ,]'), '')),
          'originalPrice': int.parse(_original.text.replaceAll(RegExp(r'[ ,]'), '')),
        },
        'inventory': {'quantity': _stock},
        if (_windowTouched || publish)
          'timeWindow': {
            'availableFrom': w.from.toUtc().toIso8601String(),
            'availableUntil': w.until.toUtc().toIso8601String(),
          },
        'fulfillment': _delivery ? 'delivery' : 'pickup',
        'status': status,
      });
      ref.invalidate(vendorListingsProvider);
      HapticFeedback.mediumImpact();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(publish
            ? 'Listing published'
            : relisting
                ? 'Listing is live again'
                : 'Changes saved'),
        behavior: SnackBarBehavior.floating,
      ));
      context.go('/business/listings');
    } on ListingSaveException catch (e) {
      if (mounted) setState(() => _problem = e.message);
    } catch (_) {
      if (mounted) setState(() => _problem = "We couldn't save your changes. Please try again.");
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final yes = await showCnConfirm(
      context,
      title: 'DELETE THIS LISTING?',
      message: 'It will be removed from customer discovery. Orders already placed still need to be fulfilled. This cannot be undone.',
      cancelLabel: 'Keep listing',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (yes != true || !mounted) return;
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      await ref.read(listingServiceProvider).delete(_id);
      ref.invalidate(vendorListingsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Listing deleted'),
        behavior: SnackBarBehavior.floating,
      ));
      context.go('/business/listings');
    } on ListingSaveException catch (e) {
      if (mounted) setState(() => _problem = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.listing;
    final now = widget.clock();
    final original = int.tryParse(_original.text.replaceAll(RegExp(r'[ ,]'), '')) ?? 0;
    final offer = int.tryParse(_offer.text.replaceAll(RegExp(r'[ ,]'), '')) ?? 0;
    final off = discountPercent(original, offer);
    final unit = '${(l['inventory'] is Map ? (l['inventory'] as Map)['unit'] : null) ?? 'item'}';
    final plain = unit == 'item' || unit == 'items';
    final w = pickupWindowFor(_day, _from, _to, endDay: _endDay);
    final p = _submitted
        ? step1Problems(
            hasPhoto: true,
            name: _name.text,
            category: '${l['category']}',
            description: 'ok ok ok ok ok',
            original: _original.text,
            offer: _offer.text,
            stock: '1')
        : const ListingFormProblems();
    final relist = widget.relist;
    final live = !_isDraft && !_paused && !_soldOut && !relist;

    final status = _isDraft
        ? 'draft'
        : _paused
            ? 'paused'
            : _soldOut
                ? 'sold_out'
                : 'active';
    void pick(String v) => setState(() {
          _paused = v == 'paused';
          _soldOut = v == 'sold_out';
        });

    return Column(
      children: [
        AccountTopBar(
          title: relist ? 'Relist Listing' : 'Edit Listing',
          fallback: '/business/listings',
        ),
        Expanded(
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(CnSpace.margin, CnSpace.md + 4, CnSpace.margin, CnSpace.xl),
            children: [
              if (relist) ...[
                const CnBanner.success('Put this batch back on sale: say how many you have now and set a new pickup window.'),
                const SizedBox(height: CnSpace.md),
              ],
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(CnRadius.md),
                    child: SizedBox(
                      width: 76,
                      height: 76,
                      child: _photo != null
                          ? Image.file(File(_photo!.path),
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const ColoredBox(
                                  color: CnColors.surfaceContainer,
                                  child: Icon(Symbols.image, color: CnColors.outlineVariant)))
                          : CnImage(Listing.fromJson(l).firstPhoto),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_name.text.trim().isEmpty ? '${l['title']}' : _name.text.trim(),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: CnText.titleSm.copyWith(color: CnColors.primary)),
                        CnInlineLink(
                          label: 'Replace photo',
                          style: CnText.bodySemibold.copyWith(decoration: TextDecoration.underline),
                          onTap: _takePhoto,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: CnSpace.md),
              CnTextField(
                label: 'Product name',
                controller: _name,
                style: CnFieldStyle.card,
                height: 56,
                capitalization: TextCapitalization.sentences,
                errorText: p.name,
                maxLength: 200,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: CnSpace.md),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: CnTextField(
                      label: 'Original (RWF)',
                      controller: _original,
                      style: CnFieldStyle.card,
                      height: 56,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      errorText: p.original,
                      maxLength: 7,
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: CnTextField(
                      label: 'Offer price (RWF)',
                      controller: _offer,
                      style: CnFieldStyle.card,
                      height: 56,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      errorText: p.offer,
                      maxLength: 7,
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
              ),
              if (off != null) ...[
                const SizedBox(height: 8),
                DiscountPill(original: original, offer: offer, unit: unit),
              ],
              const SizedBox(height: CnSpace.md),
              const FormLabel('Description'),
              Container(
                decoration: BoxDecoration(
                  color: CnColors.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(CnRadius.md),
                  border: Border.all(color: CnColors.outlineVariant),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: TextField(
                  controller: _description,
                  minLines: 2,
                  maxLines: 5,
                  maxLength: 500,
                  textCapitalization: TextCapitalization.sentences,
                  style: CnText.bodyLg.copyWith(color: CnColors.onSurface),
                  decoration: InputDecoration(
                    isCollapsed: true,
                    contentPadding: EdgeInsets.zero,
                    counterText: '',
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                    hintText: 'Describe your product',
                    hintStyle: CnText.bodyLg.copyWith(color: CnColors.outline),
                  ),
                ),
              ),
              const SizedBox(height: CnSpace.md),
              const FormLabel('How customers get it'),
              DeliveryOption(
                value: _delivery,
                onChanged: (v) => setState(() => _delivery = v),
              ),
              if (!relist) ...[
                const SizedBox(height: CnSpace.lg),
                Semantics(
                  header: true,
                  child: Text('LISTING STATUS',
                      style: CnText.antonCustom(size: 24, line: 28, color: CnColors.primary)),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    if (_isDraft)
                      ToggleChip(label: 'Draft', on: true, onTap: () {})
                    else ...[
                      ToggleChip(label: 'Active', on: status == 'active', onTap: () => pick('active')),
                      ToggleChip(label: 'Paused', on: status == 'paused', onTap: () => pick('paused')),
                      ToggleChip(label: 'Sold out', on: status == 'sold_out', onTap: () => pick('sold_out')),
                    ],
                  ],
                ),
                if (!_isDraft) ...[
                  const SizedBox(height: 12),
                  _Card(
                    child: Column(
                      children: [
                        _SwitchRow(
                          title: 'Mark as Sold out',
                          sub: 'Shown as sold out',
                          value: _soldOut,
                          onChanged: (v) => setState(() {
                            _soldOut = v;
                            if (v) _paused = false;
                          }),
                        ),
                        const Divider(height: 24, color: CnColors.outlineVariant),
                        _SwitchRow(
                          title: 'Pause listing',
                          sub: 'Hidden from customers',
                          value: _paused,
                          onChanged: (v) => setState(() {
                            _paused = v;
                            if (v) _soldOut = false;
                          }),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
              const SizedBox(height: CnSpace.lg),
              Row(
                children: [
                  Expanded(
                    child: Text('Adjust Available Stock',
                        style: CnText.bodySemibold.copyWith(color: CnColors.primary)),
                  ),
                  const SizedBox(width: 12),
                  QuantityStepper(
                    value: _stock,
                    decreaseLabel: 'Decrease stock',
                    increaseLabel: 'Increase stock',
                    onChanged: (v) => setState(() {
                      _stock = v;
                      if (v > 0 && _status == 'sold_out') _soldOut = false;
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(plain ? 'remaining' : '$unit remaining',
                  style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
              const SizedBox(height: CnSpace.md),
              const FormLabel('Goes live'),
              PickerBox(
                value: '${dayLabel(w.from, now)} · ${kigaliClockUpper(w.from)}',
                icon: Symbols.edit_calendar,
                onTap: _editWindow,
                semanticsLabel: 'Goes live ${dayLabel(w.from, now)} at ${kigaliClockUpper(w.from)}. Edit',
              ),
              const SizedBox(height: CnSpace.md),
              const FormLabel('Ends'),
              PickerBox(
                value: '${dayLabel(w.until, now)} · ${kigaliClockUpper(w.until)}',
                icon: Symbols.edit_calendar,
                onTap: _editWindow,
                semanticsLabel: 'Ends ${dayLabel(w.until, now)} at ${kigaliClockUpper(w.until)}. Edit',
              ),
              const SizedBox(height: 6),
              Text(
                live || _isDraft || _soldOut
                    ? (w.until.isAfter(now)
                        ? 'Closes in ${_dur(w.until.difference(now))} • ${untilLabel(w.until, now)}'
                        : 'This window has ended')
                    : untilLabel(w.until, now),
                style: CnText.labelMd.copyWith(
                    color: w.until.isAfter(now) ? CnColors.onSurfaceVariant : CnColors.error,
                    fontWeight: FontWeight.w400),
              ),
              if (_problem != null) ...[
                const SizedBox(height: CnSpace.md),
                CnBanner.error(_problem!),
              ],
              const SizedBox(height: CnSpace.lg),
              if (_isDraft) ...[
                CnButton.cta(
                  label: 'Publish listing',
                  trailing: Symbols.arrow_forward,
                  loading: _busy,
                  onPressed: _busy ? null : () => _save(publish: true),
                ),
                const SizedBox(height: 10),
                _cream('Save draft', _busy ? null : _save),
              ] else ...[
                CnButton.cta(
                  label: relist ? 'Relist now' : 'Save changes',
                  trailing: Symbols.arrow_forward,
                  loading: _busy,
                  onPressed: _busy ? null : _save,
                ),
                if (!relist) ...[
                  const SizedBox(height: 10),
                  _cream('Relist now', _busy ? null : () => context.push('/business/listings/$_id/edit?relist=1')),
                ],
              ],
              const SizedBox(height: CnSpace.sm),
              Center(
                child: CnInlineLink(
                  label: 'Delete listing',
                  color: CnColors.tertiaryContainer,
                  style: CnText.bodySemibold.copyWith(decoration: TextDecoration.underline),
                  onTap: _busy ? null : _delete,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Deleting will remove this listing from customer discovery. Active orders will still need to be fulfilled.',
                textAlign: TextAlign.center,
                style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _cream(String label, VoidCallback? onTap) => CnButton.filled(
        label: label,
        background: CnColors.surfaceContainerLow,
        foreground: CnColors.primary,
        border: CnColors.outlineVariant,
        shadow: const [],
        onPressed: onTap,
      );
}

String _dur(Duration d) {
  final m = d.inMinutes;
  if (m >= 60 * 24) return '${d.inDays} day${d.inDays == 1 ? '' : 's'}';
  final h = m ~/ 60, r = m % 60;
  if (h == 0) return '${r}m';
  return r == 0 ? '${h}h' : '${h}h ${r}m';
}

class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(CnSpace.md),
        decoration: BoxDecoration(
          color: CnColors.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(CnRadius.md),
          border: Border.all(color: CnColors.outlineVariant),
        ),
        child: child,
      );
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({required this.title, required this.sub, required this.value, required this.onChanged});

  final String title;
  final String sub;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: CnText.bodySemibold.copyWith(color: CnColors.primary)),
                Text(sub,
                    style: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
              ],
            ),
          ),
          Semantics(
            label: title,
            toggled: value,
            child: Switch.adaptive(
              value: value,
              onChanged: onChanged,
              activeThumbColor: CnColors.primaryContainer,
              activeTrackColor: CnColors.secondaryContainer,
            ),
          ),
        ],
      );
}

class _WindowSheet extends StatefulWidget {
  const _WindowSheet({required this.day, required this.endDay, required this.from, required this.to, required this.clock});

  final DateTime day;
  final DateTime endDay;
  final TimeOfDayLite from;
  final TimeOfDayLite to;
  final DateTime Function() clock;

  @override
  State<_WindowSheet> createState() => _WindowSheetState();
}

class _WindowSheetState extends State<_WindowSheet> {
  late DateTime _day = widget.day;
  late DateTime _endDay = widget.endDay;
  late TimeOfDayLite _from = widget.from;
  late TimeOfDayLite _to = widget.to;
  String? _problem;

  Future<void> _time(bool from) async {
    final t = await pickTime(context, from ? _from : _to);
    if (t != null) {
      setState(() {
        if (from) {
          _from = t;
        } else {
          _to = t;
        }
        _problem = null;
      });
    }
  }

  DateTime _local(DateTime t) {
    final k = kigaliTime(t);
    return DateTime(k.year, k.month, k.day);
  }

  /// Moving the start past the end drags the end along, so it never comes first.
  Future<void> _pickStart() async {
    final picked = await pickDay(context, widget.clock(), _local(_day), help: 'Day the listing goes live');
    if (picked == null) return;
    setState(() {
      _day = kigaliNoon(picked);
      if (_local(_endDay).isBefore(picked)) _endDay = _day;
      _problem = null;
    });
  }

  Future<void> _pickEnd() async {
    final picked = await pickDay(context, widget.clock(), _local(_endDay), first: _local(_day), help: 'Day the listing ends');
    if (picked == null) return;
    setState(() {
      _endDay = kigaliNoon(picked);
      _problem = null;
    });
  }

  void _done() {
    final w = pickupWindowFor(_day, _from, _to, endDay: _endDay);
    final issue = windowProblem(w.from, w.until, widget.clock());
    if (issue != null) {
      setState(() => _problem = issue);
      return;
    }
    Navigator.pop(context, (day: _day, endDay: _endDay, from: _from, to: _to));
  }

  @override
  Widget build(BuildContext context) {
    final now = widget.clock();
    final w = pickupWindowFor(_day, _from, _to, endDay: _endDay);
    final live = liveForLabel(w.from, w.until);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const FormLabel('Goes live'),
        Row(
          children: [
            Expanded(
              flex: 3,
              child: PickerBox(
                value: dayLabel(w.from, now),
                icon: Symbols.edit_calendar,
                onTap: _pickStart,
                semanticsLabel: 'Start date, ${dayLabel(w.from, now)}. Change day',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: PickerBox(
                value: _from.label,
                icon: Symbols.schedule,
                onTap: () => _time(true),
                semanticsLabel: 'Start time, ${_from.label}',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        const FormLabel('Ends'),
        Row(
          children: [
            Expanded(
              flex: 3,
              child: PickerBox(
                value: dayLabel(w.until, now),
                icon: Symbols.edit_calendar,
                onTap: _pickEnd,
                semanticsLabel: 'End date, ${dayLabel(w.until, now)}. Change day',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: PickerBox(
                value: _to.label,
                icon: Symbols.schedule,
                onTap: () => _time(false),
                semanticsLabel: 'End time, ${_to.label}',
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(live.isEmpty ? 'The end must be after the start.' : live,
            style: CnText.labelMd.copyWith(
                color: live.isEmpty ? CnColors.error : CnColors.onSurfaceVariant, fontWeight: FontWeight.w400)),
        if (_problem != null) ...[
          const SizedBox(height: 12),
          CnBanner.error(_problem!),
        ],
        const SizedBox(height: CnSpace.md),
        CnButton.dark(label: 'Save', onPressed: _done),
      ],
    );
  }
}
