import '../../../../core/api/mobile_api.dart';
import '../../../shared/models/app_models.dart';
import '../../models/production_map_models.dart';
import '../order_search.dart';

bool workerOrderIsFrozen({
  required String orderId,
  required Map<String, AdminOrderControlState> orderControlsByOrderId,
  required Map<String, AdminProductionOrderStatusDetail> orderStatusesByOrderId,
}) {
  final id = orderId.trim();
  return orderControlsByOrderId[id] == AdminOrderControlState.frozen ||
      orderStatusesByOrderId[id]?.orderStatus.trim().toLowerCase() == 'frozen';
}

class WorkerCompletedOrderEntry {
  const WorkerCompletedOrderEntry({
    required this.order,
    required this.apparatus,
    required this.apparatusId,
    required this.status,
    required this.issueNote,
  });
  final ProductionMapSaved order;
  final AdminApparatus? apparatus;
  final String apparatusId;
  final String status;
  final String issueNote;
  bool get isInProgress => status.trim().toLowerCase() == 'in_progress';
  bool get isFrozen => status.trim().toLowerCase() == 'frozen';
  bool get hasFreezeIssue => isFrozen || issueNote.trim().isNotEmpty;
}

List<WorkerCompletedOrderEntry> workerCompletedOrders({
  required List<ProductionMapSaved> orders,
  required List<AdminCompletedQueueOrder> completedOrders,
  required List<AdminApparatus> apparatus,
  required List<String> assignedApparatus,
  required Map<String, AdminOrderControlState> orderControlsByOrderId,
  required Map<String, AdminProductionOrderStatusDetail> orderStatusesByOrderId,
  required String query,
}) {
  final byId = {for (final order in orders) order.map.id.trim(): order};
  final seen = <(String, String)>{};
  final entries = <WorkerCompletedOrderEntry>[];
  final assigned = assignedApparatus.map((id) => id.trim()).toSet();
  for (final completed in completedOrders) {
    // One history entry per order and producing apparatus. A later stage on
    // another assigned apparatus must not hide this worker's earlier output.
    if (!assigned.contains(completed.apparatus.trim())) continue;
    final orderId = completed.orderId.trim();
    if (completed.status.trim().toLowerCase() == 'frozen' ||
        workerOrderIsFrozen(
          orderId: orderId,
          orderControlsByOrderId: orderControlsByOrderId,
          orderStatusesByOrderId: orderStatusesByOrderId,
        )) {
      continue;
    }
    if (orderId.isEmpty || !seen.add((orderId, completed.apparatus.trim()))) {
      continue;
    }
    final order = byId[orderId];
    if (order != null) {
      entries.add(
        WorkerCompletedOrderEntry(
          order: order,
          apparatus: _completedOrderApparatus(
            completed: completed,
            apparatus: apparatus,
          ),
          apparatusId: completed.apparatus.trim(),
          status: completed.status,
          issueNote: completed.issueNote,
        ),
      );
    }
  }
  final filtered = filterProductionOrders(
    orders: entries.map((entry) => entry.order).toList(growable: false),
    query: query,
  );
  final visibleIds = filtered.map((order) => order.map.id.trim()).toSet();
  return entries
      .where((entry) => visibleIds.contains(entry.order.map.id.trim()))
      .toList(growable: false);
}

AdminApparatus? _completedOrderApparatus({
  required AdminCompletedQueueOrder completed,
  required List<AdminApparatus> apparatus,
}) {
  final apparatusId = completed.apparatus.trim();
  if (apparatusId.isEmpty) {
    return null;
  }
  for (final item in apparatus) {
    if (item.id.trim() == apparatusId) {
      return item;
    }
  }
  return null;
}
