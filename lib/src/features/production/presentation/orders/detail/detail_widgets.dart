part of '../production_orders_screen.dart';

class _ReadOnlyOrderDetailContent extends StatelessWidget {
  const _ReadOnlyOrderDetailContent({
    this.outputProgress,
    this.detailPending = false,
    this.detailError,
    this.onRetryDetail,
    required this.order,
    required this.noticeAnchorKey,
    required this.onClose,
    this.wasteAction,
    this.onScannedWips,
    required this.map,
    required this.orderImageBytes,
    required this.orderImageLoading,
    required this.onViewOrderImage,
    required this.workerMode,
    required this.apparatusCatalog,
    required this.baseMetraj,
    required this.orderKg,
    required this.customerName,
    required this.steps,
    required this.uiState,
    this.presentationUiState,
    this.actionsEnabled = true,
    required this.showContractSyncProgress,
    required this.pauseLabel,
    required this.queueStates,
    required this.queueStatesByApparatus,
    required this.queueActionControlsByApparatus,
    required this.stageStates,
    required this.materialsLoading,
    required this.materialsError,
    required this.materialStartReady,
    required this.materialStartBlockingText,
    required this.materialLinkRequestAllowed,
    this.blockingBusyDetailText,
    required this.actionInFlight,
    required this.materialIntakeInFlight,
    required this.materialIntakeMode,
    required this.intakeCandidatesExpanded,
    required this.onToggleIntakeCandidatesExpanded,
    required this.previousProgressBatch,
    required this.openingWipBatch,
    required this.openingWipBatches,
    required this.inputProgressBatches,
    required this.inputProgressLoading,
    required this.inputProgressError,
    required this.quickScanStatus,
    required this.quickScanFeedback,
    required this.quickScanHighlight,
    required this.quickScanInFlight,
    required this.showQuickScanner,
    required this.allowConcurrentQuickScanner,
    required this.onQuickScan,
    required this.summaryExpanded,
    required this.onToggleSummaryExpanded,
    required this.requiresQolipScan,
    required this.qolipScanned,
    this.automaticQolipContent,
    required this.qolipCodes,
    this.onResetQolips,
    required this.requiredQolips,
    required this.qolipRequirementsLoaded,
    required this.qolipRequirementsStatusText,
    required this.startMaterialsExpanded,
    required this.onToggleStartMaterialsExpanded,
    required this.materialsExpanded,
    required this.onToggleMaterialsExpanded,
    required this.qolipsExpanded,
    required this.onToggleQolipsExpanded,
    this.attachedQolips = const [],
    this.attachedQolipsLoading = false,
    this.attachedQolipsError = '',
    this.attachedQolipsExpanded = false,
    this.onToggleAttachedQolipsExpanded,
    required this.mapExpanded,
    required this.onToggleMapExpanded,
    required this.onTapMapApparatus,
    required this.onMaterialIntake,
    required this.onStart,
    required this.onPrintPreflightPassed,
    required this.onPrintPreflightFailed,
    required this.onPrintPreflightFreeze,
    required this.onPause,
    required this.onMerge,
    required this.onRollComplete,
    required this.onComplete,
    required this.onResume,
    required this.orderControlState,
    required this.allowMaterialUnlink,
    required this.onUnlinkMaterial,
    required this.unlinkingMaterialBarcode,
    this.summaryOnlyMode = false,
    this.preparationMaterialLayers = const [],
    this.onMaterialsLinked,
    this.onWorkerMaterialUsed,
    this.onReceiveMaterial,
  });
  final GlobalKey noticeAnchorKey;
  final bool detailPending;
  final String? detailError;
  final VoidCallback? onRetryDetail;
  final VoidCallback onClose;
  final Widget? wasteAction;
  final VoidCallback? onScannedWips;
  final ProductionMapDefinition map;
  final Uint8List? orderImageBytes;
  final bool orderImageLoading;
  final VoidCallback onViewOrderImage;
  final bool workerMode;
  final List<AdminApparatus> apparatusCatalog;
  final double? baseMetraj;
  final double? orderKg;
  final String? customerName;
  final List<ProductionMapNode> steps;
  final _ReadOnlyOrderDetailUiState uiState;
  /// Last confirmed display data; [uiState] remains the current authority.
  final _ReadOnlyOrderDetailUiState? presentationUiState;
  final bool actionsEnabled;
  final bool showContractSyncProgress;
  final String pauseLabel;
  final Map<String, String> queueStates;
  final Map<String, Map<String, String>> queueStatesByApparatus;
  final Map<String, Map<String, AdminApparatusQueueOrderActionControl>>
      queueActionControlsByApparatus;
  final Map<String, String> stageStates;
  final bool materialsLoading;
  final String materialsError;
  final bool materialStartReady;
  final String materialStartBlockingText;
  final bool materialLinkRequestAllowed;
  // Uskuna band bo'lsa qaysi buyurtma ishlayotganini ko'rsatadigan
  // batafsil matn (topilmasa null).
  final String? blockingBusyDetailText;
  final bool actionInFlight;
  final bool materialIntakeInFlight;
  final bool materialIntakeMode;
  final bool intakeCandidatesExpanded;
  final VoidCallback onToggleIntakeCandidatesExpanded;
  final AdminProgressBatch? previousProgressBatch;
  final AdminOpeningWipBatch? openingWipBatch;
  final List<AdminOpeningWipBatch> openingWipBatches;
  final List<AdminProgressBatch> inputProgressBatches;
  final bool inputProgressLoading;
  final String inputProgressError;
  final String quickScanStatus;
  final ProductionQuickScanFeedback? quickScanFeedback;
  final ProductionQuickScanHighlight quickScanHighlight;
  final bool quickScanInFlight;
  final bool showQuickScanner;
  final bool allowConcurrentQuickScanner;
  final Future<void> Function(String rawValue) onQuickScan;
  final bool summaryExpanded;
  final VoidCallback onToggleSummaryExpanded;
  final bool requiresQolipScan;
  final bool qolipScanned;
  final Widget? automaticQolipContent;
  final List<String> qolipCodes;
  final VoidCallback? onResetQolips;
  final List<AdminProductionMapRequiredQolip> requiredQolips;
  final bool qolipRequirementsLoaded;
  final String qolipRequirementsStatusText;
  final bool startMaterialsExpanded;
  final VoidCallback onToggleStartMaterialsExpanded;
  final bool materialsExpanded;
  final VoidCallback onToggleMaterialsExpanded;
  final bool qolipsExpanded;
  final VoidCallback onToggleQolipsExpanded;
  final List<QolipProduct> attachedQolips;
  final bool attachedQolipsLoading;
  final String attachedQolipsError;
  final bool attachedQolipsExpanded;
  final VoidCallback? onToggleAttachedQolipsExpanded;
  final bool mapExpanded;
  final VoidCallback onToggleMapExpanded;
  final ValueChanged<ProductionMapNode> onTapMapApparatus;
  final VoidCallback onMaterialIntake;
  final VoidCallback onStart;
  final VoidCallback onPrintPreflightPassed;
  final VoidCallback onPrintPreflightFailed;
  final VoidCallback onPrintPreflightFreeze;
  final VoidCallback onPause;
  final VoidCallback onMerge;
  final VoidCallback onRollComplete;
  final VoidCallback onComplete;
  final VoidCallback onResume;
  final AdminOrderControlState orderControlState;
  final ProductionMapSaved order;
  final bool allowMaterialUnlink;
  final void Function(AdminRawMaterialAssignment assignment)? onUnlinkMaterial;
  final String unlinkingMaterialBarcode;
  // Faqat tayyorlov masteri uchun: bottom sheet'da faqat
  // "Kutilayotgan buyurtma ko'rsatkichlari" ko'rinadi.
  // Boshqa rollar uchun false bo'lib qoladi — ularga ta'sir qilmaydi.
  final bool summaryOnlyMode;
  final List<PreparationOrderMaterialLayer> preparationMaterialLayers;
  final Widget? outputProgress;
  final VoidCallback? onMaterialsLinked;
  final ValueChanged<String>? onWorkerMaterialUsed;
  final VoidCallback? onReceiveMaterial;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final createdAt = formatUnixSecondsLocalDateTime(order.createdAtUnix ?? 0);
    final createdAtValue = detailPending
        ? context.l10n.loading
        : createdAt.isEmpty
            ? context.l10n.adminText('detail.date_missing')
            : createdAt;
    final creator = order.createdBy;
    final creatorRole = creator == null
        ? ''
        : switch (creator.role) {
            'admin' ||
            'brigader' ||
            'sales_manager' ||
            'telegram' =>
              context.l10n.adminText('detail.creator_role.${creator.role}'),
            _ => creator.role,
          };
    final createdByValue = detailPending
        ? context.l10n.loading
        : creator == null || creatorRole.isEmpty || creator.displayName.isEmpty
            ? context.l10n.adminText('detail.creator_missing')
            : '$creatorRole · ${creator.displayName}';
    final cardUiState = presentationUiState ?? uiState;
    final rezkaInstructionLines = [
      if (workerMode && !detailPending && detailError == null)
        ..._scannedRezkaOutputLines(
          map: map,
          state: uiState,
          progress: previousProgressBatch,
          opening: openingWipBatch,
          apparatus: apparatusCatalog,
          l10n: context.l10n,
        ),
      ..._rezkaWipSplitInstructionLines(
        map: map,
        station: cardUiState.station,
        stageNodeId: cardUiState.stageNodeId,
        outputKadrCounts: cardUiState.rezkaOutputKadrCounts,
        l10n: context.l10n,
      ),
    ];
    final rezkaMergeStateLines = _rezkaMergeStateLines(
      inputLineage: cardUiState.rezkaInputLineage,
      l10n: context.l10n,
    );
    final laminationColdGlueWarning = !detailPending && detailError == null
        ? productionMapLaminationColdGlueWarning(
            map: map,
            station: cardUiState.station,
            stageNodeId: cardUiState.stageNodeId,
            apparatusCatalog: apparatusCatalog,
          )
        : null;
    Widget content(BuildContext context, ScrollController? controller) {
        return Stack(
            children: [
              ListView(
                controller: controller,
                shrinkWrap: summaryOnlyMode,
                padding: workerMode
                    ? WorkerOrderDetailViewport.listPadding
                    : summaryOnlyMode
                        ? const EdgeInsets.fromLTRB(18, 56, 18, 12)
                        : const EdgeInsets.fromLTRB(4, 56, 4, 24),
                children: [
                  if (detailError != null)
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(children: [
                        Text(detailError!),
                        if (onRetryDetail != null)
                          TextButton.icon(
                            key: const ValueKey('admin-sequence-detail-retry'),
                            onPressed: onRetryDetail,
                            icon: const Icon(Icons.refresh),
                            label: Text(context.l10n.retry),
                          ),
                      ]),
                    ),
                  if (summaryOnlyMode)
                    _TayyorlovSummaryOrderHeader(
                      map: map,
                      openedAt: detailPending ? '' : createdAt,
                      documentOrderNumber: order.documentOrderNumber,
                      orderImageBytes: orderImageBytes,
                      orderImageLoading: orderImageLoading,
                      onViewOrderImage: onViewOrderImage,
                      customerName: customerName,
                    ),
                  if (summaryOnlyMode) const Divider(height: 22),
                  if (!summaryOnlyMode && workerMode)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(
                          start: 14, bottom: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          _productionMapOrderImageThumbnail(
                            context: context,
                            imageBytes: orderImageBytes,
                            loading: orderImageLoading,
                            onTap: onViewOrderImage,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Padding(
                              padding:
                                  const EdgeInsetsDirectional.only(start: 2),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  UrduAwareText(
                                    '${context.l10n.productionText('worker.qr.report.order_number')}:',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          color: scheme.onSurfaceVariant,
                                          fontWeight: FontWeight.w500,
                                        ),
                                  ),
                                  Text(
                                    openedOrderDisplayCode(map).trim().isEmpty
                                        ? '-'
                                        : openedOrderDisplayCode(map).trim(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleLarge
                                        ?.copyWith(fontWeight: FontWeight.w600),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (wasteAction != null) wasteAction!,
                          if (onScannedWips != null) ...[
                            IconButton.filledTonal(
                              key: const ValueKey('production-order-scanned-wips'),
                              tooltip: context.l10n.productionText('worker.scanned_wip.title'),
                              onPressed: onScannedWips,
                              icon: const Icon(Icons.list_alt_rounded),
                            ),
                            const SizedBox(width: 8),
                          ],
                          WorkerOrderDetailCloseButton(
                            key: const ValueKey(
                              'production-order-detail-close',
                            ),
                            onPressed: onClose,
                          ),
                        ],
                      ),
                    ),
                  if (!summaryOnlyMode &&
                      workerMode &&
                      order.documentOrderNumber.isNotEmpty)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Padding(
                        padding:
                            const EdgeInsetsDirectional.fromSTEB(14, 0, 14, 10),
                        child: OrderDocumentNumberLabel(
                          number: order.documentOrderNumber,
                          showFullNumber: true,
                        ),
                      ),
                    ),
                  if (!summaryOnlyMode)
                    AnimatedSize(
                      key: const ValueKey(
                          'production-order-quick-scanner-motion'),
                      duration: AppMotion.medium,
                      curve: AppMotion.standardDecelerate,
                      alignment: Alignment.topCenter,
                      // Unmount the camera as soon as no scan task remains.
                      child: showQuickScanner
                          ? Column(
                              key: const ValueKey(
                                'production-order-quick-scanner-visible',
                              ),
                              children: [
                                ProductionQuickScannerPanel(
                                  statusText: quickScanStatus,
                                  busy: quickScanInFlight,
                                  feedback: quickScanFeedback,
                                  allowConcurrentDetections:
                                      allowConcurrentQuickScanner,
                                  allowManualEntry: !uiState.openingWipRequired,
                                  onCodeDetected: onQuickScan,
                                ),
                                const SizedBox(height: 10),
                              ],
                            )
                          : const SizedBox(
                              key: ValueKey(
                                'production-order-quick-scanner-hidden',
                              ),
                            ),
                    ),
                  if (!summaryOnlyMode && !detailPending && detailError == null &&
                      !map.id.startsWith('training-') && uiState.station.isNotEmpty &&
                      ((workerMode && AppSession.instance.profile?.role == UserRole.aparatchi) ||
                          AppSession.instance.profile?.isAdminOrBrigader == true) &&
                      const {'in_progress','paused','frozen','completed'}.contains(
                        queueStatesByApparatus[uiState.station]?[uiState.orderId] ?? queueStates[uiState.orderId]))
                    LayerRollJournalButton(
                      order: map.id, apparatus: uiState.station, stage: uiState.stageNodeId,
                      allowWrite: workerMode && actionsEnabled && uiState.contractSynchronized,
                    ),
                  if (uiState.contractSynchronized &&
                      queueActionControlsByApparatus[uiState.station]?[uiState.orderId]
                              ?.temporarilyPaused == true)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                      child: Chip(
                        key: const ValueKey('worker-temporarily-paused-status'),
                        avatar: const Icon(Icons.pause_circle_outline),
                        label: Text(context.l10n.productionText(
                            'worker.temporary_pause.status')),
                      ),
                    ),
                  if (!summaryOnlyMode)
                    _OrderStartUnifiedCard(
                      uiState: cardUiState,
                      outputProgress: outputProgress,
                      actionsEnabled: actionsEnabled,
                      apparatusCatalog: apparatusCatalog,
                      orderCode: openedOrderDisplayCode(map),
                      documentOrderNumber: order.documentOrderNumber,
                      orderImageBytes: orderImageBytes,
                      orderImageLoading: orderImageLoading,
                      onViewOrderImage: onViewOrderImage,
                      productTitle: openedOrderPrimaryTitle(
                        map,
                        l10n: context.l10n,
                      ),
                      customerName: customerName,
                      workerMode: workerMode,
                      qolipInRework: !detailPending &&
                          !workerMode &&
                          AppSession.instance.profile?.isAdminOrBrigader == true &&
                          order.qolipInRework,
                      showContractSyncProgress: showContractSyncProgress,
                      materialsLoading: materialsLoading,
                      materialsError: materialsError,
                      onReceiveMaterial: onReceiveMaterial,
                      materialStartReady: materialStartReady,
                      materialStartBlockingText: materialStartBlockingText,
                      blockingBusyDetailText: blockingBusyDetailText,
                      actionInFlight: actionInFlight,
                      materialIntakeInFlight: materialIntakeInFlight,
                      materialIntakeMode: materialIntakeMode,
                      intakeCandidatesExpanded: intakeCandidatesExpanded,
                      onToggleIntakeCandidatesExpanded:
                          onToggleIntakeCandidatesExpanded,
                      pauseLabel: pauseLabel,
                      previousProgressBatch: previousProgressBatch,
                      openingWipBatch: openingWipBatch,
                      openingWipBatches: openingWipBatches,
                      inputProgressBatches: inputProgressBatches,
                      inputProgressLoading: inputProgressLoading,
                      inputProgressError: inputProgressError,
                      requiresQolipScan: requiresQolipScan,
                      qolipScanned: qolipScanned,
                      automaticQolipContent: automaticQolipContent,
                      qolipCodes: qolipCodes,
                      onResetQolips: onResetQolips,
                      requiredQolips: requiredQolips,
                      qolipRequirementsLoaded: qolipRequirementsLoaded,
                      qolipRequirementsStatusText: qolipRequirementsStatusText,
                      startMaterialsExpanded: startMaterialsExpanded,
                      onToggleStartMaterialsExpanded:
                          onToggleStartMaterialsExpanded,
                      materialsExpanded: materialsExpanded,
                      onToggleMaterialsExpanded: onToggleMaterialsExpanded,
                      qolipsExpanded: qolipsExpanded,
                      onToggleQolipsExpanded: onToggleQolipsExpanded,
                      quickScanHighlight: quickScanHighlight,
                      attachedQolips: attachedQolips,
                      attachedQolipsLoading: attachedQolipsLoading,
                      attachedQolipsError: attachedQolipsError,
                      attachedQolipsExpanded: attachedQolipsExpanded,
                      onToggleAttachedQolipsExpanded:
                          onToggleAttachedQolipsExpanded,
                      rezkaInstructionLines: rezkaInstructionLines,
                      rezkaMergeStateLines: rezkaMergeStateLines,
                      laminationColdGlueWarning: laminationColdGlueWarning,
                      onMaterialIntake: onMaterialIntake,
                      onStart: onStart,
                      onPrintPreflightPassed: onPrintPreflightPassed,
                      onPrintPreflightFailed: onPrintPreflightFailed,
                      onPrintPreflightFreeze: onPrintPreflightFreeze,
                      onPause: onPause,
                      onMerge: onMerge,
                      onRollComplete: onRollComplete,
                      onComplete: onComplete,
                      onResume: onResume,
                      orderControlState: orderControlState,
                      allowMaterialUnlink: allowMaterialUnlink,
                      onUnlinkMaterial: onUnlinkMaterial,
                      unlinkingMaterialBarcode: unlinkingMaterialBarcode,
                      workerMaterialUsePanel: workerMode &&
                              !map.id.startsWith('training-') &&
                              onWorkerMaterialUsed != null &&
                              apparatusCatalog.any((row) =>
                                  row.id == uiState.station &&
                                  row.workerMaterialAssignmentAllowed)
                          ? IgnorePointer(
                              ignoring: !actionsEnabled,
                              child: ExcludeFocus(
                                excluding: !actionsEnabled,
                                child: WorkerMaterialUsePanel(
                                  key: ValueKey(
                                      'worker-material-use:${map.id}:${uiState.station}'),
                                  orderId: map.id,
                                  apparatusId: uiState.station,
                                  onMaterialsUsed: onWorkerMaterialUsed!,
                                ),
                              ),
                            )
                          : null,
                      materialLinkRequestPanel: workerMode &&
                              !apparatusCatalog.any((row) =>
                                  row.id == uiState.station &&
                                  row.workerMaterialAssignmentAllowed) &&
                              cardUiState.showStartMaterials &&
                              !map.id.startsWith('training-') &&
                              onMaterialsLinked != null
                          ? IgnorePointer(
                              ignoring: !actionsEnabled,
                              child: ExcludeFocus(
                                excluding: !actionsEnabled,
                                child: MaterialLinkRequestPanel(
                                  key: ValueKey(
                                      'material-link:${map.id}:${uiState.station}'),
                                  orderId: map.id,
                                  apparatusId: uiState.station,
                                  onMaterialsLinked: onMaterialsLinked!,
                                  allowNewRequests: materialLinkRequestAllowed,
                                ),
                              ),
                            )
                          : null,
                    ),
                  if (!summaryOnlyMode) const SizedBox(height: 4),
                  if (!workerMode &&
                      AppSession.instance.profile?.isAdminOrBrigader == true) ...[
                    _orderDetailSurfaceCard(
                      context: context,
                      child: Padding(
                        key: const ValueKey('production-order-created-at'),
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.event_outlined,
                                    size: 16, color: scheme.onSurfaceVariant),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    context.l10n.adminText('detail.created_at'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                            color: scheme.onSurfaceVariant),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 300),
                                    switchInCurve: Curves.easeOut,
                                    switchOutCurve: Curves.easeOut,
                                    transitionBuilder: (child, animation) =>
                                        FadeTransition(
                                      opacity: animation,
                                      child: child,
                                    ),
                                    layoutBuilder:
                                        (currentChild, previousChildren) =>
                                            Stack(
                                      alignment: AlignmentDirectional.centerEnd,
                                      children: [
                                        ...previousChildren,
                                        if (currentChild != null) currentChild,
                                      ],
                                    ),
                                    child: Text(
                                      createdAtValue,
                                      key: ValueKey(
                                          '${detailPending ? 'loading' : 'loaded'}:$createdAtValue'),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.end,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(
                                              fontWeight: FontWeight.w700),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              key:
                                  const ValueKey('production-order-created-by'),
                              children: [
                                Icon(Icons.person_outline,
                                    size: 16, color: scheme.onSurfaceVariant),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    context.l10n.adminText('detail.created_by'),
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                            color: scheme.onSurfaceVariant),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Flexible(
                                  child: Text(
                                    createdByValue,
                                    textAlign: TextAlign.end,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                  ],
                  if (AppSession.instance.profile?.isAdminOrBrigader == true &&
                      map.combo != null) ...[
                    _OrderComboDetailCard(
                      key: ValueKey('production-order-combo:${map.id}'),
                      map: map,
                    ),
                    const SizedBox(height: 4),
                  ],
                  if (summaryOnlyMode && detailPending && detailError == null)
                    const LinearProgressIndicator(),
                  _OrderSummaryCard(
                    detailPending: detailPending,
                    map: map,
                    workerMode: workerMode,
                    baseMetraj: baseMetraj,
                    orderKg: orderKg,
                    preparationMaterialLayers:
                        summaryOnlyMode ? preparationMaterialLayers : null,
                    expanded: !detailPending && summaryExpanded,
                    onToggleExpanded: onToggleSummaryExpanded,
                  ),
                  if (summaryOnlyMode) const SizedBox(height: 14),
                  if (summaryOnlyMode)
                    _TayyorlovFormulaButton(
                      map: map,
                      customerName: customerName,
                      noticeAnchorKey: noticeAnchorKey,
                    ),
                  if (summaryOnlyMode &&
                      map.id.trim().isNotEmpty &&
                      AppSession.instance.profile?.role ==
                          UserRole.tayyorlovMasteri &&
                      AppSession.instance.can('preparation.access') &&
                      RouteAccess.canOpen(AppRoutes.gscaleMode))
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: SpringPressable(
                        child: FilledButton.icon(
                          onPressed: () =>
                              _openMaterialOrderReceipt(context, order),
                          icon: const Icon(Icons.scale_outlined),
                          label: const UrduAwareText('Homashyo kirimi'),
                          style: appPillActionButtonStyle,
                        ),
                      ),
                    ),
                  if (!summaryOnlyMode && (!workerMode || summaryExpanded))
                    const SizedBox(height: 4),
                  if (!summaryOnlyMode)
                    _OrderMapProgressCard(
                      detailPending: detailPending,
                      order: order,
                      map: map,
                      orderControlState: orderControlState,
                      workerMode: workerMode,
                      steps: steps,
                      apparatusCatalog: apparatusCatalog,
                      orderId: uiState.orderId,
                      currentStation: uiState.station,
                      queueStates: queueStates,
                      queueStatesByApparatus: queueStatesByApparatus,
                      queueActionControlsByApparatus:
                          queueActionControlsByApparatus,
                      stageStates: stageStates,
                      currentStageNodeId: uiState.stageNodeId,
                      expanded: !detailPending &&
                          (workerMode ? summaryExpanded : mapExpanded),
                      onToggleExpanded: onToggleMapExpanded,
                      onTapApparatus: onTapMapApparatus,
                    ),
                ],
              ),
              if (summaryOnlyMode)
                PositionedDirectional(
                  top: 0,
                  start: 0,
                  end: 0,
                  height: 56,
                  child: ColoredBox(
                    color: scheme.surface,
                    child: Padding(
                      padding: const EdgeInsetsDirectional.only(start: 18, end: 56),
                      child: Row(children: [
                        Text(context.l10n.productionText('worker.order.code'),
                            style: Theme.of(context).textTheme.labelLarge),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(openedOrderDisplayCode(map),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(fontWeight: FontWeight.bold)),
                        ),
                      ]),
                    ),
                  ),
                ),
              if (!workerMode)
                Positioned(
                  top: 4,
                  right: 4,
                  child: IconButton.filledTonal(
                    key: const ValueKey('production-order-detail-close'),
                    tooltip: context.l10n.productionText('worker.action.close'),
                    onPressed: onClose,
                    icon: const Icon(Icons.close_rounded),
                  ),
                ),
            ],
        );
    }

    if (summaryOnlyMode) {
      return Material(
        key: noticeAnchorKey,
        color: scheme.surface,
        child: SafeArea(top: false, child: content(context, null)),
      );
    }
    return WorkerOrderDetailViewport(
      surfaceKey: noticeAnchorKey,
      builder: content,
    );
  }
}

