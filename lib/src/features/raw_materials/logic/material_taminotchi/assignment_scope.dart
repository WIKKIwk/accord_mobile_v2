import '../../../shared/models/app_models.dart';

/// The settings page keeps its initial layout while the active group scope
/// can change on the same route.
class RawMaterialAssignmentScope {
  const RawMaterialAssignmentScope(this.profile, {bool supplyOnly = false})
      : _supplyOnly = supplyOnly;

  final SessionProfile? profile;
  final bool _supplyOnly;

  bool get useSupplyLayout =>
      _supplyOnly || profile?.role == UserRole.materialTaminotchi;

  bool get groupScopeReady =>
      !useSupplyLayout || (profile?.assignedItemGroups.isNotEmpty ?? false);
}
