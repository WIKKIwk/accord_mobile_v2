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

  test('only admin can create the native Director account', () {
    final director = role('director', base: UserRole.director, system: true);
    final custom = role('copy', base: UserRole.director);
    Iterable<String?> choices(UserRole actor) =>
        userCreationChoices([director, custom], profile: profile(actor))
            .map((choice) => choice.customRole?.id);
    expect(systemRoleForCreation(director), UserRole.director);
    expect(needsCustomSystemAssignment(director), isFalse);
    expect(choices(UserRole.admin), contains('director'));
    expect(choices(UserRole.admin), isNot(contains('copy')));
    expect(choices(UserRole.brigader), isNot(contains('director')));
    expect(choices(UserRole.director), isNot(contains('director')));
  });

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

  test('system account routing keeps base roles and legacy ids distinct', () {
    for (final base in [
      UserRole.chiqindiQabulchi,
      UserRole.metalayzer,
      UserRole.rezkaMaster,
      UserRole.brigader,
      UserRole.salesManager,
      UserRole.homashyoRezkachi,
      UserRole.tayyorlovMasteri
    ]) {
      expect(systemRoleForCreation(role('custom', base: base)), base);
      expect(systemRoleForCreation(role('qolipchi', base: base)), base);
    }
    expect(systemRoleForCreation(role('qolipchi')), UserRole.qolipchi);
    expect(systemRoleForCreation(role('boyoqchi')), UserRole.boyoqchi);
    expect(
        systemRoleForCreation(role('custom', base: UserRole.boyoqchi)), isNull);
    expect(systemRoleForCreation(role('aparatchi')), isNull);
    expect(systemRoleForCreation(role('material_taminotchi')), isNull);
    expect(requiresApparatusAssignment(role('aparatchi')), isTrue);
    expect(
        requiresApparatusAssignment(role('other', base: UserRole.rezkaMaster)),
        isFalse);
  });

  test(
      'only custom preparation and raw material cutting roles need a second assignment',
      () {
    for (final base in UserRole.values) {
      expect(
          needsCustomSystemAssignment(role('custom', base: base)),
          [UserRole.tayyorlovMasteri, UserRole.homashyoRezkachi]
              .contains(base));
      expect(
          needsCustomSystemAssignment(role('system', base: base, system: true)),
          isFalse);
    }
  });
}