class _OrderComboDetailCard extends StatefulWidget {
  const _OrderComboDetailCard({super.key, required this.map});

  final ProductionMapDefinition map;

  @override
  State<_OrderComboDetailCard> createState() => _OrderComboDetailCardState();
}

class _OrderComboDetailCardState extends State<_OrderComboDetailCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final combo = widget.map.combo!;
    final content = widget.map.products.isEmpty && canReadProductionComboCatalog
        ? ProductionComboCatalogSummary(itemCode: combo.itemCode, embedded: true)
        : ProductionComboSummary(
            combo: combo, products: widget.map.products, embedded: true);
    return _orderDetailSurfaceCard(
      context: context,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: _expanded,
            child: InkWell(
              key: const ValueKey('production-order-combo-toggle'),
              borderRadius: BorderRadius.circular(18),
              onTap: () => setState(() => _expanded = !_expanded),
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(14, 14, 10, 14),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        context.l10n.adminText('calculate.combo_details'),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    AnimatedRotation(
                      turns: _expanded ? 0.5 : 0,
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOutCubic,
                      child: Icon(Icons.keyboard_arrow_down_rounded,
                          color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: Visibility(
              visible: _expanded,
              maintainState: true,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                child: content,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Widget _productionMapOrderImageThumbnail({
  required BuildContext context,
  required Uint8List? imageBytes,
  required bool loading,
  required VoidCallback onTap,
}) {
  final scheme = Theme.of(context).colorScheme;
  final hasImage = imageBytes != null && imageBytes.isNotEmpty;
  final placeholder = Container(
    width: 44,
    height: 44,
    decoration: BoxDecoration(
      color: scheme.primaryContainer,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Icon(
      Icons.receipt_long_rounded,
      color: scheme.onPrimaryContainer,
    ),
  );
  final child = hasImage
      ? ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: ImageFade(
            image: MemoryImage(imageBytes),
            key: const ValueKey('production-order-detail-photo'),
            width: 44,
            height: 44,
            fit: BoxFit.cover,
            placeholder: placeholder,
            errorBuilder: (_, __) => Icon(
              Icons.broken_image_outlined,
              color: scheme.onSurfaceVariant,
            ),
          ),
        )
      : placeholder;
  return InkWell(
    key: const ValueKey('production-order-detail-photo-thumbnail'),
    borderRadius: BorderRadius.circular(12),
    onTap: onTap,
    child: SizedBox(width: 44, height: 44, child: child),
  );
}

void _showProductionMapOrderImageDialog(
  BuildContext context,
  ImageProvider image,
) {
  showDialog<void>(
    context: context,
    builder: (context) {
      final scheme = Theme.of(context).colorScheme;
      return Dialog.fullscreen(
        backgroundColor: scheme.surfaceContainerLowest,
        child: OrderImageViewer(image: image),
      );
    },
  );
}

class _TayyorlovSummaryOrderHeader extends StatelessWidget {
  const _TayyorlovSummaryOrderHeader({
    required this.map,
    required this.openedAt,
    required this.documentOrderNumber,
    required this.orderImageBytes,
    required this.orderImageLoading,
    required this.onViewOrderImage,
    required this.customerName,
  });

  final ProductionMapDefinition map;
  final String openedAt;
  final String documentOrderNumber;
  final Uint8List? orderImageBytes;
  final bool orderImageLoading;
  final VoidCallback onViewOrderImage;
  final String? customerName;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final customer = customerName?.trim() ?? '';
    final product = openedOrderPrimaryTitle(map, l10n: context.l10n).trim();
    return Row(
      children: [
        _productionMapOrderImageThumbnail(
          context: context,
          imageBytes: orderImageBytes,
          loading: orderImageLoading,
          onTap: onViewOrderImage,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (product.isNotEmpty)
                Text(product,
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700)),
              if (customer.isNotEmpty && customer != product)
                Text(customer,
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(color: scheme.onSurfaceVariant)),
              if (documentOrderNumber.isNotEmpty)
                OrderDocumentNumberLabel(
                  number: documentOrderNumber,
                  showFullNumber: true,
                ),
              if (openedAt.isNotEmpty) ...[
                const SizedBox(height: 4),
                Row(children: [
                  Icon(Icons.schedule_rounded, size: 16, color: scheme.primary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Wrap(spacing: 6, children: [
                      Text(context.l10n.productionText('worker.order.opened'),
                          style: theme.textTheme.bodySmall),
                      Text(openedAt,
                          style: theme.textTheme.labelMedium
                              ?.copyWith(color: scheme.primary)),
                    ]),
                  ),
                ]),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// "Formulalar" tugmasi. Avval bu orderning qaysi homashyosi so'raladi
/// (user'ga biriktirilganlar ichidan), keyin shu homashyo formulasi
/// sahifasi ochiladi. Formula shu (mahsulot, homashyo) scope'ga saqlanadi.
class _TayyorlovFormulaButton extends StatelessWidget {
  const _TayyorlovFormulaButton({
    required this.map,
    required this.customerName,
    required this.noticeAnchorKey,
  });
  final ProductionMapDefinition map;
  final String? customerName;
  final GlobalKey noticeAnchorKey;

  Future<void> _openForOrder(BuildContext context) async {
    final orderId = map.id.trim();
    if (orderId.isEmpty) {
      return;
    }
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );
    List<PreparationResponsibility> materials = const [];
    Object? loadError;
    try {
      materials = await MobileApi.instance.preparationOrderMaterials(orderId);
    } catch (e) {
      loadError = e;
    }
    if (!context.mounted) {
      return;
    }
    Navigator.of(context, rootNavigator: true).pop();
    if (loadError != null) {
      showTopNotice(
        context,
        loadError.toString(),
        anchorKey: noticeAnchorKey,
        tone: TopNoticeTone.error,
      );
      return;
    }
    if (materials.isEmpty) {
      showTopNotice(
        context,
        'Bu orderda sizga biriktirilgan homashyo topilmadi.',
        anchorKey: noticeAnchorKey,
        tone: TopNoticeTone.error,
      );
      return;
    }
    final picked = await _pickOrderHomashyo(context, materials);
    if (picked == null || !context.mounted) {
      return;
    }
    final materialName = picked.materialName.trim().isEmpty
        ? picked.materialId.trim()
        : picked.materialName.trim();
    await Navigator.of(context).push(
      PreparationOrderFormulaRoute(builder: (_) => PreparationFormulaVariantsScreen(
        orderId: orderId,
        orderCode: openedOrderDisplayCode(map).trim(),
        productCode: map.productCode.trim(),
        productTitle: openedOrderPrimaryTitle(map, l10n: context.l10n).trim(),
        materialId: picked.materialId,
        materialName: materialName,
        customerName: customerName,
      )),
    );
  }

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      key: const ValueKey('tayyorlov-formula-button'),
      onPressed: () => _openForOrder(context),
      icon: const Icon(Icons.functions_rounded),
      label: const UrduAwareText('Shnek formulalar'),
      style: appPillActionButtonStyle,
    );
  }
}

/// Homashyo tanlash ro'yxati — admin user list'ning o'zi
/// ([UserDirectoryRow]) reuse qilinadi, alohida style yozilmaydi.
/// Bitta homashyo bo'lsa ham ro'yxat ko'rsatiladi.
Future<PreparationResponsibility?> _pickOrderHomashyo(
  BuildContext context,
  List<PreparationResponsibility> materials,
) {
  return showModalBottomSheet<PreparationResponsibility>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    sheetAnimationStyle: kM3PickerSheetAnimation,
    builder: (sheetContext) => _OrderHomashyoPickerSheet(materials: materials),
  );
}

class _OrderHomashyoPickerSheet extends StatefulWidget {
  const _OrderHomashyoPickerSheet({required this.materials});
  final List<PreparationResponsibility> materials;

  @override
  State<_OrderHomashyoPickerSheet> createState() =>
      _OrderHomashyoPickerSheetState();
}

class _OrderHomashyoPickerSheetState extends State<_OrderHomashyoPickerSheet> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final query = _query.trim().toLowerCase();
    final filtered = query.isEmpty
        ? widget.materials
        : widget.materials
            .where((item) => '${item.materialName} ${item.materialId}'
                .toLowerCase()
                .contains(query))
            .toList(growable: false);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      minChildSize: 0.4,
      maxChildSize: 0.9,
      builder: (_, scrollController) => Container(
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: UrduAwareText(
                'Qaysi homashyo formulasi?',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: TextField(
                controller: _searchController,
                onChanged: (value) => setState(() => _query = value),
                decoration: InputDecoration(
                  hintText: localizeUrduUiText('Qidirish'),
                  prefixIcon: const Icon(Icons.search_rounded),
                ),
              ),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? const Center(
                      child: UrduAwareText('Topilmadi'),
                    )
                  : ListView.builder(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(4, 4, 4, 24),
                      itemCount: filtered.length,
                      itemBuilder: (_, index) {
                        final item = filtered[index];
                        final name = item.materialName.trim().isEmpty
                            ? item.materialId.trim()
                            : item.materialName.trim();
                        return UserDirectoryRow(
                          key: ValueKey('order-homashyo-${item.materialId}'),
                          slot: M3SegmentedListGeometry
                              .standaloneListSlotForIndex(
                            index,
                            filtered.length,
                          ),
                          item: AdminUserListEntry(
                            id: item.materialId,
                            name: name,
                            phone: '',
                            kind: AdminUserKind.supplier,
                            roleLabelOverride: 'Homashyo formulasi',
                          ),
                          onTap: () => Navigator.of(context).pop(item),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrderSummaryCard extends StatelessWidget {
  const _OrderSummaryCard({
    this.detailPending = false,
    required this.map,
    required this.workerMode,
    this.baseMetraj,
    this.orderKg,
    this.preparationMaterialLayers,
    required this.expanded,
    required this.onToggleExpanded,
  });
  final ProductionMapDefinition map;
  final bool detailPending;
  final bool workerMode;
  final double? baseMetraj;
  final double? orderKg;
  final List<PreparationOrderMaterialLayer>? preparationMaterialLayers;
  final bool expanded;
  final VoidCallback onToggleExpanded;

  List<Widget> _standardRows(
      BuildContext context, bool showCalculationDetails, int? plannedMeters) {
    final rows = <Widget>[];
    if (!showCalculationDetails && plannedMeters != null) {
      rows.add(_orderSummaryLengthRow(context, plannedMeters));
    }
    final resolvedOrderKg = orderKg ?? map.orderKg;
    if (resolvedOrderKg != null && resolvedOrderKg > 0) {
      rows.add(
        AppInfoRow(
          label: context.l10n.productionText('worker.summary.weight'),
          value: context.l10n.productionText(
            'worker.summary.weight_value',
            values: {'value': formatRawQuantity(resolvedOrderKg)},
          ),
          icon: Icons.scale_outlined,
        ),
      );
    }
    final rollCount = map.rollCount;
    final widthMm = map.widthMm;
    if (!showCalculationDetails && rollCount != null && rollCount > 0) {
      rows.add(
        AppInfoRow(
          label: context.l10n.productionText('worker.summary.shafts'),
          value: context.l10n.productionText(
            'worker.summary.shaft_value',
            values: {
              'count': formatRawQuantity(rollCount),
              'width': widthMm != null && widthMm > 0
                  ? formatRawQuantity(widthMm)
                  : '—',
            },
          ),
          icon: Icons.view_column_outlined,
        ),
      );
    }
    if (!detailPending) {
      rows.add(
        AppInfoRow(
          label: context.l10n.productionText('order.print_side'),
          value: context.l10n.productionText(
            _orderPrintSideLabelKey(map.standardPrintSide),
          ),
          icon: Icons.explore_outlined,
          valueFontWeight:
              map.standardPrintSide == false ? FontWeight.w700 : FontWeight.w500,
        ),
      );
    }
    return rows;
  }

  Widget _metresLine(BuildContext context, String label, double metres,
      {bool emphasis = false}) {
    final theme = Theme.of(context);
    final color =
        emphasis ? theme.colorScheme.primary : theme.colorScheme.onSurface;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(label,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: emphasis ? color : theme.colorScheme.onSurfaceVariant,
                  fontWeight: emphasis ? FontWeight.w600 : null,
                )),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: Text('${_cutNumber(metres)} m',
                textAlign: TextAlign.end,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: color,
                  fontWeight: emphasis ? FontWeight.bold : FontWeight.w600,
                )),
          ),
        ],
      ),
    );
  }

  Widget _layerSummary(
      BuildContext context, String title, PreparationLayerProgress? progress) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final status = switch (progress?.status) {
      'ready' => 'Tayyor',
      'partial' => 'Qisman tayyor',
      'running' => 'Ishlab chiqarilmoqda',
      'cutting' => 'Rezkada',
      'queued' => 'Navbatda',
      'free' => 'Bichilmagan',
      _ => 'Ma’lumot yetarli emas',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 2,
          children: [
            Text(title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                )),
            Text(status,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colors.primary,
                )),
          ],
        ),
        if (progress != null) ...[
          _metresLine(context, 'Tayyor', progress.ready),
          _metresLine(context, 'Ishda yoki navbatda', progress.queued),
          _metresLine(context, 'Rejalashtirilmagan', progress.remaining,
              emphasis: progress.remaining > 0),
        ],
      ],
    );
  }

  Widget _preparationSummary(BuildContext context,
      List<PreparationOrderMaterialLayer> layers, int? plannedMeters) {
    final l10n = context.l10n;
    final widthMm = map.widthMm;
    final materials = <String>[];
    for (final (index, layer) in layers.indexed) {
      final prefix = layers.length > 1 ? '${index + 1}. ' : '';
      final micron = layer.micron;
      final thickness = micron == null
          ? ''
          : ' — ${l10n.productionText('worker.summary.micron_value', values: {
                  'value': micron.toString(),
                })}';
      materials.add('$prefix${layer.materialName}$thickness');
    }
    final theme = Theme.of(context);
    Widget dimension(String label, String value) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  )),
              Text(value,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  )),
            ],
          ),
        );
    if (detailPending) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: onToggleExpanded,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(children: [
              dimension(
                  l10n.productionText('worker.summary.preparation_width'),
                  widthMm != null && widthMm > 0
                      ? l10n.adminText('training.width_value',
                          values: {'value': formatRawQuantity(widthMm)})
                      : '—'),
              dimension(
                  l10n.productionText('worker.summary.preparation_meters'),
                  plannedMeters == null
                      ? '—'
                      : l10n.productionText(
                          'worker.summary.preparation_meters_value',
                          values: {'value': _cutNumber(plannedMeters)})),
              Icon(expanded
                  ? Icons.expand_less_rounded
                  : Icons.expand_more_rounded),
            ]),
          ),
        ),
        if (expanded) ...[
          const Divider(height: 20),
          if (layers.any((layer) => layer.progress != null))
            for (final (index, layer) in layers.indexed) ...[
              if (index > 0) const Divider(height: 20),
              _layerSummary(context, materials[index], layer.progress),
            ]
          else
            AppInfoRow(
              label: l10n.adminText('label.raw_material'),
              value: materials.join('\n'),
              icon: Icons.layers_outlined,
            ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final layers = preparationMaterialLayers;
    final plannedMeters =
        _workerOrderPlannedMeters(baseMetraj ?? map.baseLength);
    if (layers != null) {
      return _preparationSummary(context, layers, plannedMeters);
    }
    final showCalculationDetails =
        !workerMode && AppSession.instance.profile?.isAdminOrBrigader == true;
    final rows = _standardRows(context, showCalculationDetails, plannedMeters);
    if (!detailPending && rows.isEmpty && !showCalculationDetails) {
      return const SizedBox.shrink();
    }
    return _orderDetailSurfaceCard(
      context: context,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ExpandableSectionHeader(
            expanded: expanded,
            onTap: detailPending ? null : onToggleExpanded,
            title: context.l10n.productionText(
              workerMode
                  ? 'worker.summary.expected.result_title'
                  : 'worker.summary.expected.title',
            ),
            titleStyle: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w500,
            ),
            subtitle: showCalculationDetails
                ? null
                : context.l10n
                    .productionText('worker.summary.expected.subtitle'),
            subtitleStyle: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w400,
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: expanded
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (showCalculationDetails)
                          _OrderCalculationDetails(
                            map: map,
                            plannedMeters: plannedMeters,
                            summaryRows: rows,
                          )
                        else
                          ...rows,
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

class _SequenceStepTile extends StatelessWidget {
  const _SequenceStepTile({
    required this.node,
    required this.operation,
    required this.index,
    required this.isLast,
    required this.status,
    required this.current,
    required this.isDone,
    this.printPreflightPassed = false,
    this.displayStatus,
    this.wipFacts,
    this.onTap,
    this.onLongPress,
  });
  final ProductionMapNode node;
  final String operation;
  final int index;
  final bool isLast;
  final ApparatusQueueOrderState? status;
  final bool current;
  final bool isDone;
  final bool printPreflightPassed;
  final FactoryMapStatus? displayStatus;
  final ProductionMapStageWipFacts? wipFacts;
  bool get _colourMatched =>
      status == ApparatusQueueOrderState.printPreflight && printPreflightPassed;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  static const _completedGreen = Color(0xFF2E7D32);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    const chipPadding = EdgeInsets.symmetric(horizontal: 8, vertical: 4);
    final chipStyle = theme.textTheme.labelSmall?.copyWith(
      fontWeight: FontWeight.w800,
    );
    final icon = _nodeIcon(node);
    final content = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            _StepNodeCircle(
              icon: icon,
              current: current,
              isDone: isDone,
              status: status,
            ),
            if (!isLast)
              Container(
                width: 2.5,
                height: 30,
                margin: const EdgeInsets.symmetric(vertical: 4),
                decoration: BoxDecoration(
                  color: isDone ? _completedGreen : scheme.outlineVariant,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
          ],
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (current)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: AppStatusChip(
                      padding: chipPadding,
                      textStyle: chipStyle,
                      label: context.l10n.productionText(
                        'worker.detail.current_machine',
                      ),
                      foreground: scheme.onPrimaryContainer,
                      background: scheme.primaryContainer,
                    ),
                  ),
                Text(
                  node.title.trim().isEmpty
                      ? context.l10n.productionText(
                          'worker.detail.step',
                          values: {'step': index + 1},
                        )
                      : node.title.trim(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: isDone && !current
                        ? scheme.onSurfaceVariant
                        : scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  _kindLabel(context, node),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if ((status != null || displayStatus != null) &&
                    node.kind == 'apparatus')
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: AppStatusChip(
                      padding: chipPadding,
                      textStyle: chipStyle,
                      label: _statusLabel(
                          context, status ?? ApparatusQueueOrderState.pending),
                      foreground: _statusForeground(scheme),
                      background: _statusBackground(scheme),
                    ),
                  ),
                if (wipFacts case final facts?) ...[
                  if (facts.produced > 0)
                    Text(
                        context.l10n.adminText('factory_map.wip.produced',
                            values: {'count': facts.produced}),
                        key: ValueKey('map-wip-produced-${node.id}'),
                        style: theme.textTheme.bodySmall),
                  if (facts.waitingInput +
                          facts.inUseInput +
                          facts.processedInput >
                      0)
                    Text(
                        context.l10n
                            .adminText('factory_map.wip.input', values: {
                          'waiting': facts.waitingInput,
                          'inUse': facts.inUseInput,
                          'processed': facts.processedInput,
                        }),
                        key: ValueKey('map-wip-input-${node.id}'),
                        style: theme.textTheme.bodySmall),
                ],
              ],
            ),
          ),
        ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color:
              current ? scheme.primaryContainer.withValues(alpha: 0.28) : null,
          borderRadius: BorderRadius.circular(14),
          border:
              current ? Border.all(color: scheme.primary, width: 1.5) : null,
        ),
        child: InkWell(
          key: node.kind == 'apparatus'
              ? ValueKey(
                  'production-map-apparatus-${_orderMapNodeStationId(node)}',
                )
              : null,
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          onLongPress: onLongPress,
          child: Padding(
            padding: current
                ? const EdgeInsets.fromLTRB(10, 8, 10, 8)
                : EdgeInsets.zero,
            child: content,
          ),
        ),
      ),
    );
  }

  IconData _nodeIcon(ProductionMapNode node) {
    return switch (node.kind) {
      'start' => Icons.play_circle_outline_rounded,
      'end' => Icons.flag_circle_outlined,
      'apparatus' => apparatusUsesLaminationWorkflow(operation)
          ? Icons.layers_outlined
          : operation == 'cut'
              ? Icons.content_cut_outlined
              : Icons.print_outlined,
      _ => Icons.account_tree_outlined,
    };
  }

  Color _statusForeground(ColorScheme scheme) {
    if (displayStatus != null) return Color(displayStatus!.colorValue);
    if (_colourMatched) return const Color(0xFF163311);
    return switch (status) {
      ApparatusQueueOrderState.printPreflight => const Color(0xFF343D60),
      ApparatusQueueOrderState.inProgress => const Color(0xFF8A4B00),
      ApparatusQueueOrderState.paused => const Color(0xFF9B1C1C),
      ApparatusQueueOrderState.frozen => const Color(0xFF1565C0),
      ApparatusQueueOrderState.completed => _completedGreen,
      ApparatusQueueOrderState.pending => scheme.onPrimaryContainer,
      null => scheme.onSurfaceVariant,
    };
  }

  Color _statusBackground(ColorScheme scheme) {
    if (displayStatus != null) {
      return Color(displayStatus!.colorValue).withValues(alpha: 0.12);
    }
    if (_colourMatched) return const Color(0xFFEAF6DA);
    return switch (status) {
      ApparatusQueueOrderState.printPreflight => const Color(0xFFE5BFC4),
      ApparatusQueueOrderState.inProgress => const Color(0xFFFFECB3),
      ApparatusQueueOrderState.paused => const Color(0xFFFFCDD2),
      ApparatusQueueOrderState.frozen => const Color(0xFFBBDEFB),
      ApparatusQueueOrderState.completed => const Color(0xFFC8E6C9),
      ApparatusQueueOrderState.pending => scheme.primaryContainer,
      null => scheme.surfaceContainerHighest,
    };
  }

  String _statusLabel(
    BuildContext context,
    ApparatusQueueOrderState status,
  ) {
    if (displayStatus != null) {
      return context.l10n.adminText(displayStatus!.labelKey);
    }
    if (_colourMatched) {
      return context.l10n
          .productionText('worker.queue.status.print_preflight_passed');
    }
    return switch (status) {
      ApparatusQueueOrderState.printPreflight => context.l10n.productionText(
          'worker.queue.status.print_preflight',
        ),
      ApparatusQueueOrderState.inProgress => context.l10n.productionText(
          'worker.queue.status.in_progress',
        ),
      ApparatusQueueOrderState.paused => context.l10n.productionText(
          'worker.queue.status.paused',
        ),
      ApparatusQueueOrderState.frozen => context.l10n.productionText(
          'worker.freeze.active',
        ),
      ApparatusQueueOrderState.completed => context.l10n.productionText(
          'worker.queue.status.completed',
        ),
      ApparatusQueueOrderState.pending => context.l10n.productionText(
          'worker.queue.status.pending',
        ),
    };
  }

  String _kindLabel(BuildContext context, ProductionMapNode node) {
    return switch (node.kind) {
      'start' => context.l10n.productionText('worker.detail.kind.start'),
      'apparatus' => operation == 'glue'
          ? context.l10n.adminText('apparatus.group.glue')
          : operation == 'laminate'
              ? context.l10n.productionText('worker.detail.kind.lamination')
              : operation == 'cut'
                  ? context.l10n.productionText('worker.detail.kind.cutting')
                  : context.l10n.productionText('worker.detail.kind.machine'),
      'end' => context.l10n.productionText('worker.detail.kind.end'),
      _ => node.kind,
    };
  }
}

