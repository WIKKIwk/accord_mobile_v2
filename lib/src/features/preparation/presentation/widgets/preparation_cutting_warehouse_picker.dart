import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/widgets/pickers/m3_picker_sheet.dart';

Future<String?> pickPreparationCuttingWarehouse(
    BuildContext context, List<String> warehouses) async {
  if (warehouses.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Tayyor rulonlar uchun ombor biriktirilmagan.')));
    return null;
  }
  if (warehouses.length == 1) return warehouses.single;
  return showModalBottomSheet<String>(
    context: context,
    isDismissible: true,
    enableDrag: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.32),
    sheetAnimationStyle: kM3PickerSheetAnimation,
    builder: (sheetContext) => M3PickerSheet<String>(
      title: 'Tayyor rulonlar ombori',
      hintText: sheetContext.l10n.adminText('warehouse.picker_search'),
      items: warehouses,
      itemTitle: (warehouse) => warehouse,
      itemSubtitle: (_) => '',
      matchesQuery: (warehouse, query) =>
          warehouse.toLowerCase().contains(query.trim().toLowerCase()),
      onSelected: (warehouse) => Navigator.of(sheetContext).pop(warehouse),
    ),
  );
}
