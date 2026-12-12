import '../../../shared/models/app_models.dart';

bool brigaderCanAssignRole(SessionProfile profile, AdminRoleDefinition role) {
  return role.system || role.capabilityCodes.every(profile.hasCapability);
}