class _StepNodeCircle extends StatelessWidget {
  const _StepNodeCircle({
    required this.icon,
    required this.current,
    required this.isDone,
    required this.status,
  });
  final IconData icon;
  final bool current;
  final bool isDone;
  final ApparatusQueueOrderState? status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final inProgress = status == ApparatusQueueOrderState.inProgress;
    final paused = status == ApparatusQueueOrderState.paused;

    Color background;
    Color foreground;
    BoxBorder? border;

    if (isDone) {
      background = const Color(0xFFC8E6C9);
      foreground = const Color(0xFF2E7D32);
    } else if (current && inProgress) {
      background = const Color(0xFFFFECB3);
      foreground = const Color(0xFF8A4B00);
      border = Border.all(color: const Color(0xFFB26A00), width: 2);
    } else if (current && paused) {
      background = const Color(0xFFFFCDD2);
      foreground = const Color(0xFF9B1C1C);
      border = Border.all(color: const Color(0xFFC62828), width: 2);
    } else if (current) {
      background = scheme.primary;
      foreground = scheme.onPrimary;
    } else {
      background = scheme.surfaceContainerHighest;
      foreground = scheme.onSurfaceVariant;
      border = Border.all(color: scheme.outlineVariant);
    }

    return SizedBox.square(
      dimension: 36,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: background,
          shape: BoxShape.circle,
          border: border,
        ),
        child: Icon(
          isDone ? Icons.check_rounded : icon,
          size: 18,
          color: foreground,
        ),
      ),
    );
  }
}

