import '../../../core/customer/customer_priority.dart';
import '../../shared/models/app_models.dart';

int compareSupplierItemsByName(SupplierItem left, SupplierItem right) {
  final nameCompare = left.name.toLowerCase().compareTo(
        right.name.toLowerCase(),
      );
  if (nameCompare != 0) {
    return nameCompare;
  }
  return left.code.toLowerCase().compareTo(right.code.toLowerCase());
}

int compareCustomerItemOptionsByName(
  CustomerItemOption left,
  CustomerItemOption right,
) {
  final itemCompare = left.itemName.toLowerCase().compareTo(
        right.itemName.toLowerCase(),
      );
  if (itemCompare != 0) {
    return itemCompare;
  }
  final customerCompare = compareCustomerNamesForDefault(
    left.customerName,
    right.customerName,
  );
  if (customerCompare != 0) {
    return customerCompare;
  }
  return left.itemCode.toLowerCase().compareTo(right.itemCode.toLowerCase());
}
