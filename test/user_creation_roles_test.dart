import 'package:accord_mobile_v2/src/features/directory/logic/user_creation_roles.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  AdminRoleDefinition role(String id,
          {UserRole? base,
          bool system = false,
          List<String> capabilities = const []}) =>
      AdminRoleDefinition(
          id: id,
          label: id,
          baseRole: base,
          system: system,
          capabilityCodes: capabilities);
  SessionProfile profile(UserRole role) => SessionProfile(
        role: role,
        displayName: '',
        legalName: '',
        ref: 'user',
        phone: '',
        avatarUrl: '',
        capabilities: const ['read'],
      );

  test(
      'a brigader can assign only custom roles covered by existing capabilities',
      () {
    final roles = [
      role('allowed', capabilities: ['read']),
      role('forbidden', capabilities: ['read', 'write']),
      role('qolipchi', system: true, capabilities: ['write']),
      role('admin', system: true),
    ];
    Iterable<String?> choices(UserRole actor) =>
        userCreationChoices(roles, profile: profile(actor))
            .map((choice) => choice.customRole?.id);
    expect(choices(UserRole.brigader), containsAll(['allowed', 'qolipchi']));
    expect(choices(UserRole.brigader), isNot(contains('forbidden')));
    expect(choices(UserRole.admin), contains('forbidden'));
    expect(choices(UserRole.admin), isNot(contains('admin')));
  });

  test('material roles stay first and server roles replace built-in options',
      () {
    final options = userCreationChoices([
      role('boyoqchi', system: true),
      role('materials', base: UserRole.materialTaminotchi),
    ], profile: null);
    expect(options.first.customRole?.id, 'materials');
    expect(
        options.where(
            (choice) => choice.kind == UserCreationKind.materialTaminotchi),
        hasLength(1));
    expect(options.where((choice) => choice.customRole?.id == 'boyoqchi'),
        hasLength(1));
    final fallback = userCreationChoices([], profile: null);
    expect(fallback.map((choice) => choice.customRole?.id).take(2),
        ['material_taminotchi', 'boyoqchi']);
    expect(fallback.skip(2).map((choice) => choice.kind), [
      UserCreationKind.werka,
      UserCreationKind.customer,
      UserCreationKind.supplier,
      UserCreationKind.custom
    ]);
  });

  test('the account form respects base role before capability hints', () {
    expect(
        UserCreationChoice.custom(role('a',
            base: UserRole.customer, capabilities: ['supplier.access'])).kind,
        UserCreationKind.customer);
    expect(
        UserCreationChoice.custom(role('b', capabilities: ['supplier.access']))
            .kind,
        UserCreationKind.supplier);
    expect(
        UserCreationChoice.custom(role('c', capabilities: ['werka.access']))
            .kind,
        UserCreationKind.werka);
    expect(principalRoleForAssignment(role('aparatchi')), UserRole.aparatchi);
    expect(principalRoleForAssignment(role('qolipchi')), UserRole.qolipchi);
    expect(principalRoleForAssignment(role('other')), UserRole.customer);
  });

  test('create form groups preserve case-sensitive selections', () {
    expect(normalizeCreationItemGroups([' abc ', 'ABC', 'abc', ' ']),
        ['ABC', 'abc']);
    expect(sortGroupSelection({'Z', 'A'}), ['A', 'Z']);
  });
}
