import '../../shared/models/app_models.dart';

AdminRoleAssignment? assignmentForCustomerRef(
  List<AdminRoleAssignment> assignments,
  String ref,
) {
  final trimmed = ref.trim();
  for (final assignment in assignments) {
    if (assignment.principalRef.trim() != trimmed) {
      continue;
    }
    if (assignment.principalRole == UserRole.customer ||
        assignment.principalRole == UserRole.aparatchi) {
      return assignment;
    }
  }
  return null;
}

AdminRoleAssignment? assignmentForPrincipalRole(
  List<AdminRoleAssignment> assignments,
  String ref,
  UserRole role,
) {
  final trimmed = ref.trim();
  for (final assignment in assignments) {
    if (assignment.principalRef.trim() == trimmed &&
        assignment.principalRole == role) {
      return assignment;
    }
  }
  return null;
}

bool isAparatchiAssignment(AdminRoleAssignment? assignment) {
  return assignment?.roleId.trim().toLowerCase() == 'aparatchi';
}

UserRole customerPrincipalRole(
  List<AdminRoleAssignment> assignments,
  String ref,
) {
  final assignment = assignmentForCustomerRef(assignments, ref);
  if (isAparatchiAssignment(assignment)) {
    return UserRole.aparatchi;
  }
  return assignment?.principalRole ?? UserRole.customer;
}

AdminRoleAssignment buildAparatchiAssignment({
  required String principalRef,
  required List<String> assignedApparatus,
}) {
  return AdminRoleAssignment(
    principalRole: UserRole.aparatchi,
    principalRef: principalRef.trim(),
    roleId: 'aparatchi',
    assignedApparatus: assignedApparatus,
  );
}

AdminRoleAssignment buildMaterialSupplierAssignment({
  required AdminRoleAssignment assignment,
  required List<String> assignedApparatus,
}) {
  return AdminRoleAssignment(
    principalRole: UserRole.materialTaminotchi,
    principalRef: assignment.principalRef.trim(),
    roleId: assignment.roleId.trim().isEmpty
        ? 'material_taminotchi'
        : assignment.roleId.trim(),
    assignedApparatus: assignedApparatus,
    assignedItemGroups: assignment.assignedItemGroups,
  );
}
