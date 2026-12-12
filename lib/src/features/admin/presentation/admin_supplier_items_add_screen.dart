import 'package:flutter/widgets.dart';

import '../../../core/api/mobile_api.dart';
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
    return SupplierItemsPage.available(
      key: ValueKey(supplierRef),
      loadItems: _loadItems,
      onAssign: (item) => MobileApi.instance.adminAssignSupplierItem(
        ref: supplierRef,
        itemCode: item.code,
      ),
    );
  }
}
