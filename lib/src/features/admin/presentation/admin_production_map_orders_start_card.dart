part of 'admin_production_map_orders_screen.dart';

class _OrderStartUnifiedCard extends StatelessWidget {
  const _OrderStartUnifiedCard({
    required this.uiState,
    this.actionsEnabled = true,
    this.outputProgress,
    required this.apparatusCatalog,
    required this.orderCode,
    required this.orderImageBytes,
    required this.orderImageLoading,
    required this.onViewOrderImage,
    required this.productTitle,
    required this.customerName,
    required this.workerMode,
    this.qolipInRework = false,
    required this.showContractSyncProgress,
    required this.materialsLoading,
    required this.materialsError,
    required this.materialStartReady,
    required this.materialStartBlockingText,
    this.blockingBusyDetailText,
    required this.actionInFlight,
    required this.materialIntakeInFlight,
    required this.materialIntakeMode,
    required this.intakeCandidatesExpanded,
    required this.onToggleIntakeCandidatesExpanded,
    required this.pauseLabel,
    required this.previousProgressBatch,
    required this.openingWipBatch,
    required this.openingWipBatches,
    required this.inputProgressBatches,
    required this.inputProgressLoading,
    required this.inputProgressError,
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
    this.quickScanHighlight = ProductionQuickScanHighlight.none,
    this.attachedQolips = const [],
    this.attachedQolipsLoading = false,
    this.attachedQolipsError = '',
    this.attachedQolipsExpanded = false,
    this.onToggleAttachedQolipsExpanded,
    required this.rezkaInstructionLines,
    required this.rezkaMergeStateLines,
    this.laminationColdGlueWarning,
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
    this.materialLinkRequestPanel,
    this.workerMaterialUsePanel,
    this.onReceiveMaterial,
  });
  final List<AdminApparatus> apparatusCatalog;
  final String orderCode;
  final Uint8List? orderImageBytes;
  final bool orderImageLoading;
  final VoidCallback onViewOrderImage;
  final String productTitle;
  final String? customerName;
  final bool workerMode;
  final bool qolipInRework;
  final bool showContractSyncProgress;
  final bool materialsLoading;
  final String materialsError;
  final bool materialStartReady;
  final String materialStartBlockingText;
  // Uskuna band bo'lsa batafsil matn (topilmasa null).
  final String? blockingBusyDetailText;
  final bool actionInFlight;
  final bool materialIntakeInFlight;
  final bool materialIntakeMode;
  final bool intakeCandidatesExpanded;
  final VoidCallback onToggleIntakeCandidatesExpanded;
  final String pauseLabel;
  final AdminProgressBatch? previousProgressBatch;
  final AdminOpeningWipBatch? openingWipBatch;
  final List<AdminOpeningWipBatch> openingWipBatches;
  final List<AdminProgressBatch> inputProgressBatches;
  final bool inputProgressLoading;
  final String inputProgressError;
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
  final ProductionQuickScanHighlight quickScanHighlight;
  final List<QolipProduct> attachedQolips;
  final bool attachedQolipsLoading;
  final String attachedQolipsError;
  final bool attachedQolipsExpanded;
  final VoidCallback? onToggleAttachedQolipsExpanded;
  final List<String> rezkaInstructionLines;
  final List<String> rezkaMergeStateLines;
  final LaminationColdGlueDiameterWarning? laminationColdGlueWarning;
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
  final bool allowMaterialUnlink;
  final void Function(AdminRawMaterialAssignment assignment)? onUnlinkMaterial;
  final String unlinkingMaterialBarcode;
  final Widget? materialLinkRequestPanel;
  final Widget? workerMaterialUsePanel;
  final VoidCallback? onReceiveMaterial;

  final _ReadOnlyOrderDetailUiState uiState;
  final bool actionsEnabled;
  final Widget? outputProgress;

