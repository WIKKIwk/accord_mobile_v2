import 'package:flutter/material.dart';

import '../../../admin/presentation/widgets/admin_warehouse_picker_sheet.dart';

Future<String?> pickPreparationCuttingWarehouse(
    BuildContext context, List<String> warehouses) async {
  if (warehouses.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Tayyor rulonlar uchun ombor biriktirilmagan.')));
    return null;
  }
  if (warehouses.length == 1) return warehouses.single;
  return showAdminWarehousePicker(
    context,
    available: warehouses,
    title: 'Tayyor rulonlar ombori',
    confirmSelection: false,
  );
}
