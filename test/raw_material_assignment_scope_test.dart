import 'package:accord_mobile_v2/src/features/raw_materials/logic/material_taminotchi/assignment_scope.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:flutter_test/flutter_test.dart';

SessionProfile _profile(UserRole role, {List<String> groups = const []}) =>
    SessionProfile(
      role: role,
      ref: 'test',
      displayName: '',
      legalName: '',
      phone: '',
      avatarUrl: '',
      assignedItemGroups: groups,
    );

void main() {
  test('management view does not require supplier item groups', () {
    final scope = RawMaterialAssignmentScope(_profile(UserRole.admin));
    expect(scope.useSupplyLayout, isFalse);
    expect(scope.groupScopeReady, isTrue);
  });

  test('supply layout waits for the first assigned group', () {
    final empty = RawMaterialAssignmentScope(
      _profile(UserRole.materialTaminotchi),
    );
    final ready = RawMaterialAssignmentScope(
      _profile(UserRole.materialTaminotchi, groups: ['Kraska']),
    );
    expect(empty.useSupplyLayout, isTrue);
    expect(empty.groupScopeReady, isFalse);
    expect(ready.useSupplyLayout, isTrue);
    expect(ready.groupScopeReady, isTrue);
  });

  test('a supply-only route retains its group check while profile resets', () {
    const scope = RawMaterialAssignmentScope(null, supplyOnly: true);
    expect(scope.useSupplyLayout, isTrue);
    expect(scope.groupScopeReady, isFalse);
  });
}
