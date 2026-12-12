import 'package:accord_mobile_v2/src/features/catalog/logic/item_option_order.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('supplier items sort by name, then by code, ignoring case', () {
    SupplierItem item(String name, String code) =>
        SupplierItem(code: code, name: name, uom: '', warehouse: '');
    final items = [item('B', '1'), item('A', 'Z'), item('a', 'b')]
      ..sort(compareSupplierItemsByName);
    expect(items.map((v) => v.code), ['b', 'Z', '1']);
  });

  test('customer priority only breaks a name tie before the item code', () {
    CustomerItemOption option(String item, String buyer, String code) =>
        CustomerItemOption.fromJson({
          'item_name': item,
          'customer_name': buyer,
          'item_code': code,
        });
    final items = [
      option('Beta', 'Aziz', '0'),
      option('Alpha', ' Saidamin ', '1'),
      option('alpha', 'Zafar', 'C'),
      option('Alpha', 'zafar', 'b'),
    ]..sort(compareCustomerItemOptionsByName);
    expect(items.map((v) => v.itemCode), ['b', 'C', '1', '0']);
    expect(
        compareCustomerItemOptionsByName(
            items.first, option('ALPHA', 'Zafar', 'B')),
        0);
  });
}
