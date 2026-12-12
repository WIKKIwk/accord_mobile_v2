part of '../production_orders_screen.dart';

class _WorkerFrozenOrderDetailsSheet extends StatelessWidget {
  const _WorkerFrozenOrderDetailsSheet({required this.entry});
  final WorkerCompletedOrderEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final map = entry.order.map;
    final title = _workerWipFirstNotEmpty([
      map.orderNumber,
      map.code,
      map.title,
      map.id,
    ]);
    final product = _workerWipFirstNotEmpty([map.title, map.productCode]);
    final apparatus = entry.apparatus?.name.trim() ?? '';
    final maxHeight = MediaQuery.sizeOf(context).height * 0.72;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                context.l10n.adminText('production.freeze_details'),
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                [
                  if (title.isNotEmpty) title,
                  if (product.isNotEmpty && product != title) product,
                  if (apparatus.isNotEmpty) apparatus,
                ].join(' • '),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 18),
              Card.filled(
                color: scheme.primaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Icon(Icons.lock_clock_rounded, color: scheme.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          entry.isFrozen
                              ? context.l10n.productionText(
                                  'worker.queue.status.frozen',
                                )
                              : context.l10n.adminText(
                                  'production.unfreeze',
                                ),
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: scheme.onPrimaryContainer,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (entry.issueNote.trim().isNotEmpty) ...[
                const SizedBox(height: 14),
                Card.filled(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          context.l10n.adminText('production.issue_note'),
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        SelectableText(entry.issueNote.trim()),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _WorkerWipHistorySheet extends StatefulWidget {
  const _WorkerWipHistorySheet({
    required this.order,
    required this.apparatus,
    required this.apparatusCatalog,
    this.allowWipQrReprint = true,
    this.workerMode = false,
    this.progressDriverUrlPicker,
    this.sourceApparatusId = '',
    this.apparatusTitle = '',
    this.assignedApparatusOutputOnly = false,
    this.allowReactivation = false,
    this.onReactivationAttempted,
  });
  final ProductionMapSaved order;
  final AdminApparatus? apparatus;
  final List<AdminApparatus> apparatusCatalog;
  final bool allowWipQrReprint;
  final bool workerMode;
  final Future<String?> Function(BuildContext context)? progressDriverUrlPicker;
  final String sourceApparatusId;
  final String apparatusTitle;
  final bool assignedApparatusOutputOnly;
  final bool allowReactivation;
  final VoidCallback? onReactivationAttempted;

  @override
  State<_WorkerWipHistorySheet> createState() => _WorkerWipHistorySheetState();
}

class _WorkerWipHistorySheetState extends State<_WorkerWipHistorySheet> {
  late Future<List<AdminProgressBatch>> _future;
  late final String _historyReadScope;
  String _searchBatchId = '';
  bool _searchingQr = false;
  bool _searchNotFound = false;
  bool _reactivationInFlight = false;
  bool get _historyScopeCurrent =>
      !widget.assignedApparatusOutputOnly ||
      _historyReadScope == currentSessionReadScope();

  @override
  void initState() {
    super.initState();
    _historyReadScope = currentSessionReadScope();
    _future = _load();
  }

  Future<List<AdminProgressBatch>> _load() async {
    final orderId = widget.order.map.id.trim();
    final sourceApparatusId = widget.sourceApparatusId.trim();
    if (widget.assignedApparatusOutputOnly) {
      if (!_historyScopeCurrent) {
        throw const MobileApiException(
            code: 'session_scope_changed', message: '');
      }
      // Completed work keeps its producer identity even if its apparatus is
      // absent from the current catalog or the WIP has moved downstream.
      final apparatusId = sourceApparatusId.isNotEmpty
          ? sourceApparatusId
          : widget.apparatus?.id.trim() ?? '';
      final profile = AppSession.instance.profile;
      if (orderId.isEmpty ||
          apparatusId.isEmpty ||
          profile == null ||
          !profile.role.isApparatusOperator ||
          profile.ref.trim().isEmpty ||
          !profile.assignedApparatus.any((id) => id.trim() == apparatusId)) {
        throw const MobileApiException(
            code: 'forbidden', message: '', statusCode: 403);
      }
      // Assigned workers may continue another shift's completed work. The
      // server authorizes this exact order and producer before pagination;
      // current location and original worker identity remain historical data.
      final batches = await MobileApi.instance.adminWipBatches(
        status: 'all',
        orderId: orderId,
        producerApparatus: apparatusId,
        limit: 500,
      );
      if (!_historyScopeCurrent) {
        throw const MobileApiException(
            code: 'session_scope_changed', message: '');
      }
      return _mergeWorkerWipBatches(
        _wipBatchesProducedByApparatus(batches,
            orderId: orderId,
            apparatusId: apparatusId),
        const <AdminProgressBatch>[],
      );
    }
    if (sourceApparatusId.isNotEmpty) {
      // The server authorizes this explicit order for the viewer. Filter by
      // producer below: a processed roll may now be at another apparatus.
      final results = await Future.wait<Object>([
        MobileApi.instance.adminWipBatches(
          status: 'all',
          orderId: orderId,
          producerApparatus: sourceApparatusId,
          limit: 500,
        ),
        MobileApi.instance.adminOpeningWipRecords(
          orderId: orderId,
          status: 'all',
          limit: 500,
        ),
      ]);
      return _mergeWorkerWipBatches(
        _wipBatchesProducedByApparatus(
          results[0] as List<AdminProgressBatch>,
          orderId: orderId,
          apparatusId: sourceApparatusId,
        ),
        _openingWipBatchesProducedByApparatus(
          results[1] as List<AdminOpeningWipRecord>,
          order: widget.order,
          apparatusId: sourceApparatusId,
        ),
      );
    }

    // Own history is scoped to the authenticated worker by the server.
    // Opening WIP is admin-managed stock, not this worker's output, so it
    // belongs in the order-stage history above rather than this personal list.
    final batches = await MobileApi.instance.adminProgressQrHistory(limit: 200);
    return _mergeWorkerWipBatches(
      batches.where((batch) => batch.orderId.trim() == orderId),
      const <AdminProgressBatch>[],
    );
  }

  Future<void> _showWipActions(AdminProgressBatch batch) async {
    if (_reactivationInFlight ||
        _historyReadScope != currentSessionReadScope()) {
      return;
    }
    final apparatus = productionMapWorkflowApparatus(widget.order.map, widget.apparatus);
    if (!widget.workerMode ||
        !widget.allowReactivation ||
        apparatus == null ||
        !(apparatus.usesLaminationWorkflow ||
            apparatus.operation.trim() == 'cut')) {
      await _showWipDetails(batch);
      return;
    }
    final scope = currentSessionReadScope();
    setState(() => _reactivationInFlight = true);
    try {
      final attempted = await _showWorkerWorkReactivation(
        context: context,
        order: widget.order,
        apparatus: apparatus,
        batch: batch,
        showDetails: () => _showWipDetails(batch),
      );
      if (attempted && mounted && scope == currentSessionReadScope()) {
        widget.onReactivationAttempted?.call();
        _retry();
      }
    } finally {
      if (mounted) setState(() => _reactivationInFlight = false);
    }
  }

  void _retry() {
    final future = _load();
    setState(() {
      _future = future;
      _searchBatchId = '';
      _searchNotFound = false;
    });
  }

  Future<void> _searchWipQr(List<AdminProgressBatch> batches) async {
    if (_searchingQr) return;
    setState(() {
      _searchingQr = true;
      _searchNotFound = false;
    });
    try {
      final scanned = await showRawMaterialScanDialog(
        context,
        title: context.l10n.productionText('worker.wip.history.search_qr'),
        manualLabel: context.l10n.productionText('worker.wip.history.enter_qr'),
      );
      if (!mounted || scanned == null) return;
      final qr = scanned.trim().toUpperCase();
      final matches = batches.where(
        (batch) => batch.qrPayload.trim().toUpperCase() == qr,
      );
      setState(() {
        _searchBatchId = matches.isEmpty ? '' : matches.first.batchId;
        _searchNotFound = matches.isEmpty;
      });
    } finally {
      if (mounted) setState(() => _searchingQr = false);
    }
  }

  bool _canReprintWip(AdminProgressBatch batch) {
    if (!widget.allowWipQrReprint || !_historyScopeCurrent ||
        AppSession.instance.profile?.role == UserRole.salesManager) return false;
    if (!widget.workerMode) return true;
    // Ownership, not assignment to the same machine, permits a worker reprint.
    // Opening WIP is admin-managed stock, even when its creator has this ref.
    final workerRef = AppSession.instance.profile?.ref.trim() ?? '';
    return workerRef.isNotEmpty &&
        batch.workerRef.trim() == workerRef &&
        batch.payloadJson['input_wip_source_kind']
                ?.toString()
                .trim()
                .toLowerCase() !=
            'opening_wip';
  }

  Future<void> _showWipDetails(AdminProgressBatch batch) async {
    if (!_historyScopeCurrent) return;
    final payload = batch.qrPayload.trim();
    if (payload.isEmpty) {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(
            context.l10n.productionText('worker.daily.wip_qr_missing'),
          ),
          content: Text(
            context.l10n.productionText('worker.daily.wip_qr_missing.body'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(context.l10n.productionText('worker.action.close')),
            ),
          ],
        ),
      );
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => WorkerWipDetailsSheet(
        batch: batch,
        apparatusCatalog: widget.apparatusCatalog,
        viewer: AppSession.instance.profile,
        orderNumber: widget.order.map.orderNumber,
        productName: widget.order.map.title,
        orderImageId: widget.order.map.imageId,
        previewKey: ValueKey('worker-wip-history-preview-${batch.batchId}'),
        reprintButtonKey: ValueKey(
          'worker-wip-history-reprint-${batch.batchId}',
        ),
        onReprint: _canReprintWip(batch) ? () => _reprintWip(batch) : null,
        errorMessage: (error) => error is MobileApiException
            ? error.message
            : error.toString().replaceFirst('Bad state: ', ''),
      ),
    );
  }

  Future<String?> _reprintWip(AdminProgressBatch batch) async {
    if (!_canReprintWip(batch)) {
      throw MobileApiException(
        code: 'forbidden',
        message: context.l10n.productionText('worker.wip.access_denied'),
      );
    }
    final printer = await pickProgressPrinter(
      context,
      driverUrlPicker: widget.progressDriverUrlPicker,
    );
    if (!mounted || printer == null) {
      throw const RpsQrReprintCancelled();
    }
    if (!_canReprintWip(batch)) {
      throw const MobileApiException(
          code: 'session_scope_changed', message: '');
    }

    final isOpeningWip = batch.payloadJson['input_wip_source_kind']
            ?.toString()
            .trim()
            .toLowerCase() ==
        'opening_wip';
    if (isOpeningWip) {
      final prepared = await MobileApi.instance.adminPrintOpeningWip(
        batchId: batch.batchId,
        qrPayload: batch.qrPayload,
        driverUrl: printer.driverUrl,
        printer: printer.printer,
        printMode: printer.printMode,
        printCount: 1,
        printTransport: printer.transport,
      );
      if (!prepared.ok) {
        final status = prepared.printStatus.trim();
        throw StateError(
          status.isEmpty ? 'Opening WIP QR kodini chop etib bo‘lmadi' : status,
        );
      }
      await _printLocalWipLabel(
        printJob: prepared.printJob,
        printer: printer,
        missingJobMessage: 'Opening WIP print ma’lumoti kelmadi',
      );
      return null;
    }

    final prepared = await MobileApi.instance.adminProgressQrReprint(
      qrPayload: batch.qrPayload,
      progressBatchId: batch.batchId,
      driverUrl: printer.driverUrl,
      printer: printer.printer,
      printMode: printer.printMode,
      printCount: 1,
      printTransport: printer.transport,
    );
    if (!prepared.ok) {
      final status = prepared.printStatus.trim();
      throw StateError(
        status.isEmpty ? 'WIP QR kodini chop etib bo‘lmadi' : status,
      );
    }
    await _printLocalWipLabel(
      printJob: prepared.printJob,
      printer: printer,
      missingJobMessage: 'WIP QR uchun local print ma’lumoti kelmadi',
    );
    return null;
  }

  Future<void> _printLocalWipLabel({
    required UsbRpsPrintRequest? printJob,
    required ProgressPrinterOption printer,
    required String missingJobMessage,
  }) async {
    if (!printer.transport.isLocal) return;
    if (printJob == null) {
      throw StateError(missingJobMessage);
    }
    final result = await PrintService.printRps(
      printJob,
      printerProfile: printer.offlinePrinter,
      bluetoothPrinter: printer.bluetoothPrinter,
      transport: printer.transport,
    );
    if (!result.ok) {
      final status = result.printerStatus.trim();
      throw StateError(
        status.isEmpty ? 'Printer WIP QR kodini chop etmadi' : status,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final map = widget.order.map;
    final title = _workerWipFirstNotEmpty([
      map.orderNumber,
      map.code,
      map.title,
      map.id,
    ]);
    final product = _workerWipFirstNotEmpty([map.title, map.productCode]);
    final apparatusTitle = _workerWipFirstNotEmpty([
      widget.apparatus?.name ?? '',
      widget.apparatusTitle,
    ]);
    final maxHeight = MediaQuery.sizeOf(context).height * 0.86;

    return SafeArea(
      key: widget.sourceApparatusId.trim().isNotEmpty
          ? const ValueKey('apparatus-wip-history-sheet')
          : null,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                context.l10n.productionText('worker.wip.history.title'),
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                [
                  if (title.isNotEmpty) title,
                  if (product.isNotEmpty && product != title) product,
                  if (apparatusTitle.isNotEmpty) apparatusTitle,
                ].join(' • '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: FutureBuilder<List<AdminProgressBatch>>(
                  future: _future,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Center(child: AppLoadingIndicator());
                    }
                    if (snapshot.hasError) {
                      final error = snapshot.error;
                      return _WorkerWipHistoryError(
                        onRetry: _retry,
                        accessDenied: error is MobileApiException &&
                            (error.statusCode == 403 ||
                                error.code == 'forbidden'),
                      );
                    }
                    final batches =
                        snapshot.data ?? const <AdminProgressBatch>[];
                    if (batches.isEmpty) {
                      return const _WorkerWipHistoryEmpty();
                    }
                    return _WorkerWipHistoryList(
                      batches: batches,
                      showOutputTotals: widget.assignedApparatusOutputOnly,
                      searchBatchId: _searchBatchId,
                      apparatusCatalog: widget.apparatusCatalog,
                      onTap: (batch) => unawaited(_showWipDetails(batch)),
                      onLongPress: (batch) => unawaited(_showWipActions(batch)),
                    );
                  },
                ),
              ),
              if (widget.workerMode) ...[
                if (_searchNotFound) ...[
                  const SizedBox(height: 8),
                  Text(
                    context.l10n.productionText(
                      'worker.wip.history.qr_not_found',
                    ),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.error,
                    ),
                  ),
                ],
                if (_searchBatchId.isNotEmpty)
                  TextButton.icon(
                    key: const ValueKey('worker-wip-show-all'),
                    onPressed: () => setState(() {
                      _searchBatchId = '';
                      _searchNotFound = false;
                    }),
                    icon: const Icon(Icons.list_rounded),
                    label: Text(context.l10n.productionText(
                      'worker.wip.history.show_all',
                    )),
                  ),
                const SizedBox(height: 12),
                FutureBuilder<List<AdminProgressBatch>>(
                  future: _future,
                  builder: (context, snapshot) {
                    final batches = snapshot.data;
                    return FilledButton.icon(
                      key: const ValueKey('worker-wip-search-qr'),
                      onPressed: !_searchingQr &&
                              !snapshot.hasError &&
                              snapshot.connectionState ==
                                  ConnectionState.done &&
                              batches != null &&
                              batches.isNotEmpty
                          ? () => _searchWipQr(batches)
                          : null,
                      icon: const Icon(Icons.qr_code_scanner_rounded),
                      label: Text(context.l10n.productionText(
                        'worker.wip.history.search_qr',
                      )),
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

List<AdminProgressBatch> _mergeWorkerWipBatches(
  Iterable<AdminProgressBatch> progressBatches,
  Iterable<AdminProgressBatch> openingWipBatches,
) {
  final byBatchId = <String, AdminProgressBatch>{};
  for (final batch in progressBatches) {
    byBatchId[batch.batchId.trim()] = batch;
  }
  for (final batch in openingWipBatches) {
    byBatchId.putIfAbsent(batch.batchId.trim(), () => batch);
  }
  final merged = byBatchId.values.toList(growable: false);
  merged.sort((left, right) {
    final leftAt = left.completedAtUnix > left.startedAtUnix
        ? left.completedAtUnix
        : left.startedAtUnix;
    final rightAt = right.completedAtUnix > right.startedAtUnix
        ? right.completedAtUnix
        : right.startedAtUnix;
    final byTime = rightAt.compareTo(leftAt);
    return byTime != 0 ? byTime : right.batchId.compareTo(left.batchId);
  });
  return merged;
}

List<AdminProgressBatch> _openingWipBatchesProducedByApparatus(
  Iterable<AdminOpeningWipRecord> records, {
  required ProductionMapSaved order,
  String apparatusId = '',
}) {
  final normalizedOrderId = order.map.id.trim();
  final normalizedApparatusId = apparatusId.trim();
  final batches = <AdminProgressBatch>[];
  for (final record in records) {
    final intake = record.intake;
    final sourceApparatus = _workerWipFirstNotEmpty([
      intake.sourceApparatus,
      intake.entryApparatus,
    ]);
    if (intake.orderId.trim() != normalizedOrderId ||
        sourceApparatus.isEmpty ||
        (normalizedApparatusId.isNotEmpty &&
            sourceApparatus != normalizedApparatusId)) {
      continue;
    }
    for (final batch in record.batches) {
      final wipStatus = batch.wipStatus.trim().toLowerCase();
      if (wipStatus == 'void') continue;
      final nextApparatus = _openingWipNextApparatus(
        order: order,
        intake: intake,
        batch: batch,
      );
      batches.add(
        _openingWipAsProgressBatch(
          batch,
          sourceApparatus,
          intake: intake,
          nextApparatus: nextApparatus,
        ),
      );
    }
  }
  return batches;
}

String _openingWipNextApparatus({
  required ProductionMapSaved order,
  required AdminOpeningWipIntake intake,
  required AdminOpeningWipBatch batch,
}) {
  final consumedBy = _workerWipFirstNotEmpty([
    batch.usedByApparatus,
    batch.processedByApparatus,
  ]);
  if (consumedBy.isNotEmpty) return consumedBy;
  final nextStages = productionMapNextWorkStagesForNode(
    map: order.map,
    stageNodeId: intake.sourceStageNodeId,
  );
  if (nextStages.length != 1) return '';
  return nextStages.single.apparatusId?.trim() ?? '';
}

List<AdminProgressBatch> _wipBatchesProducedByApparatus(
  Iterable<AdminProgressBatch> batches, {
  required String orderId,
  required String apparatusId,
}) {
  final normalizedOrderId = orderId.trim();
  final normalizedApparatusId = apparatusId.trim();
  if (normalizedOrderId.isEmpty || normalizedApparatusId.isEmpty) {
    return const <AdminProgressBatch>[];
  }
  return [
    for (final batch in batches)
      if (batch.orderId.trim() == normalizedOrderId &&
          batch.apparatus.trim() == normalizedApparatusId)
        batch,
  ];
}

class _WorkerWipHistoryList extends StatelessWidget {
  const _WorkerWipHistoryList({
    required this.batches,
    this.showOutputTotals = false,
    this.searchBatchId = '',
    required this.apparatusCatalog,
    required this.onTap,
    required this.onLongPress,
  });
  final List<AdminProgressBatch> batches;
  final bool showOutputTotals;
  final String searchBatchId;
  final List<AdminApparatus> apparatusCatalog;
  final void Function(AdminProgressBatch batch)? onTap;
  final void Function(AdminProgressBatch batch)? onLongPress;

  @override
  Widget build(BuildContext context) {
    final waitingCount = batches
        .where((batch) => _workerWipKind(batch) == _WorkerWipKind.waiting)
        .length;
    final inUseCount = batches
        .where((batch) => _workerWipKind(batch) == _WorkerWipKind.inUse)
        .length;
    final processedCount = batches
        .where((batch) => _workerWipKind(batch) == _WorkerWipKind.processed)
        .length;

    return ListView(
      key: const ValueKey('worker-wip-history-sheet'),
      padding: const EdgeInsets.only(bottom: 8),
      children: [
        _WorkerWipHistorySummary(
          count: batches.length,
          waitingCount: waitingCount,
          inUseCount: inUseCount,
          processedCount: processedCount,
          outputTotals: showOutputTotals
              ? _WorkerWipHistoryTotals.fromBatches(batches)
              : null,
        ),
        const SizedBox(height: 12),
        for (var index = 0; index < batches.length; index++)
          if (searchBatchId.isEmpty || batches[index].batchId == searchBatchId)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _WorkerWipHistoryCard(
                key: ValueKey('worker-wip-item-$index'),
                batch: batches[index],
                index: index,
                apparatusCatalog: apparatusCatalog,
                onTap: onTap == null ? null : () => onTap!(batches[index]),
                onLongPress: onLongPress == null
                    ? null
                    : () => onLongPress!(batches[index]),
              ),
            ),
      ],
    );
  }
}

class _WorkerWipHistorySummary extends StatelessWidget {
  const _WorkerWipHistorySummary({
    required this.count,
    required this.waitingCount,
    required this.inUseCount,
    required this.processedCount,
    this.outputTotals,
  });
  final int count;
  final int waitingCount;
  final int inUseCount;
  final int processedCount;
  final _WorkerWipHistoryTotals? outputTotals;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card.filled(
      key: const ValueKey('worker-wip-count'),
      color: scheme.tertiaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.l10n.productionText(
                'worker.wip.history.summary',
                values: {'count': count},
              ),
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: scheme.onTertiaryContainer,
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              context.l10n.productionText(
                'worker.wip.history.description',
              ),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onTertiaryContainer,
                  ),
            ),
            if (outputTotals != null) ...[
              const SizedBox(height: 10),
              _WorkerWipTotalLine(
                key: const ValueKey('worker-wip-total-gross'),
                label: context.l10n.productionText(
                  'worker.wip.history.total_gross',
                ),
                unit: 'kg',
                total: outputTotals!.gross,
              ),
              _WorkerWipTotalLine(
                key: const ValueKey('worker-wip-total-net'),
                label: context.l10n.productionText(
                  'worker.wip.history.total_net',
                ),
                unit: 'kg',
                total: outputTotals!.net,
              ),
              _WorkerWipTotalLine(
                key: const ValueKey('worker-wip-total-meters'),
                label: context.l10n.productionText(
                  'worker.wip.history.total_meters',
                ),
                unit: 'm',
                total: outputTotals!.meters,
              ),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _WorkerWipCountChip(
                  label: context.l10n.productionText(
                    'worker.wip.status.waiting',
                  ),
                  value: waitingCount,
                ),
                _WorkerWipCountChip(
                  label: context.l10n.productionText(
                    'worker.wip.status.in_progress',
                  ),
                  value: inUseCount,
                ),
                _WorkerWipCountChip(
                  label: context.l10n.productionText(
                    'worker.wip.status.used',
                  ),
                  value: processedCount,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _WorkerWipHistoryTotal {
  const _WorkerWipHistoryTotal(this.units, this.knownCount, this.missingCount);

  final int units;
  final int knownCount;
  final int missingCount;
}

class _WorkerWipHistoryTotals {
  const _WorkerWipHistoryTotals({
    required this.gross,
    required this.net,
    required this.meters,
  });

  factory _WorkerWipHistoryTotals.fromBatches(
      List<AdminProgressBatch> batches) {
    _WorkerWipHistoryTotal sum(int? Function(AdminProgressBatch) measurement) {
      var units = 0;
      var known = 0;
      for (final batch in batches) {
        final value = measurement(batch);
        if (value != null) {
          units += value;
          known++;
        }
      }
      return _WorkerWipHistoryTotal(units, known, batches.length - known);
    }

    return _WorkerWipHistoryTotals(
      gross: sum(_workerWipGrossUnits),
      net: sum((batch) {
        final gross = _workerWipGrossUnits(batch);
        if (batch.payloadJson['include_bobina_in_net'] == true) return gross;
        final bobina = _workerWipMeasurementUnits(batch.bobinaKg);
        return gross != null && bobina != null && bobina <= gross
            ? gross - bobina
            : null;
      }),
      meters: sum(_workerWipMeterUnits),
    );
  }

  final _WorkerWipHistoryTotal gross;
  final _WorkerWipHistoryTotal net;
  final _WorkerWipHistoryTotal meters;
}

int? _workerWipMeterUnits(AdminProgressBatch batch) {
  final meters = batch.finishedGoodsMeter;
  if (meters != null) return _workerWipMeasurementUnits(meters);
  return const {'m', 'meter', 'metr'}.contains(batch.uom.trim().toLowerCase())
      ? _workerWipMeasurementUnits(batch.producedQty)
      : null;
}

int? _workerWipMeasurementUnits(double? value) {
  if (value == null || !value.isFinite || value < 0 || value >= 1e12) {
    return null;
  }
  return (value * 1000000).round();
}

int? _workerWipGrossUnits(AdminProgressBatch batch) {
  final rawGross = batch.payloadJson['gross_qty'];
  final gross = _workerWipMeasurementUnits(rawGross == null
      ? batch.finishedGoodsKg
      : rawGross is num
          ? rawGross.toDouble()
          : null);
  return gross != null && gross > 0 ? gross : null;
}

class _WorkerWipTotalLine extends StatelessWidget {
  const _WorkerWipTotalLine({
    super.key,
    required this.label,
    required this.unit,
    required this.total,
  });

  final String label;
  final String unit;
  final _WorkerWipHistoryTotal total;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onTertiaryContainer;
    final value = total.knownCount == 0
        ? context.l10n.productionText('worker.paddon.bobina_unknown')
        : formatQuantityWithUnit(
            total.units / 1000000,
            unit,
            decimalPlaces: 6,
            trimTrailingZeros: true,
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$label: $value',
          style: theme.textTheme.bodySmall?.copyWith(
            color: color,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (total.knownCount > 0 && total.missingCount > 0)
          Text(
            context.l10n.productionText(
              'worker.wip.history.partial_total',
              values: {'count': total.missingCount},
            ),
            style: theme.textTheme.bodySmall?.copyWith(color: color),
          ),
      ],
    );
  }
}

class _WorkerWipCountChip extends StatelessWidget {
  const _WorkerWipCountChip({required this.label, required this.value});
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.onTertiaryContainer.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: UrduAwareText(
          '$label: $value',
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: scheme.onTertiaryContainer,
                fontWeight: FontWeight.w700,
              ),
        ),
      ),
    );
  }
}

class _WorkerWipHistoryCard extends StatelessWidget {
  const _WorkerWipHistoryCard({
    super.key,
    required this.batch,
    required this.index,
    required this.apparatusCatalog,
    this.onTap,
    this.onLongPress,
  });
  final AdminProgressBatch batch;
  final int index;
  final List<AdminApparatus> apparatusCatalog;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final kind = _workerWipKind(batch);
    final statusLabel = _workerWipStatusLabel(batch, context.l10n);
    final product = _workerWipFirstNotEmpty([
      batch.labelItemName,
      batch.labelItemCode,
      '${context.l10n.productionText('worker.daily.wip')} ${index + 1}',
    ]);
    final current = canonicalApparatusDisplayLabel(
      _workerWipFirstNotEmpty([
        batch.currentLocation,
        batch.currentApparatus,
        batch.apparatus,
      ]),
      apparatusCatalog,
    );
    final worker = _workerWipFirstNotEmpty([
      batch.workerDisplayName,
      batch.executorName,
      batch.workerRef,
    ]);
    final next = canonicalApparatusDisplayLabel(
      batch.nextApparatus,
      apparatusCatalog,
    );
    final action = _workerWipActionLabel(batch.action, context.l10n);

    return Card.filled(
      color: scheme.surfaceContainerHighest,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: scheme.secondaryContainer,
                    foregroundColor: scheme.onSecondaryContainer,
                    child: UrduAwareText('${index + 1}'),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      product,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: _WorkerWipStatusChip(
                      label: statusLabel,
                      kind: kind,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _WorkerWipInfoRow(
                label: context.l10n.productionText('worker.wip.info.quantity'),
                value: formatQuantityWithUnit(
                  batch.producedQty,
                  batch.uom,
                  trimTrailingZeros: true,
                ),
              ),
              if (batch.startedAtUnix > 0)
                _WorkerWipInfoRow(
                  label: context.l10n.productionText('worker.wip.info.started'),
                  value: formatUnixSecondsLocalDateTime(batch.startedAtUnix),
                ),
              if (batch.completedAtUnix > 0)
                _WorkerWipInfoRow(
                  label:
                      context.l10n.productionText('worker.wip.info.finished'),
                  value: formatUnixSecondsLocalDateTime(batch.completedAtUnix),
                ),
              _WorkerWipInfoRow(
                label: context.l10n.productionText('worker.wip.info.source'),
                value: canonicalApparatusDisplayLabel(
                  _workerWipValue(batch.apparatus),
                  apparatusCatalog,
                ),
              ),
              if (action.isNotEmpty)
                _WorkerWipInfoRow(
                  label: context.l10n.productionText('worker.wip.info.action'),
                  value: action,
                ),
              _WorkerWipInfoRow(
                label: context.l10n.productionText('worker.wip.info.location'),
                value: current,
              ),
              _WorkerWipInfoRow(
                label: context.l10n.productionText(
                  'worker.wip.info.next_machine',
                ),
                value: _workerWipValue(next),
              ),
              _WorkerWipInfoRow(
                label: context.l10n.productionText('worker.wip.info.worker'),
                value: worker,
              ),
              if (batch.qrPayload.trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                UrduAwareText(
                  '${context.l10n.productionText('worker.wip.info.qr')} ${batch.qrPayload.trim()}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
              if (batch.description.trim().isNotEmpty) ...[
                const SizedBox(height: 6),
                UrduAwareText(
                  '${context.l10n.productionText('worker.wip.info.note')}: ${batch.description.trim()}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _WorkerWipInfoRow extends StatelessWidget {
  const _WorkerWipInfoRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 108,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WorkerWipStatusChip extends StatelessWidget {
  const _WorkerWipStatusChip({required this.label, required this.kind});
  final String label;
  final _WorkerWipKind kind;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final background = switch (kind) {
      _WorkerWipKind.waiting => scheme.tertiaryContainer,
      _WorkerWipKind.inUse => scheme.primaryContainer,
      _WorkerWipKind.processed => scheme.secondaryContainer,
    };
    final foreground = switch (kind) {
      _WorkerWipKind.waiting => scheme.onTertiaryContainer,
      _WorkerWipKind.inUse => scheme.onPrimaryContainer,
      _WorkerWipKind.processed => scheme.onSecondaryContainer,
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: foreground,
                fontWeight: FontWeight.w800,
              ),
        ),
      ),
    );
  }
}

class _WorkerWipHistoryError extends StatelessWidget {
  const _WorkerWipHistoryError({
    required this.onRetry,
    this.accessDenied = false,
  });
  final bool accessDenied;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(context.l10n.productionText(
            accessDenied
                ? 'worker.wip.access_denied'
                : 'worker.wip.history.error',
          )),
          const SizedBox(height: 8),
          TextButton(
            onPressed: onRetry,
            child: Text(context.l10n.productionText('worker.action.retry')),
          ),
        ],
      ),
    );
  }
}

class _WorkerWipHistoryEmpty extends StatelessWidget {
  const _WorkerWipHistoryEmpty();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        context.l10n.productionText('worker.wip.history.empty'),
      ),
    );
  }
}

