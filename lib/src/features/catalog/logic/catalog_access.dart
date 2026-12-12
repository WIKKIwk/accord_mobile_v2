import '../../shared/models/app_models.dart';

class CatalogAccess {
  const CatalogAccess(this.role);

  final UserRole? role;

  bool get finishedGoodsOnly => role == UserRole.salesManager;

  bool get includeImages => role != UserRole.salesManager;

  bool canCreateInGroup({required bool requiresCustomer}) =>
      !finishedGoodsOnly || requiresCustomer;

  bool canSelect({required bool selectionEnabled, required bool canBulkMove}) =>
      role != UserRole.salesManager && selectionEnabled && canBulkMove;

  bool canOpen({
    required bool selecting,
    required bool hasCustomHandler,
    required bool canUseAdminComponents,
  }) =>
      selecting ||
      hasCustomHandler ||
      (role != UserRole.salesManager && canUseAdminComponents);
}
