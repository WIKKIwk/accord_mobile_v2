import 'package:flutter/material.dart';

Future<String?> pickPreparationCuttingWarehouse(
    BuildContext context, List<String> warehouses) async {
  if (warehouses.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Tayyor rulonlar uchun ombor biriktirilmagan.')));
    return null;
  }
  if (warehouses.length == 1) return warehouses.single;
  return showDialog<String>(
    context: context,
    builder: (dialogContext) => SimpleDialog(
      title: const Text('Tayyor rulonlar ombori'),
      children: [
        for (final warehouse in warehouses)
          SimpleDialogOption(
            onPressed: () => Navigator.pop(dialogContext, warehouse),
            child: Text(warehouse),
          ),
      ],
    ),
  );
}
