part of '../production_orders_screen.dart';

AdminReactivationRecloseControl? _unstartedWorkerRecloseControl({
  required ProductionMapSaved order,
  required String apparatusId,
  required bool canManageQueue,
  required AdminApparatusQueueOrderActionControl? control,
  required AdminOrderControlState orderControlState,
  required String? queueState,
}) {
  final profile = AppSession.instance.profile;
  if (!canManageQueue ||
      order.map.id.startsWith('training-') ||
      profile?.assignedApparatus.any((id) => id.trim() == apparatusId) !=
          true ||
      control?.state != 'paused' ||
      orderControlState != AdminOrderControlState.active ||
      control?.isConsistentWith(orderControlState, queueState: queueState) !=
          true ||
      control?.reclose?.stageNodeId != control?.stageNodeId ||
      control?.reclose?.belongsTo(profile) != true) {
    return null;
  }
  return control!.reclose;
}

extension _AdminProductionMapOrdersReclose on _ProductionOrdersScreenState {
  AdminReactivationRecloseControl? _workerRecloseControl(
      AdminApparatus apparatus,
      ProductionMapSaved order,
      AdminApparatusQueueOrderActionControl? control) {
    if (!widget.workerMode ||
        _queueSnapshotNeedsReconcile ||
        _queueSnapshotContractError) {
      return null;
    }
    return _unstartedWorkerRecloseControl(
      order: order,
      apparatusId: apparatus.id.trim(),
      canManageQueue: true,
      control: control,
      orderControlState: _orderControlsByOrderId[order.map.id] ??
          AdminOrderControlState.active,
      queueState: _queueStatesForApparatus(apparatus,
          queueStatesByApparatus: _queueStatesByApparatus)[order.map.id],
    );
  }

  Future<bool> _runWorkerReclose(
      AdminApparatus apparatus,
      ProductionMapSaved order,
      AdminReactivationRecloseControl checkpoint) async {
    final apparatusId = apparatus.id.trim();
    final orderId = order.map.id.trim();
    final key = '$apparatusId|$orderId';
    if (!checkpoint.belongsTo(AppSession.instance.profile) ||
        !_beginQueueAction(key)) {
      return false;
    }
    final scope = currentSessionReadScope();
    String? comment;
    var submitted = false;
    var success = false;
    try {
      if (checkpoint.returnMaterials.isNotEmpty) {
        comment = await showDialog<String>(
          context: context,
          builder: (_) => _RecloseReturnDialog(control: checkpoint),
        );
        if (comment == null || !mounted || scope != currentSessionReadScope()) {
          return false;
        }
      }
      submitted = true;
      await MobileApi.instance.adminRecloseReactivatedWork(
          apparatus: apparatusId,
          orderId: orderId,
          control: checkpoint,
          confirmedReturnComment: comment);
      success = true;
    } catch (_) {
      // A timeout may follow a committed write. Reconcile with reads only.
    } finally {
      try {
        if (submitted && mounted && scope == currentSessionReadScope()) {
          _applyStateChange(() {
            _queueSnapshotNeedsReconcile = true;
            _queueSnapshotGeneration++;
            // Snapshot maps are immutable; invalidate only the local copy.
            _queueActionControlsByApparatus[apparatusId] =
                Map<String, AdminApparatusQueueOrderActionControl>.from(
                    _queueActionControlsByApparatus[apparatusId] ?? const {})
                  ..remove(orderId);
          });
          _sheetQueueSnapshot.value = null;
          showTopNotice(
              context,
              context.l10n.productionText(!success
                  ? 'worker.reclose.failed'
                  : comment == null
                      ? 'worker.reclose.success'
                      : 'worker.returns.sent'),
              tone: success ? TopNoticeTone.success : TopNoticeTone.error);
          unawaited(_refreshQueueSnapshot());
          unawaited(_refreshWorkerCompletedOrders());
        }
      } finally {
        if (mounted &&
            widget.workerMode &&
            scope != currentSessionReadScope()) {
          _recreateWorkerTabController(_apparatus);
        }
        _endQueueAction(key);
      }
    }
    return success;
  }
}

class _RecloseReturnDialog extends StatefulWidget {
  const _RecloseReturnDialog({required this.control});
  final AdminReactivationRecloseControl control;
  @override
  State<_RecloseReturnDialog> createState() => _RecloseReturnDialogState();
}

class _RecloseReturnDialogState extends State<_RecloseReturnDialog> {
  bool writing = false;
  String note = '';
  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    return AlertDialog(
      scrollable: true,
      insetPadding: m3DialogInsetPadding,
      title: Text(l.productionText('worker.reclose.action')),
      content: SizedBox(
          width: m3DialogMaxWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l.productionText('worker.returns.question')),
              const SizedBox(height: 12),
              for (final row in widget.control.returnMaterials)
                Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                  '${row['item_name']} · ${formatRawQuantity((row['source_qty'] as num).toDouble())} ${row['uom']}',
                                  style: theme.textTheme.titleSmall),
                              Text(row['barcode'] as String,
                                  style: theme.textTheme.bodySmall),
                            ]))),
              if (writing)
                TextField(
                  key: const ValueKey('return-note'),
                  autofocus: true,
                  minLines: 2,
                  maxLines: 4,
                  maxLength: 500,
                  decoration: InputDecoration(
                      labelText: l.productionText('worker.returns.note')),
                  onChanged: (value) => setState(() => note = value.trim()),
                ),
              const SizedBox(height: 8),
              FilledButton(
                  key: const ValueKey('return-confirm'),
                  onPressed:
                      writing && (note.isEmpty || note.runes.length > 500)
                          ? null
                          : () => Navigator.pop(context, note),
                  child: Text(l.productionText('worker.returns.confirm'),
                      textAlign: TextAlign.center)),
              if (!writing)
                OutlinedButton(
                    key: const ValueKey('return-comment'),
                    onPressed: () => setState(() => writing = true),
                    child: Text(l.productionText('worker.returns.withNote'),
                        textAlign: TextAlign.center)),
              TextButton(
                  key: const ValueKey('return-cancel'),
                  onPressed: () => Navigator.pop(context),
                  child: Text(l.productionText('worker.action.cancel'))),
            ],
          )),
    );
  }
}