  Widget _workerStartMaterials(BuildContext context) {
    final assignments = uiState.assignedMaterialAssignments;
    final l10n = context.l10n;
    if (materialsLoading || materialsError.trim().isNotEmpty) {
      return _RawMaterialAssignmentsExpansionBody(
        assignments: const [],
        apparatusCatalog: apparatusCatalog,
        loading: materialsLoading,
        error: materialsError,
        emptyText: '',
        scannedBarcodes: const {},
        allowUnlink: false,
        onUnlink: null,
        unlinkingBarcode: '',
      );
    }
    if (assignments.isEmpty) {
      return Text(
        l10n.productionText('worker.materials.unassigned_order'),
        key: const ValueKey('production-materials-status'),
        style: Theme.of(context).textTheme.titleMedium,
      );
    }

    final notAtMachine =
        l10n.productionText('worker.error.material_not_at_machine');
    final waitingCount = assignments
        .where(
            (assignment) => assignment.executionStatus == 'awaiting_delivery')
        .length;
    final presentCount = assignments
        .where((assignment) =>
            const {'ready', 'in_use'}.contains(assignment.executionStatus))
        .length;
    // Older servers may omit execution status. Only use the explicit start
    // reason as a fallback. An empty eligible list does not prove delivery.
    final allAwaitingDelivery = waitingCount == assignments.length ||
        (materialStartBlockingText == notAtMachine &&
            assignments.every((assignment) => const {
                  '',
                  'compatible',
                  'awaiting_delivery',
                }.contains(assignment.executionStatus)));
    final startMaterialUnavailable =
        materialStartBlockingText == notAtMachine ||
            materialStartBlockingText ==
                l10n.productionText('worker.error.no_materials');
    final showBlockingReason = materialStartBlockingText.trim().isNotEmpty &&
        !startMaterialUnavailable;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ScannedItemsExpansionHeader(
          key: const ValueKey('production-materials-expansion'),
          title: allAwaitingDelivery
              ? notAtMachine
              : l10n.productionText('worker.materials.attached'),
          countText:
              l10n.productionCount(assignments.length, kind: 'materials'),
          countNumber: '${assignments.length}',
          countUnit: _countUnitForKind(l10n, 'materials'),
          showCount: !allAwaitingDelivery,
          expanded: materialsExpanded,
          highlighted:
              quickScanHighlight == ProductionQuickScanHighlight.materials,
          onTap: onToggleMaterialsExpanded,
        ),
        if (!allAwaitingDelivery && waitingCount > 0) ...[
          const SizedBox(height: 4),
          Text(
            l10n.productionText(
              presentCount > 0
                  ? 'worker.materials.delivery_progress'
                  : 'worker.materials.awaiting_delivery_count',
              values: {'present': presentCount, 'waiting': waitingCount},
            ),
            key: const ValueKey('production-materials-delivery-status'),
            style: theme.textTheme.bodyMedium,
          ),
        ] else if (!allAwaitingDelivery && startMaterialUnavailable) ...[
          const SizedBox(height: 4),
          Text(
            l10n.productionText('worker.materials.not_ready'),
            style: theme.textTheme.bodyMedium,
          ),
        ],
        if (uiState.materialRequiredCount > 0) ...[
          const SizedBox(height: 4),
          _ScannedItemsExpansionHeader(
            key: const ValueKey('production-start-materials-expansion'),
            title: l10n.productionText('worker.materials.scan_progress'),
            countText:
                '${uiState.scannedCount}/${uiState.materialRequiredCount}',
            expanded: false,
          ),
        ],
        if (showBlockingReason) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.errorContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              materialStartBlockingText,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onErrorContainer,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
        if (materialsExpanded) ...[
          const SizedBox(height: 12),
          _RawMaterialAssignmentsExpansionBody(
            assignments: assignments,
            apparatusCatalog: apparatusCatalog,
            loading: false,
            error: '',
            emptyText: '',
            scannedBarcodes: uiState.confirmedMaterialBarcodes,
            allowUnlink: allowMaterialUnlink,
            onUnlink: onUnlinkMaterial,
            unlinkingBarcode: unlinkingMaterialBarcode,
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final actionInFlight = this.actionInFlight || !actionsEnabled;
    final scannedQolipKeys = qolipCodes
        .map((code) => code.trim().toLowerCase())
        .where((code) => code.isNotEmpty)
        .toSet();
    final setIds = requiredQolips
        .where((q) => !q.isExtension)
        .map((q) => q.setId).toSet().toList();
    final showAlternatives = setIds.length > 1;
    final qolipProgressText = showAlternatives
        ? context.l10n.productionText('worker.mold.choose_set')
        : requiredQolips.isEmpty
        ? context.l10n.productionCount(qolipCodes.length, kind: 'molds')
        : context.l10n.productionText(
            'worker.mold.progress',
            values: {
              'scanned': qolipCodes.length,
              'required': requiredQolips.length,
            },
          );
    final orderControlBlocked =
        orderControlState != AdminOrderControlState.active;
    final isPrintApparatus = apparatusCatalog.any(
      (apparatus) =>
          apparatus.id.trim() == uiState.station &&
          apparatus.operation.trim().toLowerCase() == 'print',
    );
    final canSendOrderAlert = workerMode &&
        isPrintApparatus &&
        !orderControlBlocked &&
        uiState.contractSynchronized &&
        !uiState.orderId.startsWith('training-') &&
        (uiState.showStart ||
            uiState.showBackendBlockingState ||
            uiState.showPrintPreflightHold ||
            uiState.showPrintPreflightOutcome);
    final hasActions = uiState.showPrintPreflightHold ||
        uiState.showPrintPreflightOutcome ||
        uiState.showPrintPreflightFreeze ||
        uiState.showStart ||
        uiState.showPause ||
        uiState.showMerge ||
        uiState.showComplete ||
        uiState.showResume ||
        uiState.showWaitingForPrevious ||
        uiState.showWaitingForSequence;
    final showPreviousStageWaitingNotice = uiState.showWaitingForPrevious &&
        uiState.previousStage != null &&
        uiState.blockingReasonCode.trim() != 'waiting_opening_wip';
    final workerStartMaterials = workerMode && uiState.showStartMaterials;
    final materialNoticeInSection = workerStartMaterials &&
        const {
          'raw_material_assignment_required',
          'raw_materials_missing',
          'raw_material_groups_incomplete',
          'raw_materials_not_at_apparatus',
        }.contains(uiState.blockingReasonCode.trim()) &&
        (materialsLoading ||
            materialsError.trim().isNotEmpty ||
            uiState.assignedMaterialAssignments.isEmpty ||
            materialStartBlockingText.trim().isNotEmpty);
    final showQolipReworkNotice = !workerMode && qolipInRework;
    final showBackendBlockingNotice = showQolipReworkNotice ||
        (uiState.showBackendBlockingState &&
            !orderControlBlocked &&
            !showPreviousStageWaitingNotice &&
            !uiState.showWaitingForSequence &&
            !materialNoticeInSection);
    final backendBlockingText = showQolipReworkNotice
        ? context.l10n.productionErrorMessage('qolip_in_rework')
        : uiState.blockingReasonCode.trim().toLowerCase() == 'apparatus_busy' &&
                (blockingBusyDetailText?.trim().isNotEmpty == true)
            ? blockingBusyDetailText!
            : context.l10n.productionErrorMessage(
                uiState.blockingReasonCode,
                fallback: context.l10n
                    .productionText('worker.queue.action_unavailable'),
              );
    final showRezkaInputProgressScan = uiState.previousProgressRequired &&
        (uiState.showStart || uiState.showResume);
    final hasIntakeCandidates = uiState.intakeCandidateAssignments.isNotEmpty;
    final showMaterialIntake =
        uiState.materialIntakeAllowed && hasIntakeCandidates;
    final intakeCandidatesExpandable = materialsLoading ||
        materialsError.trim().isNotEmpty ||
        hasIntakeCandidates;
    final attachedMaterialsExpandable = materialsLoading ||
        materialsError.trim().isNotEmpty ||
        uiState.assignedMaterialAssignments.isNotEmpty ||
        materialLinkRequestPanel != null;
    final startMaterialsExpandable = uiState.materialAssignments.isNotEmpty;
    final qolipsExpandable = requiredQolips.isNotEmpty;
    final customer = customerName?.trim() ?? '';
    final product = productTitle.trim();
    final orderProductLabel = customer.isEmpty
        ? product
        : product.isEmpty
            ? customer
            : '$customer • $product';
    return _orderDetailSurfaceCard(
      context: context,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!workerMode) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _productionMapOrderImageThumbnail(
                  context: context,
                  imageBytes: orderImageBytes,
                  loading: orderImageLoading,
                  onTap: onViewOrderImage,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 94,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.l10n.productionText('worker.order.code'),
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: scheme.onSurface,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              orderCode.trim().isEmpty ? '-' : orderCode.trim(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 18),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 14),
                          child: Text(
                            orderProductLabel.isEmpty ? '-' : orderProductLabel,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Divider(
                height: 28,
                color: scheme.outlineVariant.withValues(alpha: 0.5)),
          ],
          if (orderControlBlocked) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.errorContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                orderControlState == AdminOrderControlState.frozen
                    ? context.l10n.productionText('worker.freeze.active')
                    : context.l10n.productionText('worker.freeze.requested'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onErrorContainer,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (workerMode)
            _OrdersConnectionProgress(
              key: const ValueKey('worker-contract-sync-progress-host'),
              active: showContractSyncProgress,
              delay: const Duration(seconds: 2),
              indicatorKey: const ValueKey('worker-contract-sync-progress'),
            ),
          if (laminationColdGlueWarning != null) ...[
            _LaminationColdGlueDiameterWarningCard(
              warning: laminationColdGlueWarning!,
            ),
            const SizedBox(height: 12),
          ],
          if (showBackendBlockingNotice) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                backendBlockingText,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (workerStartMaterials)
            _workerStartMaterials(context)
          else if (uiState.showStartMaterials) ...[
            _ScannedItemsExpansionHeader(
              key: const ValueKey('production-start-materials-expansion'),
              maxTitleLines: workerMode ? null : 1,
              title: context.l10n.productionText(
                startMaterialsExpandable || materialsLoading
                    ? 'worker.materials.start'
                    : 'worker.materials.start.empty',
              ),
              countText: materialsLoading
                  ? '..'
                  : '${uiState.scannedCount}/${uiState.materialRequiredCount}',
              countNumber: materialsLoading
                  ? '..'
                  : '${uiState.scannedCount}/${uiState.materialRequiredCount}',
              countUnit: '',
              isLoading: materialsLoading,
              expanded: startMaterialsExpandable && startMaterialsExpanded,
              highlighted:
                  quickScanHighlight == ProductionQuickScanHighlight.materials,
              onTap: startMaterialsExpandable
                  ? onToggleStartMaterialsExpanded
                  : null,
            ),
            if (startMaterialsExpandable && startMaterialsExpanded) ...[
              const SizedBox(height: 12),
              _RawMaterialAssignmentsExpansionBody(
                assignments: uiState.materialAssignments,
                apparatusCatalog: apparatusCatalog,
                loading: materialsLoading,
                error: materialsError,
                emptyText: context.l10n.productionText(
                  'worker.materials.start.empty',
                ),
                scannedBarcodes: uiState.confirmedMaterialBarcodes,
                allowUnlink: allowMaterialUnlink,
                onUnlink: onUnlinkMaterial,
                unlinkingBarcode: unlinkingMaterialBarcode,
              ),
            ],
            if (materialStartBlockingText.trim().isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: scheme.errorContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  materialStartBlockingText,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onErrorContainer,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
            Divider(
              height: 28,
              color: scheme.outlineVariant.withValues(alpha: 0.5),
            ),
          ] else if (uiState.showIntakeCandidates) ...[
            _ScannedItemsExpansionHeader(
              key: const ValueKey('production-intake-materials-expansion'),
              maxTitleLines: workerMode ? null : 1,
              title: context.l10n.productionText(
                intakeCandidatesExpandable
                    ? 'worker.materials.pending'
                    : 'worker.materials.pending.empty',
              ),
              countText: materialsLoading
                  ? '..'
                  : context.l10n.productionCount(
                      uiState.intakeCandidateAssignments.length,
                      kind: 'materials',
                    ),
              countNumber: materialsLoading
                  ? '..'
                  : '${uiState.intakeCandidateAssignments.length}',
              countUnit: _countUnitForKind(context.l10n, 'materials'),
              isLoading: materialsLoading,
              // 0 bo'lganda "0 ta" o'rniga qobiq fade bilan yo'qoladi.
              hideZeroCount: true,
              expanded: intakeCandidatesExpandable && intakeCandidatesExpanded,
              onTap: intakeCandidatesExpandable
                  ? onToggleIntakeCandidatesExpanded
                  : null,
            ),
            if (intakeCandidatesExpandable && intakeCandidatesExpanded) ...[
              const SizedBox(height: 12),
              _RawMaterialAssignmentsExpansionBody(
                assignments: uiState.intakeCandidateAssignments,
                apparatusCatalog: apparatusCatalog,
                loading: materialsLoading,
                error: materialsError,
                emptyText: context.l10n.productionText(
                  'worker.materials.pending.empty',
                ),
                scannedBarcodes: const {},
                allowUnlink: allowMaterialUnlink,
                onUnlink: onUnlinkMaterial,
                unlinkingBarcode: unlinkingMaterialBarcode,
              ),
            ],
            Divider(
              height: 28,
              color: scheme.outlineVariant.withValues(alpha: 0.5),
            ),
          ],
          if (!workerStartMaterials) ...[
            _ScannedItemsExpansionHeader(
              key: const ValueKey('production-materials-expansion'),
              maxTitleLines: workerMode ? null : 1,
              title: context.l10n.productionText(
                attachedMaterialsExpandable
                    ? 'worker.materials.attached'
                    : 'worker.materials.attached.empty',
              ),
              countText: materialsLoading
                  ? '..'
                  : context.l10n.productionCount(
                      uiState.assignedMaterialAssignments.length,
                      kind: 'materials',
                    ),
              countNumber: materialsLoading
                  ? '..'
                  : '${uiState.assignedMaterialAssignments.length}',
              countUnit: _countUnitForKind(context.l10n, 'materials'),
              isLoading: materialsLoading,
              // 0 bo'lganda "0 ta" o'rniga qobiq fade bilan yo'qoladi.
              hideZeroCount: true,
              expanded: attachedMaterialsExpandable && materialsExpanded,
              highlighted:
                  quickScanHighlight == ProductionQuickScanHighlight.materials,
              onTap: attachedMaterialsExpandable
                  ? onToggleMaterialsExpanded
                  : null,
              trailing:
                  !attachedMaterialsExpandable && onReceiveMaterial != null
                      ? TextButton(
                          key: const ValueKey('production-material-receive'),
                          onPressed: onReceiveMaterial,
                          child: Text(context.l10n.adminText('action.assign')),
                        )
                      : null,
            ),
            if (attachedMaterialsExpandable && materialsExpanded) ...[
              const SizedBox(height: 12),
              _RawMaterialAssignmentsExpansionBody(
                assignments: uiState.assignedMaterialAssignments,
                apparatusCatalog: apparatusCatalog,
                loading: materialsLoading,
                error: materialsError,
                emptyText: context.l10n.productionText(
                  'worker.materials.attached.empty',
                ),
                scannedBarcodes: uiState.confirmedMaterialBarcodes,
                allowUnlink: allowMaterialUnlink,
                onUnlink: onUnlinkMaterial,
                unlinkingBarcode: unlinkingMaterialBarcode,
              ),
            ],
          ],
          if (materialLinkRequestPanel != null)
            Offstage(
              key: const ValueKey('production-material-link-request'),
              offstage: !workerStartMaterials && !materialsExpanded,
              // Keep listening while collapsed so pushed approvals refresh the start card.
              child: materialLinkRequestPanel!,
            ),
          if (workerMaterialUsePanel != null) workerMaterialUsePanel!,
          if (canSendOrderAlert &&
              uiState.showStartMaterials &&
              !materialsLoading &&
              materialsError.trim().isEmpty &&
              uiState.assignedMaterialAssignments.isEmpty)
            OrderAlertButton(
              enabled: actionsEnabled,
              key: ValueKey(
                  'material-alert:${uiState.orderId}:${uiState.station}'),
              orderId: uiState.orderId,
              apparatusId: uiState.station,
              kind: OrderAlertKind.rawMaterial,
            ),
          if (!workerMode)
            Builder(
              builder: (context) {
                final attachedExpandable = attachedQolipsLoading ||
                    attachedQolipsError.trim().isNotEmpty ||
                    attachedQolips.isNotEmpty;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Divider(
                      height: 28,
                      color: scheme.outlineVariant.withValues(alpha: 0.5),
                    ),
                    _ScannedItemsExpansionHeader(
                      key: const ValueKey(
                        'production-attached-qolips-expansion',
                      ),
                      maxTitleLines: 1,
                      title: context.l10n.productionText(
                        attachedExpandable || attachedQolipsLoading
                            ? 'worker.molds.attached'
                            : 'worker.molds.attached.empty',
                      ),
                      countText: attachedQolipsLoading
                          ? '..'
                          : context.l10n.productionCount(
                              attachedQolips.length,
                              kind: 'molds',
                            ),
                      countNumber: attachedQolipsLoading
                          ? '..'
                          : '${attachedQolips.length}',
                      countUnit: _countUnitForKind(context.l10n, 'molds'),
                      isLoading: attachedQolipsLoading,
                      // 0 bo'lganda "0 ta" o'rniga qobiq fade bilan yo'qoladi.
                      hideZeroCount: true,
                      expanded: attachedExpandable && attachedQolipsExpanded,
                      onTap: attachedExpandable
                          ? onToggleAttachedQolipsExpanded
                          : null,
                    ),
                    if (attachedExpandable && attachedQolipsExpanded) ...[
                      const SizedBox(height: 12),
                      _AttachedQolipListBody(
                        qolips: attachedQolips,
                        loading: attachedQolipsLoading,
                        error: attachedQolipsError,
                        emptyText: context.l10n.productionText(
                          'worker.molds.attached.empty',
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          if ((uiState.showStart || uiState.showResume ||
                  uiState.showBackendBlockingState) &&
              automaticQolipContent != null) ...[
            const Divider(height: 28),
            automaticQolipContent!,
          ],
          if (automaticQolipContent == null &&
              (uiState.showStart || uiState.showResume) && requiresQolipScan) ...[
            Divider(
              height: 28,
              color: scheme.outlineVariant.withValues(alpha: 0.5),
            ),
            _ScannedItemsExpansionHeader(
              key: const ValueKey('production-qolips-expansion'),
              title: qolipsExpandable
                  ? context.l10n.productionText(showAlternatives
                      ? 'worker.mold.alternatives' : 'worker.molds')
                  : qolipRequirementsStatusText,
              countText: qolipProgressText,
              countNumber: qolipCodes.isEmpty && showAlternatives
                  ? '${setIds.length}'
                  : requiredQolips.isEmpty
                  ? '${qolipCodes.length}'
                  : '${qolipCodes.length}/${requiredQolips.length}',
              countUnit: showAlternatives
                  ? context.l10n.productionText('worker.mold.set_unit')
                  : requiredQolips.isEmpty
                  ? _countUnitForKind(context.l10n, 'molds')
                  : (context.l10n.isUzbek ? 'ta' : ''),
              expanded: qolipsExpandable && qolipsExpanded,
              highlighted:
                  quickScanHighlight == ProductionQuickScanHighlight.qolips,
              onTap: qolipsExpandable ? onToggleQolipsExpanded : null,
            ),
            if (qolipCodes.isNotEmpty && onResetQolips != null)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton.icon(
                  onPressed: actionInFlight ? null : onResetQolips,
                  icon: const Icon(Icons.swap_horiz_rounded),
                  label: Text(context.l10n.productionText('worker.mold.change_set')),
                ),
              ),
            if (qolipsExpandable && qolipsExpanded) ...[
              const SizedBox(height: 12),
              Column(
                children: [
                  for (var index = 0;
                      index < requiredQolips.length;
                      index++) ...[
                    if (index > 0) const SizedBox(height: 8),
                    if (requiredQolips[index].isExtension &&
                        (index == 0 || !requiredQolips[index - 1].isExtension))
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          context.l10n.qolipSharedSetText('extensions'),
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                      ),
                    if (!requiredQolips[index].isExtension && showAlternatives &&
                        (index == 0 || requiredQolips[index - 1].setId != requiredQolips[index].setId))
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          '${context.l10n.productionText("worker.mold.alternative_set")} ${setIds.indexOf(requiredQolips[index].setId) + 1}',
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                      ),
                    _ScannedQolipTile(
                      qolip: requiredQolips[index],
                      scanned: scannedQolipKeys.contains(
                        requiredQolips[index].qolipCode.trim().toLowerCase(),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ],
          if (canSendOrderAlert &&
              requiresQolipScan &&
              qolipRequirementsLoaded &&
              requiredQolips.isEmpty) ...[
            const SizedBox(height: 12),
            OrderAlertButton(
              enabled: actionsEnabled,
              key:
                  ValueKey('qolip-alert:${uiState.orderId}:${uiState.station}'),
              orderId: uiState.orderId,
              apparatusId: uiState.station,
              kind: OrderAlertKind.qolip,
            ),
          ],
          if (hasActions) ...[
            Divider(
                height: 28,
                color: scheme.outlineVariant.withValues(alpha: 0.5)),
            if (showRezkaInputProgressScan) ...[
              if (uiState.openingWipRequired)
                _OpeningWipQrTile(
                  previousStage: uiState.previousStage ?? '',
                  apparatusCatalog: apparatusCatalog,
                  ready: uiState.previousProgressReady,
                  batch: openingWipBatch,
                  availableBatches: openingWipBatches,
                  productionBatch: previousProgressBatch,
                  productionBatches: inputProgressBatches,
                  loading: inputProgressLoading,
                  error: inputProgressError,
                )
              else
                _PreviousProgressQrTile(
                  previousStage: uiState.previousStage ?? '',
                  apparatusCatalog: apparatusCatalog,
                  ready: uiState.previousProgressReady,
                  batch: previousProgressBatch,
                  availableBatches: inputProgressBatches,
                  loading: inputProgressLoading,
                  error: inputProgressError,
                ),
              const SizedBox(height: 10),
            ],
            AnimatedSize(
              key: const ValueKey('production-order-material-intake-motion'),
              duration: AppMotion.medium,
              curve: AppMotion.standardDecelerate,
              alignment: Alignment.topCenter,
              child: showMaterialIntake
                  ? Column(
                      key: const ValueKey(
                        'production-order-material-intake-visible',
                      ),
                      children: [
                        FilledButton.tonalIcon(
                          key: const ValueKey(
                            'receive-additional-raw-material',
                          ),
                          onPressed: actionInFlight || materialIntakeInFlight
                              ? null
                              : onMaterialIntake,
                          icon: materialIntakeInFlight
                              ? const SizedBox.square(
                                  dimension: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Icon(
                                  materialIntakeMode
                                      ? Icons.close_rounded
                                      : Icons.add_box_outlined,
                                ),
                          label: Text(
                            materialIntakeMode
                                ? context.l10n.productionText(
                                    'worker.action.close_scanner',
                                  )
                                : context.l10n.productionText(
                                    'worker.action.receive_material',
                                  ),
                          ),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(52),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                    )
                  : const SizedBox(
                      key: ValueKey('production-order-material-intake-hidden'),
                    ),
            ),
            if (rezkaInstructionLines.isNotEmpty) ...[
              _RezkaWipSplitInstruction(lines: rezkaInstructionLines),
              const SizedBox(height: 10),
            ],
            if (rezkaMergeStateLines.isNotEmpty) ...[
              _RezkaMergeStateCard(lines: rezkaMergeStateLines),
              const SizedBox(height: 10),
            ],
            if (uiState.showPrintPreflightFreeze)
              FilledButton.icon(
                key: const ValueKey(
                  'production-order-print-preflight-freeze',
                ),
                onPressed: actionInFlight ? null : onPrintPreflightFreeze,
                icon: const Icon(Icons.stop_circle_outlined),
                label: Text(
                  context.l10n.productionText(
                    'worker.freeze.print_preflight.action',
                  ),
                ),
                style: FilledButton.styleFrom(
                  minimumSize: Size.fromHeight(workerMode ? 58 : 52),
                  padding: workerMode
                      ? const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 16,
                        )
                      : null,
                  textStyle: workerMode
                      ? theme.textTheme.titleMedium?.copyWith(
                          fontSize: 22,
                          fontWeight: FontWeight.w600,
                        )
                      : null,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(
                      workerMode ? 28 : 14,
                    ),
                  ),
                ),
              ),
            AnimatedSize(
              key: const ValueKey('production-order-start-action-motion'),
              duration: AppMotion.medium,
              curve: AppMotion.standardDecelerate,
              alignment: Alignment.topCenter,
              child: uiState.showPrintPreflightOutcome
                  ? Row(
                      key: const ValueKey(
                        'production-order-print-preflight-outcome',
                      ),
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed:
                                actionInFlight ? null : onPrintPreflightPassed,
                            icon: const Icon(Icons.check_circle_outline),
                            label: Text(
                              context.l10n.productionText(
                                'worker.action.print_preflight_passed',
                              ),
                            ),
                            style: FilledButton.styleFrom(
                              minimumSize:
                                  Size.fromHeight(workerMode ? 58 : 52),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  workerMode ? 28 : 14,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed:
                                actionInFlight ? null : onPrintPreflightFailed,
                            icon: const Icon(Icons.cancel_outlined),
                            label: Text(
                              context.l10n.productionText(
                                'worker.action.print_preflight_failed',
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              minimumSize:
                                  Size.fromHeight(workerMode ? 58 : 52),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  workerMode ? 28 : 14,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    )
                  : uiState.showPrintPreflightHold ||
                          uiState.showStart
                      ? FilledButton.icon(
                          key: const ValueKey('production-order-start-action'),
                          onPressed: actionInFlight ||
                                  (uiState.showStart &&
                                      !uiState.showPrintPreflightHold &&
                                      (!materialStartReady ||
                                          (requiresQolipScan &&
                                              !qolipScanned) ||
                                          !uiState.previousProgressReady))
                              ? null
                              : onStart,
                          icon: Icon(
                            uiState.showPrintPreflightHold
                                ? Icons.colorize_rounded
                                : Icons.play_arrow_rounded,
                          ),
                          label: Text(
                            context.l10n.productionText(
                              uiState.showPrintPreflightHold
                                  ? 'worker.action.print_preflight'
                                  : 'worker.action.start',
                            ),
                          ),
                          style: FilledButton.styleFrom(
                            minimumSize: Size.fromHeight(workerMode ? 58 : 52),
                            padding: workerMode
                                ? const EdgeInsets.symmetric(
                                    horizontal: 20,
                                    vertical: 16,
                                  )
                                : null,
                            textStyle: workerMode
                                ? theme.textTheme.titleMedium?.copyWith(
                                    fontSize: 22,
                                    fontWeight: uiState.showPrintPreflightHold
                                        ? FontWeight.w400
                                        : FontWeight.w600,
                                  )
                                : null,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                workerMode ? 28 : 14,
                              ),
                            ),
                          ),
                        )
                      : const SizedBox(
                          key: ValueKey('production-order-start-action-hidden'),
                        ),
            ),
            if (outputProgress != null) ...[
              const SizedBox(height: 10),
              outputProgress!,
            ],
            AnimatedSize(
              key: const ValueKey('production-order-pause-complete-motion'),
              duration: AppMotion.medium,
              curve: AppMotion.standardDecelerate,
              alignment: Alignment.topCenter,
              child: uiState.showPause || uiState.showComplete
                  ? Column(
                      key: const ValueKey(
                        'production-order-pause-complete-visible',
                      ),
                      children: [
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            if (uiState.showPause)
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: actionInFlight ? null : onPause,
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: Size.fromHeight(
                                      workerMode ? 58 : 48,
                                    ),
                                    padding: workerMode
                                        ? const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 16,
                                          )
                                        : null,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(
                                        workerMode ? 28 : 14,
                                      ),
                                    ),
                                  ),
                                  child: Text(pauseLabel),
                                ),
                              ),
                            if (uiState.showPause && uiState.showComplete)
                              const SizedBox(width: 10),
                            if (uiState.showComplete)
                              Expanded(
                                child: FilledButton(
                                  onPressed: actionInFlight ? null : onComplete,
                                  style: FilledButton.styleFrom(
                                    minimumSize: Size.fromHeight(
                                      workerMode ? 58 : 48,
                                    ),
                                    padding: workerMode
                                        ? const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 16,
                                          )
                                        : null,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(
                                        workerMode ? 28 : 14,
                                      ),
                                    ),
                                  ),
                                  child: Text(
                                    context.l10n.productionText(
                                      'worker.action.complete',
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    )
                  : const SizedBox(
                      key: ValueKey('production-order-pause-complete-hidden'),
                    ),
            ),
            AnimatedSize(
              key: const ValueKey('production-order-merge-motion'),
              duration: AppMotion.medium,
              curve: AppMotion.standardDecelerate,
              alignment: Alignment.topCenter,
              child: uiState.showMerge
                  ? Column(
                      key: const ValueKey(
                        'production-order-merge-visible',
                      ),
                      children: [
                        const SizedBox(height: 10),
                        FilledButton.tonalIcon(
                          key: const ValueKey('production-order-merge-action'),
                          onPressed: actionInFlight ? null : onMerge,
                          icon: const Icon(Icons.link_rounded),
                          label: Text(
                            context.l10n.productionText(
                              'worker.action.merge',
                            ),
                          ),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ],
                    )
                  : const SizedBox(
                      key: ValueKey('production-order-merge-hidden'),
                    ),
            ),
            AnimatedSize(
              key: const ValueKey('production-order-resume-motion'),
              duration: AppMotion.medium,
              curve: AppMotion.standardDecelerate,
              alignment: Alignment.topCenter,
              child: uiState.showResume
                  ? Column(
                      key: const ValueKey('production-order-resume-visible'),
                      children: [
                        const SizedBox(height: 10),
                        FilledButton.icon(
                          onPressed: actionInFlight ||
                                  !materialStartReady ||
                                  !uiState.resumeWipReady ||
                                  (requiresQolipScan &&
                                      (!qolipScanned ||
                                          !qolipRequirementsLoaded))
                              ? null
                              : onResume,
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: Text(
                            context.l10n.productionText('worker.action.resume'),
                          ),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(52),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ],
                    )
                  : const SizedBox(
                      key: ValueKey('production-order-resume-hidden'),
                    ),
            ),
            if (showPreviousStageWaitingNotice) ...[
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.hourglass_top_rounded,
                    color: scheme.onSurfaceVariant,
                    size: 22,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      context.l10n.productionText(
                        'worker.waiting.previous',
                        values: {
                          'stage': canonicalApparatusDisplayLabel(
                            uiState.previousStage!,
                            apparatusCatalog,
                          ),
                        },
                      ),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            if (uiState.showWaitingForSequence) ...[
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.hourglass_top_rounded,
                    color: scheme.onSurfaceVariant,
                    size: 22,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      context.l10n.productionText('worker.waiting.sequence'),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }
}
