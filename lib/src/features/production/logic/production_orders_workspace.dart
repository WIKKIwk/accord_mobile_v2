import '../../shared/models/app_models.dart';

enum ProductionOrdersWorkspace { orders, preparation, supplyTasks }

ProductionOrdersWorkspace productionOrdersWorkspace({
  required UserRole? role,
  required bool testMode,
  required bool supplyViewer,
  required bool taskList,
  required bool hasQueueLoader,
  required bool hasTaskLoader,
}) {
  if (testMode) return ProductionOrdersWorkspace.orders;
  if (supplyViewer && !taskList && role == UserRole.tayyorlovMasteri) {
    return ProductionOrdersWorkspace.preparation;
  }
  if (taskList && (!hasQueueLoader || hasTaskLoader)) {
    return ProductionOrdersWorkspace.supplyTasks;
  }
  return ProductionOrdersWorkspace.orders;
}