Widget _orderDetailSurfaceCard({
  required BuildContext context,
  required Widget child,
  EdgeInsetsGeometry padding = const EdgeInsets.fromLTRB(14, 14, 14, 14),
}) {
  return WorkerOrderDetailCard(padding: padding, child: child);
}

class _RawMaterialAssignmentsExpansionBody extends StatelessWidget {
  const _RawMaterialAssignmentsExpansionBody({
    required this.assignments,
    required this.apparatusCatalog,
    required this.loading,
    required this.error,
    required this.emptyText,
    required this.scannedBarcodes,
    required this.allowUnlink,
    required this.onUnlink,
    required this.unlinkingBarcode,
  });
  final List<AdminRawMaterialAssignment> assignments;
  final List<AdminApparatus> apparatusCatalog;
  final bool loading;
  final String error;
  final String emptyText;
  final Set<String> scannedBarcodes;
  final bool allowUnlink;
  final void Function(AdminRawMaterialAssignment assignment)? onUnlink;
  final String unlinkingBarcode;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    if (loading) {
      return const InlineLoadingIndicator();
    }
    if (error.trim().isNotEmpty) {
      return Text(
        error,
        style: theme.textTheme.bodySmall?.copyWith(
          color: scheme.error,
          fontWeight: FontWeight.w600,
        ),
      );
    }
    if (assignments.isEmpty) {
      return Text(
        emptyText,
        style: theme.textTheme.bodySmall?.copyWith(
          color: scheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
      );
    }
    final balances = _rawMaterialBalances(assignments);
    final role = AppSession.instance.profile?.role;
    final groupedAssignments =
        role == UserRole.admin || role == UserRole.brigader || role == UserRole.materialTaminotchi
            ? _adminRawMaterialAssignmentGroups(
                assignments,
                apparatusCatalog,
              )
            : [
                _AdminRawMaterialAssignmentGroup(
                  label: '',
                  assignments: assignments,
                ),
              ];
    return Column(
      children: [
        if (balances.isNotEmpty) ...[
          _RawMaterialBalanceSummary(balances: balances),
          const SizedBox(height: 10),
        ],
        for (var groupIndex = 0;
            groupIndex < groupedAssignments.length;
            groupIndex++) ...[
          if (groupIndex > 0) const SizedBox(height: 14),
          if (groupedAssignments[groupIndex].label.isNotEmpty) ...[
            _AdminRawMaterialAssignmentGroupHeader(
              label: groupedAssignments[groupIndex].label,
              count: groupedAssignments[groupIndex].assignments.length,
            ),
            const SizedBox(height: 8),
          ],
          for (var index = 0;
              index < groupedAssignments[groupIndex].assignments.length;
              index++) ...[
            if (index > 0) const SizedBox(height: 8),
            _AssignedMaterialTile(
              assignment: groupedAssignments[groupIndex].assignments[index],
              scanned: scannedBarcodes.contains(
                groupedAssignments[groupIndex]
                    .assignments[index]
                    .barcode
                    .trim()
                    .toUpperCase(),
              ),
              allowUnlink: allowUnlink,
              onUnlink: onUnlink == null
                  ? null
                  : () => onUnlink!(
                        groupedAssignments[groupIndex].assignments[index],
                      ),
              unlinking: unlinkingBarcode ==
                  groupedAssignments[groupIndex]
                      .assignments[index]
                      .barcode
                      .trim()
                      .toUpperCase(),
            ),
          ],
        ],
      ],
    );
  }
}

