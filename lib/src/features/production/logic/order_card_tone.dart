import '../../../core/api/mobile_api.dart';
import 'apparatus_queue_state.dart';

enum OrderCardTone {
  neutral,
  printPreflight,
  printPreflightPassed,
  inProgress,
  waitingNextStage,
  paused,
  frozen,
  issue,
  completed,
}

OrderCardTone sequenceOrderCardTone(String state) => switch (state) {
      'issue' => OrderCardTone.issue,
      'frozen' => OrderCardTone.frozen,
      'paused' => OrderCardTone.paused,
      'in_progress' => OrderCardTone.inProgress,
      'print_preflight' => OrderCardTone.printPreflight,
      'print_preflight_passed' => OrderCardTone.printPreflightPassed,
      'waiting_next_stage' => OrderCardTone.waitingNextStage,
      'completed' => OrderCardTone.completed,
      _ => OrderCardTone.neutral,
    };

OrderCardTone resolveApparatusOrderCardTone({
  AdminProductionOrderStatusDetail? orderStatus,
  AdminOrderControlState orderControl = AdminOrderControlState.active,
  required ApparatusQueueOrderState apparatusState,
  bool printPreflightPassed = false,
}) {
  // Keep order-wide safety warnings, but never borrow another machine's work
  // status for the selected apparatus queue.
  final globalTone = resolveOrderCardTone(
    orderStatus: orderStatus,
    orderControl: orderControl,
  );
  if (globalTone == OrderCardTone.issue || globalTone == OrderCardTone.frozen) {
    return globalTone;
  }
  return resolveOrderCardTone(
    apparatusState: apparatusState,
    printPreflightPassed: printPreflightPassed,
  );
}

OrderCardTone resolveOrderCardTone({
  AdminProductionOrderStatusDetail? orderStatus,
  AdminOrderControlState orderControl = AdminOrderControlState.active,
  OrderQueueActivityState? orderActivityState,
  ApparatusQueueOrderState? apparatusState,
  bool printPreflightPassed = false,
}) {
  final preflightTone = printPreflightPassed
      ? OrderCardTone.printPreflightPassed
      : OrderCardTone.printPreflight;
  final status = orderStatus?.orderStatus.trim().toLowerCase() ?? '';
  final lifecycleStatus =
      orderStatus?.lifecycleStatus.trim().toLowerCase() ?? '';
  if (status == 'completed_with_issue' ||
      (orderStatus?.completedWithIssueCount ?? 0) > 0) {
    return OrderCardTone.issue;
  }
  if (orderControl != AdminOrderControlState.active) {
    return OrderCardTone.frozen;
  }
  if (status == 'frozen') {
    return OrderCardTone.frozen;
  }
  if (status == 'print_preflight') {
    return preflightTone;
  }
  if (status == 'paused') {
    return OrderCardTone.paused;
  }
  if (status == 'in_progress') {
    return OrderCardTone.inProgress;
  }
  if (status == 'waiting_next_stage' || status == 'partially_completed') {
    return OrderCardTone.waitingNextStage;
  }
  if (status == 'completed' ||
      lifecycleStatus == 'production_completed' ||
      lifecycleStatus == 'closed') {
    return OrderCardTone.completed;
  }
  final activityState = orderActivityState ??
      switch (apparatusState) {
        ApparatusQueueOrderState.pending => OrderQueueActivityState.pending,
        ApparatusQueueOrderState.printPreflight =>
          OrderQueueActivityState.printPreflight,
        ApparatusQueueOrderState.inProgress =>
          OrderQueueActivityState.inProgress,
        ApparatusQueueOrderState.paused => OrderQueueActivityState.paused,
        ApparatusQueueOrderState.frozen => OrderQueueActivityState.frozen,
        ApparatusQueueOrderState.completed => OrderQueueActivityState.completed,
        null => null,
      };
  if (activityState != null) {
    return switch (activityState) {
      OrderQueueActivityState.printPreflight => preflightTone,
      OrderQueueActivityState.inProgress => OrderCardTone.inProgress,
      OrderQueueActivityState.waitingNextStage =>
        OrderCardTone.waitingNextStage,
      OrderQueueActivityState.paused => OrderCardTone.paused,
      OrderQueueActivityState.frozen => OrderCardTone.frozen,
      OrderQueueActivityState.completed => OrderCardTone.completed,
      OrderQueueActivityState.pending => OrderCardTone.neutral,
    };
  }
  return OrderCardTone.neutral;
}

// Presentation only: never turn a passed colour trial into a queue/work state.
// Match the current apparatus/order, and ignore historical or consumed holds.
bool orderPrintPreflightPassed({
  required String orderId,
  required Map<String, Map<String, String>> queueStates,
  required Map<String, Map<String, AdminApparatusQueueOrderActionControl>>
      controls,
  String? apparatusId,
  String? stageNodeId,
}) {
  final id = orderId.trim();
  final stages = queueStates.entries.where((entry) =>
      (apparatusId == null || entry.key == apparatusId.trim()) &&
      entry.value[id]?.trim() == 'print_preflight');
  return stages.isNotEmpty &&
      stages.every((entry) {
        final control = controls[entry.key]?[id];
        final hold = control?.printPreflight;
        return control?.state.trim() == 'print_preflight' &&
            (stageNodeId == null ||
                control?.stageNodeId.trim() == stageNodeId.trim()) &&
            hold != null &&
            hold.isPassed &&
            hold.orderId.trim() == id &&
            hold.apparatus.trim() == entry.key;
      });
}
