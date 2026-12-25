import 'dart:convert';

import 'package:accord_mobile_v2/src/features/management/logic/staff_work.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const worker = {'id': 'w', 'role': 'worker', 'name': '=Xodim'};
  const master = {'id': 'm', 'role': 'tayyorlov_masteri', 'name': 'Master'};
  const row = <String, dynamic>{
    'person_id': 'w',
    'kind': 'output',
    'area': 'qadoq',
    'apparatus_id': 'A',
    'machine': 'Bosma',
    'kg': 1,
    'order_id': '0047',
    'id': 'id1',
  };
  test(
      'split rolls replace the parent; waste, zero and missing measurements stay separate',
      () {
    final work = StaffWork([
      worker,
      master
    ], [
      {
        ...row,
        'rolls': [
          {'barcode': 'a', 'kg': '0.000001', 'meters': '2.123456'},
          {'barcode': 'b', 'kg': '0.999999', 'meters': null},
        ]
      },
      {...row, 'id': 'id2', 'kg': 0, 'meters': 0},
      {...row, 'id': 'id3', 'kind': 'waste', 'kg': 0.25},
      {...row, 'person_id': 'm', 'kg': 100, 'item': 'other-person'},
    ]);
    final groups = work.entries[staffKey(worker)]!;
    final machine = groups.values.single;
    expect(machine.rows.length, 4);
    expect(machine.quantity('kg'), '1 kg');
    expect(machine.quantity('meters'), '2.123456 m');
    expect(machine.missing['meters'], 1);
    expect(machine.quantity('waste'), '0.25 kg');
    final csv = utf8.decode(staffWorkCsv(worker, groups.values));
    expect(LineSplitter.split(csv), hasLength(5));
    expect(csv, contains("'=Xodim"));
    expect(csv, contains('"0.000001","2.123456"'));
    expect(csv, isNot(contains('other-person')));
  });
  test(
      'never merge departments, IDs, unknown apparatus, or overlapping staff IDs',
      () {
    final other = {...master, 'id': 'w'};
    final named = {...row, 'person_role': 'worker'};
    final work = StaffWork([
      worker,
      other
    ], [
      row,
      named,
      {...named, 'area': 's1'},
      {...named, 'apparatus_id': 'B'},
      {...named, 'apparatus_id': null},
      {...named, 'apparatus_id': null},
      {...named, 'person_role': 'tayyorlov_masteri', 'kg': 45},
    ]);
    final byMachine = work.entries[staffKey(worker)]!;
    expect(byMachine.length, 4);
    expect(byMachine[('qadoq', 'A')]!.quantity('kg'), '1 kg');
    expect(byMachine[('qadoq', '')]!.rows.length, 2);
    expect(byMachine[('qadoq', '')]!.totals, isEmpty);
    expect(work.labels.values.toSet(), hasLength(4));
    expect(
        work.entries[staffKey(other)]!.values.single.quantity('kg'), '45 kg');
  });
}
