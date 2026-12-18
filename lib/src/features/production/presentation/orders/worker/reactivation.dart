part of '../production_orders_screen.dart';

extension _AdminProductionMapOrdersReactivation
    on _ProductionOrdersScreenState {
  Future<void> _showCompletedOrderActions(
      WorkerCompletedOrderEntry entry) async {
    if (isWorkerListPresentationOrder(entry.order)) {
      await _hydrateWorkerHistory(entry, showActions: true);
      return;
    }
    if (entry.apparatus?.operation.trim() == 'cut' &&
        _canEditRezkaPrintSide(entry.order.map)) {
      await _showRezkaOrderSettingsSheet(entry.order.map);
      return;
    }
    await _showCompletedOrderReactivation(entry);
  }

  Future<void> _showRezkaOrderSettingsSheet(
    ProductionMapDefinition map, {
    bool showWorkOptions = false,
    bool showBobina = true,
  }) {
    final scope = currentSessionReadScope();
    return showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: _RezkaOrderQuickSettings(
            map: map,
            showWorkOptions: showWorkOptions,
            showBobina: showBobina,
            onSaved: () {
              if (mounted && scope == currentSessionReadScope()) {
                unawaited(_refreshLive());
              }
            },
          ),
        ),
      ),
    );
  }

  Future<void> _showCompletedOrderReactivation(
      WorkerCompletedOrderEntry entry) async {
    final apparatus = entry.apparatus;
    if (!widget.workerMode ||
        apparatus?.operation.trim() != 'print' ||
        entry.isFrozen ||
        entry.hasFreezeIssue ||
        _isWorkerOrderFrozen(entry.order.map.id)) {
      return;
    }
    final key = '${apparatus!.id}|${entry.order.map.id}';
    if (!_beginQueueAction(key)) return;
    try {
      final scope = currentSessionReadScope();
      final attempted = await _showWorkerWorkReactivation(
        context: context,
        order: entry.order,
        apparatus: apparatus,
      );
      if (attempted && mounted && scope == currentSessionReadScope()) {
        _reconcileReactivatedWork();
      }
    } finally {
      _endQueueAction(key);
    }
  }

  void _reconcileReactivatedWork() {
    if (!mounted) return;
    _applyStateChange(() {
      _queueSnapshotNeedsReconcile = true;
      _queueSnapshotGeneration++;
    });
    _sheetQueueSnapshot.value = null;
    unawaited(_refreshQueueSnapshot());
    unawaited(_refreshWorkerCompletedOrders());
  }
}

/// Returns true only after attempting a write. Unknown write outcomes are
/// reconciled with reads by the caller; they are never automatically repeated.
Future<bool> _showWorkerWorkReactivation({
  required BuildContext context,
  required ProductionMapSaved order,
  required AdminApparatus apparatus,
  AdminProgressBatch? batch,
  Future<void> Function()? showDetails,
}) async {
  final scope = currentSessionReadScope();
  final l10n = context.l10n;
  final isLamination = batch != null && apparatus.usesLaminationWorkflow;
  final actionKey = isLamination
      ? 'worker.reactivate.lamination_action'
      : batch == null
          ? 'worker.reactivate.order_action'
          : 'worker.reactivate.wip_action';
  final explanationKey = isLamination
      ? 'worker.reactivate.lamination_explanation'
      : batch == null
          ? 'worker.reactivate.order_explanation'
          : 'worker.reactivate.wip_explanation';
  AdminWorkReactivationPreview? preview;
  try {
    preview = await MobileApi.instance.adminWorkReactivationPreview(
      apparatus: apparatus.id,
      orderId: order.map.id,
      batchId: batch?.batchId ?? '',
    );
  } catch (_) {
    // An old server or an incomplete response must never enable this action.
  }
  if (!context.mounted || scope != currentSessionReadScope()) return false;
  final candidate = preview?.target;
  final matchingNodes = order.map.nodes
      .where((node) =>
          node.id == candidate?.stageNodeId &&
          node.kind == 'apparatus' &&
          node.apparatusId == apparatus.id)
      .toList(growable: false);
  // A stale local map cannot provide a reviewable occurrence label.
  final target = matchingNodes.length == 1 ? candidate : null;
  final reason = candidate != null && target == null
      ? 'stale_target'
      : preview == null
          ? 'unavailable'
          : preview.denialReason;
  final occurrences = productionMapLinearWorkStages(order.map)
      .where((stage) => stage.apparatusId == apparatus.id)
      .toList(growable: false);
  final occurrenceIndex =
      occurrences.indexWhere((stage) => stage.nodeId == target?.stageNodeId);
  final stageTitle = matchingNodes.length == 1
      ? '${_workerWipFirstNotEmpty([
              matchingNodes.single.title,
              apparatus.name
            ])}'
          '${occurrences.length > 1 && occurrenceIndex >= 0 ? ' (${occurrenceIndex + 1}/${occurrences.length})' : ''}'
      : '';
  final identity = [
    _workerWipFirstNotEmpty(
        [order.map.orderNumber, order.map.code, order.map.title, order.map.id]),
    apparatus.name,
    if (target != null)
      l10n.productionText('worker.reactivate.stage',
          values: {'stage': stageTitle}),
    if (batch != null)
      _workerWipFirstNotEmpty([batch.qrPayload, batch.batchId]),
  ].where((value) => value.trim().isNotEmpty).join('\n');
  return presentWorkerReactivation(
    context: context, target: target, reason: reason, identity: identity,
    action: l10n.productionText(actionKey),
    explanation: l10n.productionText(explanationKey),
    showDetails: showDetails,
  );
}
