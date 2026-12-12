import 'package:accord_mobile_v2/src/core/api/mobile_api.dart';
import 'package:accord_mobile_v2/src/features/catalog/models/item_group_tree_entry.dart';
import 'package:accord_mobile_v2/src/features/raw_materials/logic/assignment_status.dart';
import 'package:accord_mobile_v2/src/features/raw_materials/logic/requirement_groups.dart';
import 'package:flutter_test/flutter_test.dart';

const _rule = AdminRawMaterialRule(
  apparatusId: 'A1',
  sourceRevision: 1,
  sourceAasxSha256: '',
  apparatus: 'Printer',
  requiresMaterial: true,
  itemGroups: [' Ink ', ' ', 'Paper'],
);

AdminRawMaterialAssignment _assignment(String status, {double used = 0}) =>
    AdminRawMaterialAssignment(
      orderId: 'O1',
      apparatus: 'A1',
      barcode: '42',
      itemCode: 'INK',
      itemName: 'Ink',
      itemGroup: 'Ink',
      consumedQty: used,
      stockStatus: status,
    );

AdminRawMaterialLookup _lookup(String status) => AdminRawMaterialLookup(
      barcode: '42',
      warehouse: 'Main',
      itemCode: 'INK',
      itemName: 'Ink',
      itemGroup: 'Ink',
      qty: 42,
      uom: 'kg',
      status: status,
      reservedOrderId: 'O1',
      sourceReceiptId: 'R1',
      isMetalayzer: true,
      assignment: _assignment('reserved'),
    );

void main() {
  test('only direct Homashyo entries supply unique sorted options', () {
    ItemGroupTreeEntry item(String name, String display, String parent) =>
        ItemGroupTreeEntry(
          name: name,
          itemGroupName: display,
          parentItemGroup: parent,
          isGroup: false,
        );
    expect(
        rawMaterialGroupsFrom([
          item('B', 'Paper', 'Homashyo'),
          item('C', ' Paper ', 'homashyo'),
          item(' ink ', '', ' HOMASHYO '),
          item('X', 'Ink type', 'ink'),
          item(' ', '', 'Homashyo'),
        ]),
        ['ink', 'Paper']);
  });

  test('flat rules map to one requirement for each non-empty group', () {
    final groups = effectiveRequirementGroupsFor(_rule);
    expect(groups.map((e) => e.name), ['Ink', 'Paper']);
    expect(groups.first.itemGroups, ['Ink']);
    expect(requirementGroupsSummary(groups), 'Ink, Paper');
  });

  test('explicit groups preserve counts and the first spelling of each option',
      () {
    final rule = _rule.copyWith(requirementGroups: const [
      AdminRawMaterialRequirementGroup(
        name: ' Film ',
        itemGroups: ['film', ' PE ', 'pe', ''],
        minRequiredCount: 2,
      ),
      AdminRawMaterialRequirementGroup(name: ' ', itemGroups: ['Paper']),
      AdminRawMaterialRequirementGroup(name: 'PE', itemGroups: ['PVC']),
    ]);
    final groups = effectiveRequirementGroupsFor(rule);
    expect(groups, hasLength(2));
    expect(groups.first.minRequiredCount, 2);
    expect(groups.first.itemGroups, ['Film', 'PE']);
    expect(itemGroupsFromRequirementGroups(groups), ['Film', 'PE', 'PVC']);
    expect(requirementGroupsSummary(groups),
        'Film (Film yoki PE), PE (PE yoki PVC)');
  });

  test('consumption overrides stock status and forbids unlinking', () {
    final lookup = _lookup('available');
    final assignment = _assignment('available', used: 0.1);
    expect(scannedRawMaterialStatus(lookup, assignment), 'consumed');
    expect(scannedRawMaterialCanBeUnlinked(lookup, assignment), isFalse);
  });

  test('stock status takes priority, with lookup status as the fallback', () {
    final lookup = _lookup(' IN_USE ');
    expect(scannedRawMaterialCanBeUnlinked(lookup, _assignment(' Available ')),
        isTrue);
    expect(scannedRawMaterialStatus(lookup, _assignment(' ')), 'in_use');
    expect(scannedRawMaterialCanBeUnlinked(lookup, _assignment('')), isFalse);
    expect(
        scannedRawMaterialCanBeUnlinked(_lookup(''), _assignment('')), isTrue);
    expect(
        scannedRawMaterialCanBeUnlinked(
            _lookup('available'), _assignment('reserved')),
        isFalse);
  });

  test('unlinking keeps the roll identity but clears the order association',
      () {
    final before = _lookup('reserved');
    final released = rawMaterialLookupWithoutAssignment(before);
    expect(released.barcode, before.barcode);
    expect(released.sourceReceiptId, before.sourceReceiptId);
    expect(released.qty, before.qty);
    expect(released.isMetalayzer, isTrue);
    expect(released.status, 'available');
    expect(released.assignment, isNull);
    expect(released.reservedOrderId, isEmpty);
    expect(before.assignment, isNotNull);
  });
}