class _AdminRawMaterialAssignmentGroup {
  const _AdminRawMaterialAssignmentGroup({
    required this.label,
    required this.assignments,
  });
  final String label;
  final List<AdminRawMaterialAssignment> assignments;
}

List<_AdminRawMaterialAssignmentGroup> _adminRawMaterialAssignmentGroups(
  List<AdminRawMaterialAssignment> assignments,
  List<AdminApparatus> apparatusCatalog,
) {
  final grouped = <String, List<AdminRawMaterialAssignment>>{};
  for (final assignment in assignments) {
    final label = _adminRawMaterialAssignmentGroupLabel(
      assignment.apparatus,
      apparatusCatalog,
    );
    grouped.putIfAbsent(label, () => []).add(assignment);
  }
  final entries = grouped.entries.toList()
    ..sort(
      (left, right) => _adminRawMaterialAssignmentGroupRank(left.key)
          .compareTo(_adminRawMaterialAssignmentGroupRank(right.key)),
    );
  return [
    for (final entry in entries)
      _AdminRawMaterialAssignmentGroup(
        label: entry.key,
        assignments: List<AdminRawMaterialAssignment>.unmodifiable(
          entry.value,
        ),
      ),
  ];
}

String _adminRawMaterialAssignmentGroupLabel(
  String apparatusId,
  List<AdminApparatus> apparatusCatalog,
) {
  final normalized = apparatusId.trim();
  final apparatus = _canonicalApparatusForId(apparatusCatalog, normalized);
  final operation = apparatus?.operation.trim().toLowerCase();
  if (operation == 'print') {
    return 'Bosma uchun biriktirilgan';
  }
  if (operation == 'laminate') {
    return 'Laminatsiya uchun biriktirilgan';
  }
  if (operation == 'cut') {
    return 'Rezka uchun biriktirilgan';
  }
  final displayTitle = apparatus?.name.trim() ?? '';
  return normalized.isEmpty
      ? 'Bosqichi ko‘rsatilmagan homashyolar'
      : '${displayTitle.isEmpty ? normalized : displayTitle} uchun biriktirilgan';
}

