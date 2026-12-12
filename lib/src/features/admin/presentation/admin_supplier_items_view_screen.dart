import 'package:flutter/material.dart';

import '../../../core/api/mobile_api.dart';
import '../../../core/localization/app_localizations.dart';
import '../../shared/models/app_models.dart';
import 'widgets/supplier_items_page.dart';

class AdminSupplierItemsViewScreen extends StatelessWidget {
  const AdminSupplierItemsViewScreen({super.key, required this.supplierRef});

  final String supplierRef;

  Future<List<SupplierItem>> _loadItems() async {
    await MobileApi.instance.adminSupplierDetail(supplierRef);
    return MobileApi.instance.adminAssignedSupplierItems(supplierRef);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SupplierItemsPage(
      key: ValueKey(supplierRef),
      title: l10n.adminText('supplier_items.view_title'),
      emptyText: l10n.adminText('supplier_items.empty_assigned'),
      actionIcon: Icons.remove_rounded,
      confirmTitle: l10n.adminText('supplier_items.remove_title'),
      confirmMessage: (item) => l10n.adminText(
        'supplier_items.remove_message',
        values: {'item': item.name},
      ),
      loadItems: _loadItems,
      onConfirmed: (item) => MobileApi.instance.adminRemoveSupplierItem(
        ref: supplierRef,
        itemCode: item.code,
      ),
    );
  }
}
