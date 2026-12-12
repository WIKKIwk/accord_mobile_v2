import '../../../core/api/mobile_api.dart';
import '../models/production_map_models.dart';
import 'apparatus_queue_state.dart';
import 'production_map_chain.dart';

List<ProductionMapSaved> productionOrdersFromMaps(
  List<ProductionMapSaved> maps,
) {
  return maps.where((item) {
    final id = item.map.id.trim();
    return id.startsWith('zakaz-') || id.startsWith('training-zakaz-');
  }).toList(growable: false);
}

List<ProductionMapSaved> activeProductionOrders({
  required List<ProductionMapSaved> orders,
  required Map<String, AdminProductionOrderStatusDetail> orderStatusesByOrderId,
  required Map<String, Map<String, String>> queueStatesByApparatus,
}) {
  return orders.where((order) {
    final orderId = order.map.id.trim();
    final lifecycleStatus =
        orderStatusesByOrderId[orderId]?.lifecycleStatus.trim().toLowerCase() ??
            '';
    if (lifecycleStatus.isNotEmpty) {
      return lifecycleStatus != 'production_completed' &&
          lifecycleStatus != 'closed' &&
          lifecycleStatus != 'cancelled';
    }

    // Legacy and test snapshots do not carry the persisted lifecycle header.
    // Only use per-apparatus states as a compatibility fallback.
    final apparatusIds = productionMapLinearWorkStages(order.map)
        .map((stage) => stage.apparatusId?.trim() ?? '')
        .where((apparatusId) => apparatusId.isNotEmpty)
        .toSet();
    if (apparatusIds.isEmpty) {
      return true;
    }
    final allApparatusCompleted = apparatusIds.every((apparatusId) {
      final rawState = queueStatesByApparatus[apparatusId]?[orderId];
      return rawState != null &&
          apparatusQueueOrderStateFromRaw(rawState) ==
              ApparatusQueueOrderState.completed;
    });
    return !allApparatusCompleted;
  }).toList(growable: false);
}

List<AdminCompletionRequestDecisionNotification>
    newRejectedCompletionRequestDecisions({
  required List<AdminCompletionRequestDecisionNotification> decisions,
  required Set<String> shownDecisionIds,
}) {
  return decisions
      .where(
        (decision) =>
            decision.decision.trim() == 'rejected' &&
            decision.eventId.trim().isNotEmpty &&
            !shownDecisionIds.contains(decision.eventId.trim()),
      )
      .toList(growable: false);
}
