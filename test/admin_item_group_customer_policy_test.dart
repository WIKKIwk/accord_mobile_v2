import 'package:accord_mobile_v2/src/features/catalog/logic/item_groups.dart';
import 'package:accord_mobile_v2/src/features/catalog/models/item_group_tree_entry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('finished-goods customer rule follows exact parent path', () {
    const groups = [
      ItemGroupTreeEntry(
        name: 'All Item Groups',
        itemGroupName: 'All Item Groups',
        parentItemGroup: '',
        isGroup: true,
      ),
      ItemGroupTreeEntry(
        name: 'Tayyor mahsulot',
        itemGroupName: 'Tayyor mahsulot',
        parentItemGroup: 'All Item Groups',
        isGroup: true,
      ),
      ItemGroupTreeEntry(
        name: 'Paketlar',
        itemGroupName: 'Paketlar',
        parentItemGroup: 'Tayyor mahsulot',
        isGroup: false,
      ),
      ItemGroupTreeEntry(
        name: 'Yarim tayyor mahsulot',
        itemGroupName: 'Yarim tayyor mahsulot',
        parentItemGroup: 'All Item Groups',
        isGroup: false,
      ),
    ];

    expect(itemGroupRequiresCustomer('Tayyor mahsulot', groups), isTrue);
    expect(itemGroupRequiresCustomer('Paketlar', groups), isTrue);
    expect(
      itemGroupRequiresCustomer('Yarim tayyor mahsulot', groups),
      isFalse,
    );
  });

  test('customer rule terminates safely on cyclic group data', () {
    const groups = [
      ItemGroupTreeEntry(
        name: 'A',
        itemGroupName: 'A',
        parentItemGroup: 'B',
        isGroup: true,
      ),
      ItemGroupTreeEntry(
        name: 'B',
        itemGroupName: 'B',
        parentItemGroup: 'A',
        isGroup: true,
      ),
    ];

    expect(itemGroupRequiresCustomer('A', groups), isFalse);
  });
}
