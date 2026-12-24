import '../../shared/models/app_models.dart';
import 'brigader/role_access.dart';

const AdminRoleDefinition _materialTaminotchiRoleDefinition =
    AdminRoleDefinition(
  id: 'material_taminotchi',
  label: 'Material taminotchisi',
  baseRole: UserRole.materialTaminotchi,
  capabilityCodes: [
    'gscale.catalog.read',
    'gscale.print',
    'rps.batch.manage',
    'catalog.item.create',
    'raw_material.assign',
  ],
  system: true,
);

const AdminRoleDefinition _boyoqchiRoleDefinition = AdminRoleDefinition(
  id: 'boyoqchi',
  label: 'Bo‘yoqchi',
  baseRole: UserRole.boyoqchi,
  capabilityCodes: [
    'boyoqchi.access',
    'returned_paint.request.read',
  ],
  system: true,
);

class UserCreationChoice {
  const UserCreationChoice({
    required this.kind,
    required this.label,
    required this.subtitle,
    this.customRole,
  });

  factory UserCreationChoice.system(UserCreationKind kind) {
    return UserCreationChoice(
      kind: kind,
      label: kind.label,
      subtitle: kind.subtitle,
    );
  }

  factory UserCreationChoice.custom(AdminRoleDefinition role) {
    final kind = _kindForRole(role);
    return UserCreationChoice(
      kind: kind,
      label: role.label,
      subtitle: kind.label,
      customRole: role,
    );
  }

  final UserCreationKind kind;
  final String label;
  final String subtitle;
  final AdminRoleDefinition? customRole;
}

enum UserCreationKind {
  werka,
  customer,
  supplier,
  materialTaminotchi,
  custom;

  String get label {
    return switch (this) {
      UserCreationKind.werka => 'Omborchi',
      UserCreationKind.customer => 'Haridor',
      UserCreationKind.supplier => 'Ta’minotchi',
      UserCreationKind.materialTaminotchi => 'Material ta’minotchisi',
      UserCreationKind.custom => 'Foydalanuvchi',
    };
  }

  String get subtitle {
    return switch (this) {
      UserCreationKind.werka => 'Warehouse worker account',
      UserCreationKind.customer => 'Mahsulot qabul qiluvchi haridor',
      UserCreationKind.supplier => 'Mahsulot yuboruvchi ta’minotchi',
      UserCreationKind.materialTaminotchi => 'Homashyo ta’minotchisi',
      UserCreationKind.custom => 'Role asosidagi foydalanuvchi',
    };
  }
}

List<UserCreationChoice> _fallbackRoleChoices({
  required bool includeMaterialTaminotchi,
  required bool includeBoyoqchi,
}) {
  return [
    if (includeMaterialTaminotchi)
      UserCreationChoice.custom(_materialTaminotchiRoleDefinition),
    if (includeBoyoqchi) UserCreationChoice.custom(_boyoqchiRoleDefinition),
    UserCreationChoice.system(UserCreationKind.werka),
    UserCreationChoice.system(UserCreationKind.customer),
    UserCreationChoice.system(UserCreationKind.supplier),
    UserCreationChoice.system(UserCreationKind.custom),
  ];
}

UserCreationKind _kindForRole(AdminRoleDefinition role) {
  if (isMaterialTaminotchiRole(role)) {
    return UserCreationKind.materialTaminotchi;
  }
  final baseRole = role.baseRole;
  if (baseRole == UserRole.supplier) {
    return UserCreationKind.supplier;
  }
  if (baseRole == UserRole.customer) {
    return UserCreationKind.customer;
  }
  if (role.capabilityCodes.contains('supplier.access')) {
    return UserCreationKind.supplier;
  }
  if (role.capabilityCodes.contains('customer.access')) {
    return UserCreationKind.customer;
  }
  if (role.capabilityCodes.contains('werka.access')) {
    return UserCreationKind.werka;
  }
  return UserCreationKind.custom;
}

bool _isAssignableRole(AdminRoleDefinition role) {
  if (!role.system) {
    return true;
  }
  return !{'admin', 'werka', 'supplier', 'customer'}.contains(role.id);
}

bool isMaterialTaminotchiRole(AdminRoleDefinition role) {
  return role.id == 'material_taminotchi' ||
      role.baseRole == UserRole.materialTaminotchi;
}

UserRole principalRoleForAssignment(AdminRoleDefinition role) {
  if (isMaterialTaminotchiRole(role)) {
    return UserRole.materialTaminotchi;
  }
  if (role.id == 'aparatchi') {
    return UserRole.aparatchi;
  }
  if (role.id == 'qolipchi') {
    return UserRole.qolipchi;
  }
  if (role.id == 'boyoqchi') {
    return UserRole.boyoqchi;
  }
  return role.baseRole ?? UserRole.customer;
}

List<String> normalizeCreationItemGroups(List<String> groups) {
  final normalized = groups
      .map((group) => group.trim())
      .where((group) => group.isNotEmpty)
      .toSet()
      .toList(growable: false)
    ..sort();
  return normalized;
}

List<String> sortGroupSelection(Set<String> groups) {
  return groups.toList(growable: false)..sort();
}

List<UserCreationChoice> userCreationChoices(
  Iterable<AdminRoleDefinition> roles, {
  required SessionProfile? profile,
}) {
  final assignableRoles = roles.where(_isAssignableRole).where((role) {
    if (role.baseRole == UserRole.hr || role.baseRole == UserRole.director) {
      return role.system && profile?.role == UserRole.admin;
    }
    return profile == null ||
        profile.role != UserRole.brigader ||
        brigaderCanAssignRole(profile, role);
  }).toList();
  final hasMaterialTaminotchi = assignableRoles.any(
    isMaterialTaminotchiRole,
  );
  final hasBoyoqchi = assignableRoles.any(
    (role) => role.id == 'boyoqchi',
  );
  final fallbackChoices = _fallbackRoleChoices(
    includeMaterialTaminotchi: !hasMaterialTaminotchi,
    includeBoyoqchi: !hasBoyoqchi,
  );
  return [
    ...assignableRoles
        .where(isMaterialTaminotchiRole)
        .map(UserCreationChoice.custom),
    ...fallbackChoices.where(
      (choice) => choice.kind == UserCreationKind.materialTaminotchi,
    ),
    ...assignableRoles
        .where((role) => !isMaterialTaminotchiRole(role))
        .map(UserCreationChoice.custom),
    ...fallbackChoices.where(
      (choice) => choice.kind != UserCreationKind.materialTaminotchi,
    ),
  ];
}

/// The base role takes precedence over a legacy role id.
UserRole? systemRoleForCreation(AdminRoleDefinition role) {
  switch (role.baseRole) {
    case UserRole.hr:
    case UserRole.director:
    case UserRole.chiqindiQabulchi:
    case UserRole.metalayzer:
    case UserRole.rezkaMaster:
    case UserRole.brigader:
    case UserRole.salesManager:
    case UserRole.homashyoRezkachi:
    case UserRole.tayyorlovMasteri:
      return role.baseRole;
    default:
      return switch (role.id) {
        'boyoqchi' => UserRole.boyoqchi,
        'qolipchi' => UserRole.qolipchi,
        _ => null,
      };
  }
}

bool needsCustomSystemAssignment(AdminRoleDefinition role) {
  return !role.system &&
      (role.baseRole == UserRole.tayyorlovMasteri ||
          role.baseRole == UserRole.homashyoRezkachi);
}

bool requiresApparatusAssignment(AdminRoleDefinition role) =>
    role.id == 'aparatchi';
