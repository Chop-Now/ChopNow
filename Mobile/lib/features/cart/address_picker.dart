import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/models/user_model.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/providers/fulfillment_provider.dart';
import '../../ui/widgets/cn_sheet.dart';
import '../profile/addresses_screen.dart';

/// Picking, editing and adding a delivery address without leaving the cart or
/// checkout. The choice is for THIS order only: it is kept in
/// [selectedAddressIdProvider] and never changes the default address.

const _addNew = '__add_new__';

String _line(UserAddress a) =>
    a.street + (a.city != null && a.city!.isNotEmpty ? ', ${a.city}' : '');

Future<String?> _showList(
  BuildContext context, {
  required String title,
  required List<UserAddress> addresses,
  required String? selectedId,
  required bool allowAdd,
}) {
  return showCnSheet<String>(
    context,
    title: title,
    builder: (ctx) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final a in addresses) ...[
          CnOptionTile(
            label: a.isDefault ? '${a.label} · Default' : a.label,
            subtitle: _line(a),
            selected: a.id == selectedId,
            radio: selectedId != null,
            leading: Symbols.location_on,
            onTap: a.id == null ? null : () => Navigator.of(ctx).pop(a.id),
          ),
          const SizedBox(height: 10),
        ],
        if (allowAdd)
          CnOptionTile(
            label: 'Add a new address',
            radio: false,
            leading: Symbols.add_location_alt,
            onTap: () => Navigator.of(ctx).pop(_addNew),
          ),
      ],
    ),
  );
}

/// Opens the add form; when a new address was saved it becomes the one used for
/// this order.
Future<void> addDeliveryAddress(BuildContext context, WidgetRef ref) async {
  final before = {
    for (final a in ref.read(currentUserProvider)?.addresses ?? const <UserAddress>[])
      if (a.id != null) a.id!
  };
  await showAddressSheet(context, ref);
  if (!context.mounted) return;
  final added = (ref.read(currentUserProvider)?.addresses ?? const <UserAddress>[])
      .where((a) => a.id != null && !before.contains(a.id))
      .toList();
  if (added.isNotEmpty) {
    ref.read(selectedAddressIdProvider.notifier).state = added.last.id;
  }
}

/// "Which address should this order go to?" Tapping a row selects it for this
/// order; the last row adds a new one.
Future<void> chooseDeliveryAddress(BuildContext context, WidgetRef ref) async {
  final addresses = ref.read(currentUserProvider)?.addresses ?? const <UserAddress>[];
  if (addresses.isEmpty) {
    await addDeliveryAddress(context, ref);
    return;
  }
  final current =
      resolveDeliveryAddress(addresses, ref.read(selectedAddressIdProvider));
  final picked = await _showList(
    context,
    title: 'Deliver to',
    addresses: addresses,
    selectedId: current?.id,
    allowAdd: true,
  );
  if (picked == null || !context.mounted) return;
  if (picked == _addNew) {
    await addDeliveryAddress(context, ref);
  } else {
    ref.read(selectedAddressIdProvider.notifier).state = picked;
  }
}

/// "Which address do you want to edit?" With one saved address it opens that
/// address's form straight away.
Future<void> editDeliveryAddress(BuildContext context, WidgetRef ref) async {
  final addresses = ref.read(currentUserProvider)?.addresses ?? const <UserAddress>[];
  if (addresses.isEmpty) {
    await addDeliveryAddress(context, ref);
    return;
  }
  UserAddress? target;
  if (addresses.length == 1) {
    target = addresses.first;
  } else {
    final picked = await _showList(
      context,
      title: 'Edit which address?',
      addresses: addresses,
      selectedId: null,
      allowAdd: false,
    );
    if (picked == null || !context.mounted) return;
    target = addresses.where((a) => a.id == picked).firstOrNull;
  }
  if (target == null || !context.mounted) return;
  await showAddressSheet(context, ref, existing: target);
}
