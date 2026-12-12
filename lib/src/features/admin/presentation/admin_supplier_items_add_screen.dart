import 'package:flutter/material.dart';

import '../../../core/api/mobile_api.dart';
import '../../../core/localization/app_localizations.dart';
import '../../shared/models/app_models.dart';
import 'widgets/supplier_items_page.dart';

class AdminSupplierItemsAddScreen extends StatelessWidget {
  const AdminSupplierItemsAddScreen({super.key, required this.supplierRef});

  final String supplierRef;

  Future<List<SupplierItem>> _loadItems() async {
    final detail = await MobileApi.instance.adminSupplierDetail(supplierRef);
    final items = await MobileApi.instance.adminItems();
    final assignedCodes = detail.assignedItems.map((item) => item.code).toSet();
    return items.where((item) => !assignedCodes.contains(item.code)).toList();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SupplierItemsPage(
      key: ValueKey(supplierRef),
      title: l10n.adminText('supplier_items.add_title'),
      emptyText: l10n.adminText('supplier_items.empty_available'),
      actionIcon: Icons.add_rounded,
      confirmTitle: l10n.adminText('supplier_items.add_title'),
      confirmMessage: (item) => l10n.adminText(
        'supplier_items.add_message',
        values: {'item': item.name},
      ),
      loadItems: _loadItems,
      onConfirmed: (item) => MobileApi.instance.adminAssignSupplierItem(
        ref: supplierRef,
        itemCode: item.code,
      ),
    );
  }
}
