import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/pickers/searchable_selection_sheet.dart';
import '../../../../core/localization/app_localizations.dart';

Future<String?> showWarehousePicker(
  BuildContext context, {
  required List<String> available,
}) {
  return showModalBottomSheet<String>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _WarehousePickerSheet(available: available),
  );
}

class _WarehousePickerSheet extends StatefulWidget {
  const _WarehousePickerSheet({required this.available});

  final List<String> available;

  @override
  State<_WarehousePickerSheet> createState() =>
      _WarehousePickerSheetState();
}

class _WarehousePickerSheetState
    extends State<_WarehousePickerSheet> {
  String? _selectedWarehouse;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    return SearchableSelectionSheet(
      title: l10n.adminText('warehouse.picker_title'),
      searchKey: const ValueKey('admin-material-warehouses-search'),
      searchHint: l10n.adminText('warehouse.picker_search'),
      emptyText: l10n.adminText('warehouse.picker_empty'),
      heightFactor: 0.72,
      listBottomPadding: 16,
      items: widget.available,
      itemBuilder: (context, warehouse) {
        final selected = _selectedWarehouse == warehouse;
        return ListTile(
          key: ValueKey(
            'admin-material-warehouse-${warehouse.toLowerCase()}',
          ),
          leading: const Icon(Icons.warehouse_outlined),
          title: Text(warehouse),
          selected: selected,
          trailing: Icon(
            selected
                ? Icons.check_circle_rounded
                : Icons.radio_button_unchecked_rounded,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          tileColor: scheme.surfaceContainerHighest,
          selectedTileColor: scheme.primaryContainer,
          onTap: () {
            setState(() => _selectedWarehouse = warehouse);
          },
        );
      },
      confirmButton: FilledButton.icon(
        key: const ValueKey('admin-material-warehouse-confirm'),
        onPressed: _selectedWarehouse == null
            ? null
            : () => Navigator.of(context).pop(_selectedWarehouse),
        icon: const Icon(Icons.check_rounded),
        label: Text(l10n.adminText('action.confirm')),
      ),
    );
  }
}