int _adminRawMaterialAssignmentGroupRank(String label) {
  return switch (label) {
    'Bosma uchun biriktirilgan' => 0,
    'Laminatsiya uchun biriktirilgan' => 1,
    'Rezka uchun biriktirilgan' => 2,
    _ => 3,
  };
}

String _localizedRawMaterialGroupLabel(BuildContext context, String label) {
  return switch (label) {
    'Bosma uchun biriktirilgan' => context.l10n.productionText(
        'worker.material.group.print',
      ),
    'Laminatsiya uchun biriktirilgan' => context.l10n.productionText(
        'worker.material.group.lamination',
      ),
    'Rezka uchun biriktirilgan' => context.l10n.productionText(
        'worker.material.group.cutting',
      ),
    'Bosqichi ko‘rsatilmagan homashyolar' => context.l10n.productionText(
        'worker.material.group.unknown',
      ),
    _ => label.endsWith(' uchun biriktirilgan')
        ? context.l10n.productionText(
            'worker.material.group.dynamic',
            values: {
              'apparatus': label.substring(
                0,
                label.length - ' uchun biriktirilgan'.length,
              ),
            },
          )
        : label,
  };
}

class _AdminRawMaterialAssignmentGroupHeader extends StatelessWidget {
  const _AdminRawMaterialAssignmentGroupHeader({
    required this.label,
    required this.count,
  });
  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            Icons.layers_outlined,
            size: 20,
            color: scheme.onPrimaryContainer,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _localizedRawMaterialGroupLabel(context, label),
              style: theme.textTheme.titleSmall?.copyWith(
                color: scheme.onPrimaryContainer,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Text(
            context.l10n.productionCount(count, kind: 'materials'),
            style: theme.textTheme.labelLarge?.copyWith(
              color: scheme.onPrimaryContainer,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _RezkaWipSplitInstruction extends StatelessWidget {
  const _RezkaWipSplitInstruction({required this.lines});
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.secondaryContainer.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.7),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.content_cut_rounded,
                  size: 20,
                  color: scheme.onSecondaryContainer,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    context.l10n.productionText('worker.map.cutting'),
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: scheme.onSecondaryContainer,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (var index = 0; index < lines.length; index++) ...[
              if (index > 0) const SizedBox(height: 4),
              Text(
                lines[index],
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSecondaryContainer,
                  fontWeight: index == 0 ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _RezkaMergeStateCard extends StatelessWidget {
  const _RezkaMergeStateCard({required this.lines});
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return DecoratedBox(
      key: const ValueKey('production-order-rezka-merge-state'),
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.7),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.link_rounded,
                  size: 20,
                  color: scheme.onTertiaryContainer,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    context.l10n.productionText('worker.merge_state.title'),
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: scheme.onTertiaryContainer,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (var index = 0; index < lines.length; index++) ...[
              if (index > 0) const SizedBox(height: 4),
              Text(
                lines[index],
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onTertiaryContainer,
                  fontWeight: index == 0 ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _LaminationColdGlueDiameterWarningCard extends StatelessWidget {
  const _LaminationColdGlueDiameterWarningCard({required this.warning});
  final LaminationColdGlueDiameterWarning warning;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final backgroundColor =
        isDark ? const Color(0xFF3E2A00) : const Color(0xFFFFF4D6);
    final borderColor =
        isDark ? const Color(0xFFF59E0B) : const Color(0xFFD97706);
    final foregroundColor =
        isDark ? const Color(0xFFFFE4A3) : const Color(0xFF5A3400);
    final max = '${warning.maxDiameterMm}';
    final apparatusName = warning.nextApparatusName.trim();
    final title = context.l10n.productionText(
      'worker.lamination.cold_glue_diameter.title',
      values: {'max': max},
    );
    final body = apparatusName.isNotEmpty
        ? context.l10n.productionText(
            'worker.lamination.cold_glue_diameter.body',
            values: {'apparatus': apparatusName, 'max': max},
          )
        : context.l10n.productionText(
            'worker.lamination.cold_glue_diameter.body_generic',
            values: {'max': max},
          );
    return DecoratedBox(
      key: const ValueKey('production-order-lamination-cold-glue-warning'),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor, width: 1.2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  size: 20,
                  color: foregroundColor,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: foregroundColor,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              body,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: foregroundColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
