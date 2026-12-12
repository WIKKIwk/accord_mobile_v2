import '../../../core/api/mobile_api.dart';
import '../../../core/session/state/app_session.dart';
import '../../shared/models/app_models.dart';
import '../logic/user_creation_roles.dart';

Future<List<UserCreationChoice>> loadUserCreationChoices() async {
  try {
    final roles = await MobileApi.instance.adminRoles();
    return userCreationChoices(roles, profile: AppSession.instance.profile);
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