enum _WorkerWipKind { waiting, inUse, processed }

_WorkerWipKind _workerWipKind(AdminProgressBatch batch) {
  final flow = batch.statusDetail.flowStatus.trim();
  final wipStatus = batch.wipStatus.trim();
  if (flow == 'in_progress' || wipStatus == 'in_use') {
    return _WorkerWipKind.inUse;
  }
  if (flow == 'consumed_by_next_stage' ||
      flow == 'accepted_to_stock' ||
      wipStatus == 'processed') {
    return _WorkerWipKind.processed;
  }
  return _WorkerWipKind.waiting;
}

String _workerWipStatusLabel(
  AdminProgressBatch batch,
  AppLocalizations l10n,
) {
  return WorkerWipDetails.statusLabelFor(batch, l10n);
}

String _workerWipFirstNotEmpty(Iterable<String> values) {
  for (final value in values) {
    final trimmed = value.trim();
    if (trimmed.isNotEmpty) return trimmed;
  }
  return '';
}

String _workerWipValue(String value) {
  final trimmed = value.trim();
  return trimmed.isEmpty ? '—' : trimmed;
}

String _workerWipActionLabel(String value, AppLocalizations l10n) {
  return switch (value.trim().toLowerCase()) {
    'pause' => l10n.productionText('worker.wip.action.pause'),
    'detach_roll' => l10n.productionText('worker.wip.action.detach_roll'),
    'roll_complete' => l10n.productionText('worker.wip.action.roll_complete'),
    'complete' => l10n.productionText('worker.wip.action.complete'),
    'resume' => l10n.productionText('worker.wip.action.resume'),
    _ => value.trim(),
  };
}
