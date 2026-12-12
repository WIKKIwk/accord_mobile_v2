import 'package:accord_mobile_v2/src/features/directory/logic/assignment_scope.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
      'warehouse and item group names retain the first spelling and sort by name',
      () {
    final names = ['  zAvod ', '  ', 'ZAVOD', 'Asosiy', ' beton', 'asosiy '];
    expect(normalizeAssignmentValues(names), ['Asosiy', 'beton', 'zAvod']);
    expect(names.first, '  zAvod ');
  });

  test('assignment comparison ignores order, case, duplicates and empty values',
      () {
    expect(sameAssignmentValues([' a ', 'B', ''], ['b', 'A', 'a']), isTrue);
    expect(sameAssignmentValues([], ['  ']), isTrue);
    expect(sameAssignmentValues(['a'], ['a', 'b']), isFalse);
    expect(sameAssignmentValues(['a', 'b'], ['a']), isFalse);
    expect(sameAssignmentValues(['a', 'c'], ['a', 'b']), isFalse);
  });
}
