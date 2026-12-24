import '../../../core/api/mobile_api.dart';
import '../../../core/session/state/app_session.dart';
import '../../shared/models/app_models.dart';
import '../logic/role_assignments.dart';
import '../logic/user_creation_roles.dart';

Future<List<UserCreationChoice>> loadUserCreationChoices() async {
  try {
    final roles = await MobileApi.instance.adminRoles();
    return userCreationChoices(roles, profile: AppSession.instance.workspaceProfile);
  } catch (_) {
    return userCreationChoices(const [], profile: null);
  }
}

Future<void> assignCustomRole(
  AdminRoleDefinition? role,
  UserRole principalRole,
  String principalRef, {
  List<String> assignedItemGroups = const [],
}) async {
  if (role == null) {
    return;
  }
  await MobileApi.instance.adminUpsertRoleAssignment(
    AdminRoleAssignment(
      principalRole: principalRole,
      principalRef: principalRef,
      roleId: role.id,
      assignedItemGroups: assignedItemGroups,
    ),
  );
}

Future<CustomerDirectoryEntry> createDirectoryCustomer({
  required String name,
  required String phone,
  AdminRoleDefinition? assignedRole,
}) async {
  final customer = await MobileApi.instance.adminCreateCustomer(
    name: name,
    phone: phone,
  );
  await assignCustomRole(assignedRole, UserRole.customer, customer.ref);
  return customer;
}

Future<AdminSupplier> createDirectorySupplier({
  required String name,
  required String phone,
  AdminRoleDefinition? assignedRole,
}) async {
  final supplier = await MobileApi.instance.adminCreateSupplier(
    name: name,
    phone: phone,
  );
  await assignCustomRole(assignedRole, UserRole.supplier, supplier.ref);
  return supplier;
}

/// Creates the requested account and returns the issued code, if any.
Future<String> createRoleAccount({
  required AdminRoleDefinition assignedRole,
  required String name,
  required String phone,
  required Set<String> selectedApparatus,
  required Set<String> selectedItemGroups,
}) async {
  final role = systemRoleForCreation(assignedRole);
  if (role != null) {
    final user = await MobileApi.instance.adminCreateSystemUser(
      role: role,
      name: name,
      phone: phone,
    );
    final detail =
        await MobileApi.instance.adminRegenerateSystemUserCode(user.id);
    if (needsCustomSystemAssignment(assignedRole)) {
      await assignCustomRole(assignedRole, role, user.id);
    }
    return detail.code;
  }
  if (isMaterialTaminotchiRole(assignedRole)) {
    final material = await MobileApi.instance.adminCreateMaterialTaminotchi(
      name: name,
      phone: phone,
      assignedItemGroups: sortGroupSelection(selectedItemGroups),
    );
    return material.code;
  }

  final user =
      await MobileApi.instance.adminCreateCustomer(name: name, phone: phone);
  if (requiresApparatusAssignment(assignedRole)) {
    await MobileApi.instance.adminUpsertRoleAssignment(
      buildAparatchiAssignment(
        principalRef: user.ref,
        assignedApparatus: selectedApparatus.toList(growable: false)..sort(),
      ),
    );
    return (await MobileApi.instance.adminRegenerateCustomerCode(user.ref))
        .code;
  }
  await assignCustomRole(
    assignedRole,
    principalRoleForAssignment(assignedRole),
    user.ref,
  );
  return '';
}
