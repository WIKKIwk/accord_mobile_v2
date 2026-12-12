import 'package:flutter/widgets.dart';

import '../../../core/api/mobile_api.dart';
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
    return SupplierItemsPage.assigned(
      key: ValueKey(supplierRef),
      loadItems: _loadItems,
      onRemove: (item) => MobileApi.instance.adminRemoveSupplierItem(
        ref: supplierRef,
        itemCode: item.code,
      ),
    );
  }
}
