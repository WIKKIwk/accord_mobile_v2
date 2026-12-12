import 'package:accord_mobile_v2/src/features/catalog/logic/item_groups.dart';
import 'package:accord_mobile_v2/src/features/catalog/models/item_group_tree_entry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  ItemGroupTreeEntry group(String name, String parent, {String? label}) =>
      ItemGroupTreeEntry(
          name: name,
          itemGroupName: label ?? name,
          parentItemGroup: parent,
          isGroup: true);
  test('root precedes orphans and children stay in server order', () {
    final groups = [
      group('A', 'All Item Groups'),
      group('A2', 'A'),
      group('A1', 'A'),
      group('Other', 'missing'),
      group('All Item Groups', ''),
      group('A', 'Other'),
      group(' ', 'A'),
      group('Unnamed', 'A', label: ''),
    ];
    expect(orderItemGroupsByParent(groups),
        ['All Item Groups', 'Other', 'A', 'A2', 'A1', 'Unnamed']);
  });
  test('cyclic links remain reachable once without looping', () {
    final groups = [group('A', 'B'), group('B', 'A'), group('Root', 'Root')];
    expect(orderItemGroupsByParent(groups), ['Root', 'A', 'B']);
    expect(itemGroupRequiresCustomer('A', groups), isFalse);
  });
}
