part of 'admin_production_map_orders_screen.dart';

class _OrdersModulePage extends StatelessWidget {
  const _OrdersModulePage({
    this.pendingOrders = const [],
    this.orderRows = const {},
    this.pendingRows = const [],
    this.onPendingRow,
    this.pendingOrdersError,
    this.onPendingOrder,
    this.onRetryPendingOrders,
    this.physics,
    required this.bottomPadding,
    required this.orders,
    required this.apparatusCatalog,
    required this.visibleOrders,
    required this.customerNameByMapId,
    required this.orderStatusesByOrderId,
    required this.orderControlsByOrderId,
    required this.queueStatesByApparatus,
    required this.stageStatesByOrderId,
    required this.queueActionControlsByApparatus,
    required this.visibleOrderIdsByApparatus,
    required this.onInfoOrder,
    required this.onLongPressOrder,
  });
  final double bottomPadding;
  final ScrollPhysics? physics;
  final List<PendingOrder> pendingOrders;
  final Map<String, AdminOrderListRow> orderRows;
  final List<AdminPendingOrderListRow> pendingRows;
  final ValueChanged<AdminPendingOrderListRow>? onPendingRow;
  final String? pendingOrdersError;
  final ValueChanged<PendingOrder>? onPendingOrder;
  final VoidCallback? onRetryPendingOrders;
  final List<ProductionMapSaved> orders;
  final List<AdminApparatus> apparatusCatalog;
  final List<ProductionMapSaved> visibleOrders;
  final Map<String, String> customerNameByMapId;
  final Map<String, AdminProductionOrderStatusDetail> orderStatusesByOrderId;
  final Map<String, AdminOrderControlState> orderControlsByOrderId;
  final Map<String, Map<String, String>> queueStatesByApparatus;
  final Map<String, Map<String, String>> stageStatesByOrderId;
  final Map<String, Map<String, AdminApparatusQueueOrderActionControl>>
      queueActionControlsByApparatus;
  final Map<String, List<String>> visibleOrderIdsByApparatus;
  final ValueChanged<ProductionMapSaved>? onInfoOrder;
  final ValueChanged<ProductionMapSaved> onLongPressOrder;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      key: const PageStorageKey('admin-opened-orders'),
      physics: physics,
      slivers: [SliverPadding(
      padding: EdgeInsets.fromLTRB(
        _openedOrderPanelCardGap,
        _openedOrderPanelTopGap,
        _openedOrderPanelCardGap,
        bottomPadding,
      ),
      sliver: SliverMainAxisGroup(slivers: [
        if (pendingOrdersError != null)
          SliverToBoxAdapter(child: ListTile(
              title: Text(pendingOrdersError!),
              trailing: IconButton(
                  onPressed: onRetryPendingOrders,
                  icon: const Icon(Icons.refresh)))),
        if (orders.isEmpty && pendingOrders.isEmpty && pendingRows.isEmpty)
          SliverToBoxAdapter(child: _EmptyOpenedOrders(
            message: context.l10n.adminText('production.open_empty'),
          ))
        else if (visibleOrders.isEmpty && pendingOrders.isEmpty && pendingRows.isEmpty)
          SliverToBoxAdapter(child: _EmptyOpenedOrders(
            message: context.l10n.adminText('production.search_empty'),
          ))
        else
          _OpenedOrderList(
            asSliver: true,
            pendingOrders: pendingOrders,
            orderRows: orderRows,
            pendingRows: pendingRows,
            onPendingRow: onPendingRow,
            onPendingOrder: onPendingOrder,
            orders: visibleOrders,
            apparatusCatalog: apparatusCatalog,
            customerNameByMapId: customerNameByMapId,
            orderStatusesByOrderId: orderStatusesByOrderId,
            orderControlsByOrderId: orderControlsByOrderId,
            queueStatesByApparatus: queueStatesByApparatus,
            stageStatesByOrderId: stageStatesByOrderId,
            queueActionControlsByApparatus: queueActionControlsByApparatus,
            visibleOrderIdsByApparatus: visibleOrderIdsByApparatus,
            onInfoOrder: onInfoOrder,
            onLongPressOrder: onLongPressOrder,
          ),
      ]))],
    );
  }
}

class _ProductionOrdersTabBar extends StatelessWidget {
  const _ProductionOrdersTabBar({
    required this.controller,
    required this.labels,
    required this.onTap,
    this.isScrollable = false,
  });

  final TabController controller;
  final Iterable<String> labels;
  final ValueChanged<int> onTap;
  final bool isScrollable;

  @override
  Widget build(BuildContext context) => Material(
        color: Theme.of(context).colorScheme.surfaceContainer,
        child: TabBar(
          controller: controller,
          onTap: onTap,
          isScrollable: isScrollable,
          tabAlignment: isScrollable ? TabAlignment.start : null,
          tabs: [for (final label in labels) Tab(height: 38, text: label)],
        ),
      );
}

class _AdminModulesBody extends StatelessWidget {
  const _AdminModulesBody({
    this.pageLoading = false,
    this.pageWrapper,
    this.movePageWrapper,
    this.pagedOrders,
    this.sequenceTotal,
    this.sequencePositions = const {},
    this.sequenceRows = const {},
    this.loadClosedDetail,
    this.pendingOrders = const [],
    this.orderRows = const {},
    this.pendingRows = const [],
    this.onPendingRow,
    this.pendingOrdersError,
    this.onPendingOrder,
    this.onRetryPendingOrders,
    required this.modules,
    required this.currentModule,
    required this.tabController,
    required this.bottomPadding,
    required this.orders,
    required this.searchQuery,
    required this.apparatus,
    required this.selectedApparatus,
    required this.completionRequests,
    required this.readOnly,
    required this.moveTopApparatus,
    required this.moveBottomApparatus,
    required this.selectedMoveOrderIds,
    required this.draggingMoveOrders,
    required this.draggingMoveSource,
    required this.closedOrders,
    required this.onSetModule,
    required this.ordersForApparatus,
    required this.moveOrdersForApparatus,
    required this.canMoveTo,
    required this.onSelectSequenceApparatus,
    required this.sequenceReorderEnabled,
    required this.onReorder,
    required this.onPickMoveTop,
    required this.onPickMoveBottom,
    required this.onToggleMoveSelection,
    required this.buildMoveDragPayload,
    required this.onMoveDragStarted,
    required this.onMoveDragEnded,
    required this.onMove,
    required this.customerNameByMapId,
    required this.queueStatesByApparatus,
    required this.stageStatesByOrderId,
    required this.queueActionControlsByApparatus,
    required this.visibleOrderIdsByApparatus,
    required this.orderStatusesByOrderId,
    this.sequenceInteractionHint,
    required this.orderControlsByOrderId,
    required this.workflowAudit,
    required this.workflowAuditError,
    required this.workflowAuditLoading,
    required this.onRefreshWorkflowAudit,
    required this.onInfoOrder,
    required this.onInfoSequenceOrder,
    required this.onLongPressSequenceOrder,
    required this.onLongPressOrder,
  });
  final bool pageLoading;
  final List<_OpenedOrderModule> modules;
  final Widget Function(_OpenedOrderModule, Widget)? pageWrapper;
  final Widget Function(bool, Widget)? movePageWrapper;
  final List<ProductionMapSaved>? pagedOrders;
  final int? sequenceTotal;
  final Map<String, int> sequencePositions;
  final Map<String, AdminSequenceListRow> sequenceRows;
  final Future<AdminClosedProductionOrder> Function(String)? loadClosedDetail;
  Widget _wrapModule(_OpenedOrderModule module, Widget child) =>
      pageWrapper?.call(module, child) ?? child;
  final List<PendingOrder> pendingOrders;
  final Map<String, AdminOrderListRow> orderRows;
  final List<AdminPendingOrderListRow> pendingRows;
  final ValueChanged<AdminPendingOrderListRow>? onPendingRow;
  final String? pendingOrdersError;
  final ValueChanged<PendingOrder>? onPendingOrder;
  final VoidCallback? onRetryPendingOrders;
  final _OpenedOrderModule currentModule;
  final TabController tabController;
  final double bottomPadding;
  final List<ProductionMapSaved> orders;
  final String searchQuery;
  final List<AdminApparatus> apparatus;
  final AdminApparatus? selectedApparatus;
  final List<AdminCompletionRequestNotification> completionRequests;
  final bool readOnly;
  final AdminApparatus? moveTopApparatus;
  final AdminApparatus? moveBottomApparatus;
  final Set<String> selectedMoveOrderIds;
  final List<ProductionMapSaved> draggingMoveOrders;
  final AdminApparatus? draggingMoveSource;
  final List<AdminClosedProductionOrder> closedOrders;
  final ValueChanged<_OpenedOrderModule> onSetModule;
  final List<ProductionMapSaved> Function(AdminApparatus apparatus)
      ordersForApparatus;
  final List<ProductionMapSaved> Function({
    required AdminApparatus source,
    required AdminApparatus target,
  }) moveOrdersForApparatus;
  final bool Function(
    ProductionMapSaved order,
    AdminApparatus target, {
    required AdminApparatus source,
  }) canMoveTo;
  final ValueChanged<AdminApparatus> onSelectSequenceApparatus;
  final bool sequenceReorderEnabled;
  final ReorderCallback onReorder;
  final VoidCallback onPickMoveTop;
  final VoidCallback onPickMoveBottom;
  final ValueChanged<String> onToggleMoveSelection;
  final _MoveDragPayload Function({
    required ProductionMapSaved order,
    required AdminApparatus source,
    required List<ProductionMapSaved> zoneOrders,
  }) buildMoveDragPayload;
  final ValueChanged<_MoveDragPayload> onMoveDragStarted;
  final VoidCallback onMoveDragEnded;
  final Future<void> Function({
    required List<ProductionMapSaved> orders,
    required AdminApparatus from,
    required AdminApparatus to,
  }) onMove;
  final ValueChanged<ProductionMapSaved> onInfoOrder;
  final void Function({
    required AdminApparatus apparatus,
    required ProductionMapSaved order,
  })? onInfoSequenceOrder;
  final Map<String, String> customerNameByMapId;
  final Map<String, Map<String, String>> queueStatesByApparatus;
  final Map<String, Map<String, String>> stageStatesByOrderId;
  final Map<String, Map<String, AdminApparatusQueueOrderActionControl>>
      queueActionControlsByApparatus;
  final Map<String, List<String>> visibleOrderIdsByApparatus;
  final Map<String, AdminProductionOrderStatusDetail> orderStatusesByOrderId;
  final void Function(AdminApparatus apparatus, ProductionMapSaved order)
      onLongPressSequenceOrder;
  final String? sequenceInteractionHint;
  final Map<String, AdminOrderControlState> orderControlsByOrderId;
  final AdminProductionWorkflowAuditReport? workflowAudit;
  final String? workflowAuditError;
  final bool workflowAuditLoading;
  final Future<void> Function() onRefreshWorkflowAudit;
  final ValueChanged<ProductionMapSaved> onLongPressOrder;
  String _moduleLabel(_OpenedOrderModule module) {
    return switch (module) {
      _OpenedOrderModule.sequence => 'Ketma-ketlik',
      _OpenedOrderModule.orders => 'Buyurtmalar',
      _OpenedOrderModule.move => 'Ko‘chirish',
      _OpenedOrderModule.closed => 'Yopilgan',
      _OpenedOrderModule.audit => 'Tekshiruv',
    };
  }

  @override
  Widget build(BuildContext context) {
    final activeOrders = orderRows.isNotEmpty
        ? pagedOrders ?? orders
        : _activeProductionMapOrders(
            orders: pagedOrders ?? orders,
            orderStatusesByOrderId: orderStatusesByOrderId,
            queueStatesByApparatus: queueStatesByApparatus,
          );
    final sequenceOrders = selectedApparatus == null
        ? const <ProductionMapSaved>[]
        : ordersForApparatus(selectedApparatus!);
    return Column(
      children: [
        if (modules.length > 1)
          _ProductionOrdersTabBar(
            controller: tabController,
            onTap: (index) => onSetModule(modules[index]),
            labels: modules.map(_moduleLabel),
          ),
        _OrdersConnectionProgress(active: pageLoading),
        Expanded(
          child: TabBarView(
            controller: tabController,
            children: [
              for (final module in modules)
                _wrapModule(module, switch (module) {
                  _OpenedOrderModule.sequence => _SequenceModulePage(
                      totalOrderCount: sequenceTotal,
                      sequenceRows: sequenceRows,
                      queueActionControls: queueActionControlsByApparatus[
                              selectedApparatus?.id.trim()] ??
                          const {},
                      bottomPadding: bottomPadding,
                      availableApparatus: apparatus,
                      apparatus: selectedApparatus,
                      completionRequests: completionRequests,
                      orders: sequenceOrders,
                      sequencePositions: sequencePositions,
                      searchQuery: searchQuery,
                      readOnly: readOnly || searchQuery.trim().isNotEmpty,
                      reorderEnabled: sequenceReorderEnabled,
                      stageStatesByOrderId: stageStatesByOrderId,
                      onSelectApparatus: onSelectSequenceApparatus,
                      onReorder: onReorder,
                      customerNameByMapId: customerNameByMapId,
                      queueStates: selectedApparatus == null
                          ? const {}
                          : _queueStatesForApparatus(
                              selectedApparatus!,
                              queueStatesByApparatus: queueStatesByApparatus,
                            ),
                      orderStatusesByOrderId: orderStatusesByOrderId,
                      interactionHint: sequenceInteractionHint,
                      orderControlsByOrderId: orderControlsByOrderId,
                      onInfoOrder: onInfoSequenceOrder == null
                          ? null
                          : (order) => onInfoSequenceOrder!(
                                apparatus: selectedApparatus!,
                                order: order,
                              ),
                      onLongPressOrder: (order) {
                        final target = selectedApparatus;
                        if (target != null) {
                          onLongPressSequenceOrder(target, order);
                        }
                      },
                    ),
                  _OpenedOrderModule.orders => _OrdersModulePage(
                      queueActionControlsByApparatus:
                          queueActionControlsByApparatus,
                      orderRows: orderRows,
                      pendingRows: pendingRows,
                      onPendingRow: onPendingRow,
                      pendingOrders: pendingOrders
                          .where((o) => o.matches(searchQuery))
                          .toList(),
                      pendingOrdersError: pendingOrdersError,
                      onPendingOrder: onPendingOrder,
                      onRetryPendingOrders: onRetryPendingOrders,
                      bottomPadding: bottomPadding,
                      orders: activeOrders,
                      apparatusCatalog: apparatus,
                      visibleOrders: _visibleOrders(
                        orders: activeOrders,
                        query: searchQuery,
                        customerNameByMapId: customerNameByMapId,
                      ),
                      customerNameByMapId: customerNameByMapId,
                      orderStatusesByOrderId: orderStatusesByOrderId,
                      orderControlsByOrderId: orderControlsByOrderId,
                      queueStatesByApparatus: queueStatesByApparatus,
                      stageStatesByOrderId: stageStatesByOrderId,
                      visibleOrderIdsByApparatus: visibleOrderIdsByApparatus,
                      onInfoOrder: onInfoOrder,
                      onLongPressOrder: onLongPressOrder,
                    ),
                  _OpenedOrderModule.move => _MoveModulePage(
                      paneWrapper: movePageWrapper,
                      topApparatus: moveTopApparatus,
                      bottomApparatus: moveBottomApparatus,
                      topOrders: moveTopApparatus == null ||
                              moveBottomApparatus == null
                          ? const []
                          : _visibleOrders(
                              orders: moveOrdersForApparatus(
                                source: moveTopApparatus!,
                                target: moveBottomApparatus!,
                              ),
                              query: searchQuery,
                              customerNameByMapId: customerNameByMapId,
                            ),
                      bottomOrders: moveTopApparatus == null ||
                              moveBottomApparatus == null
                          ? const []
                          : _visibleOrders(
                              orders: moveOrdersForApparatus(
                                source: moveBottomApparatus!,
                                target: moveTopApparatus!,
                              ),
                              query: searchQuery,
                              customerNameByMapId: customerNameByMapId,
                            ),
                      selectedOrderIds: selectedMoveOrderIds,
                      draggingOrders: draggingMoveOrders,
                      draggingSource: draggingMoveSource,
                      canMoveTo: (order, target, source) => canMoveTo(
                        order,
                        target,
                        source: source,
                      ),
                      onPickTop: onPickMoveTop,
                      onPickBottom: onPickMoveBottom,
                      onToggleSelect: onToggleMoveSelection,
                      buildDragPayload: buildMoveDragPayload,
                      onDragStarted: onMoveDragStarted,
                      onDragEnded: onMoveDragEnded,
                      onMove: onMove,
                    ),
                  _OpenedOrderModule.closed => _ClosedOrdersModulePage(
                      loadDetail: loadClosedDetail,
                      bottomPadding: bottomPadding,
                      closedOrders: closedOrders,
                      apparatusCatalog: apparatus,
                      visibleClosedOrders: _visibleClosedOrders(
                        orders: closedOrders,
                        query: searchQuery,
                      ),
                    ),
                  _OpenedOrderModule.audit => _WorkflowAuditModulePage(
                      bottomPadding: bottomPadding,
                      report: workflowAudit,
                      errorMessage: workflowAuditError,
                      loading: workflowAuditLoading,
                      onRefresh: onRefreshWorkflowAudit,
                    ),
                }),
            ],
          ),
        ),
      ],
    );
  }
}

class _WorkflowAuditModulePage extends StatelessWidget {
  const _WorkflowAuditModulePage({
    required this.bottomPadding,
    required this.report,
    required this.errorMessage,
    required this.loading,
    required this.onRefresh,
  });
  final double bottomPadding;
  final AdminProductionWorkflowAuditReport? report;
  final String? errorMessage;
  final bool loading;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final currentReport = report;
    return ListView(
      padding: EdgeInsets.fromLTRB(8, 8, 8, bottomPadding),
      children: [
        Card(
          color: scheme.surfaceContainerLowest,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      currentReport?.ok == true
                          ? Icons.verified_outlined
                          : Icons.warning_amber_rounded,
                      color: currentReport?.ok == true
                          ? scheme.primary
                          : scheme.error,
                      size: 30,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            currentReport == null
                                ? context.l10n.adminText(
                                    'production.audit_title',
                                  )
                                : currentReport.ok
                                    ? context.l10n.adminText(
                                        'production.audit_clean',
                                      )
                                    : context.l10n.adminText(
                                        'production.audit_issues',
                                      ),
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            context.l10n.adminText(
                              'production.audit_description',
                            ),
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: context.l10n.adminText(
                        'production.refresh_audit',
                      ),
                      onPressed: loading ? null : onRefresh,
                      icon: loading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.refresh),
                    ),
                  ],
                ),
                if (currentReport != null) ...[
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _AuditCountChip(
                        icon: Icons.receipt_long_outlined,
                        label: context.l10n.adminText('production.orders'),
                        value: currentReport.checkedOrderCount,
                      ),
                      _AuditCountChip(
                        icon: Icons.inventory_2_outlined,
                        label: context.l10n.adminText('production.batches'),
                        value: currentReport.checkedBatchCount,
                      ),
                      _AuditCountChip(
                        icon: Icons.play_circle_outline,
                        label: context.l10n.adminText('production.sessions'),
                        value: currentReport.checkedSessionCount,
                      ),
                      _AuditCountChip(
                        icon: Icons.report_problem_outlined,
                        label: context.l10n.adminText('production.errors'),
                        value: currentReport.totalViolations ?? currentReport.violations.length,
                      ),
                    ],
                  ),
                ],
                if (errorMessage != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    errorMessage!,
                    style: TextStyle(color: scheme.error),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (currentReport?.violations.isNotEmpty == true)
          for (final violation in currentReport!.violations)
            Card(
              color: scheme.surfaceContainerLowest,
              child: ListTile(
                leading: Icon(Icons.error_outline, color: scheme.error),
                title: Text(
                  _workflowAuditViolationText(violation.code),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  [
                    if (violation.orderId.isNotEmpty)
                      context.l10n.adminText(
                        'production.audit_order',
                        values: {'value': violation.orderId},
                      ),
                    if (violation.subject.isNotEmpty)
                      context.l10n.adminText(
                        'production.audit_object',
                        values: {'value': violation.subject},
                      ),
                  ].join(' • '),
                ),
              ),
            ),
        if (currentReport?.ok == true)
          Card(
            color: scheme.surfaceContainerLowest,
            child: ListTile(
              leading: Icon(Icons.check_circle_outline, color: scheme.primary),
              title: Text(
                context.l10n.adminText('production.audit_success'),
              ),
              subtitle: Text(
                context.l10n.adminText(
                  'production.audit_success_description',
                ),
              ),
            ),
          ),
        if (currentReport == null && errorMessage == null)
          const Padding(
            padding: EdgeInsets.only(top: 32),
            child: Center(child: CircularProgressIndicator()),
          ),
      ],
    );
  }
}

String _workflowAuditViolationText(String code) {
  return switch (code.trim().toLowerCase()) {
    'duplicate_active_queue_assignment' =>
      'Buyurtma bir nechta aparat navbatida faol yoki pauzadagi holatda turibdi',
    'blank_progress_batch_id' =>
      'Progress partiyada identifikator ko‘rsatilmagan',
    'duplicate_progress_batch_id' =>
      'Progress partiya identifikatori takrorlangan',
    'duplicate_qr_payload' =>
      'Bir progress QR kodi bir nechta partiyada ishlatilgan',
    'duplicate_active_order_session' =>
      'Buyurtma uchun bir nechta faol yoki pauzadagi sessiya mavjud',
    'blank_queue_apparatus' => 'Navbat guruhida aparat ko‘rsatilmagan',
    'blank_queue_order' => 'Navbatda buyurtma identifikatori bo‘sh',
    'unknown_order_queue_state' =>
      'Navbat holati mavjud bo‘lmagan buyurtmaga tegishli',
    'invalid_queue_state' => 'Navbat holati noto‘g‘ri',
    'queue_order_apparatus_mismatch' =>
      'Navbat holati buyurtma yo‘nalishida bo‘lmagan aparatga saqlangan',
    'blank_queue_sequence_order' =>
      'Aparat ketma-ketligida buyurtma identifikatori bo‘sh',
    'duplicate_queue_sequence_order' =>
      'Aparat ketma-ketligida buyurtma takrorlangan',
    'unknown_order_queue_sequence' =>
      'Ketma-ketlik mavjud bo‘lmagan buyurtmaga tegishli',
    'queue_sequence_apparatus_mismatch' =>
      'Ketma-ketlikdagi buyurtma bu aparat bosqichiga tegishli emas',
    'blank_run_session_id' => 'Ish sessiyasida identifikator ko‘rsatilmagan',
    'blank_run_session_apparatus' => 'Ish sessiyasida aparat ko‘rsatilmagan',
    'unknown_order_run_session' =>
      'Ish sessiyasi mavjud bo‘lmagan buyurtmaga tegishli',
    'run_session_apparatus_mismatch' =>
      'Faol yoki pauzadagi sessiya buyurtma yo‘nalishidan tashqaridagi aparatga biriktirilgan',
    'session_queue_state_mismatch' => 'Sessiya holati navbat holatiga mos emas',
    'completed_session_active_queue' =>
      'Tugallangan sessiya faol navbat holatini qoldirgan',
    'unknown_order_progress_batch' =>
      'Progress partiya mavjud bo‘lmagan buyurtmaga tegishli',
    'blank_progress_batch_apparatus' =>
      'Progress partiyada aparat ko‘rsatilmagan',
    'blank_progress_batch_session' =>
      'Progress partiyada sessiya ko‘rsatilmagan',
    'progress_batch_session_order_mismatch' =>
      'Progress partiya sessiyasi buyurtmaga mos emas',
    'progress_batch_session_not_found' =>
      'Progress partiya sessiyasi topilmadi',
    'progress_batch_apparatus_mismatch' =>
      'Progress partiya aparati sessiya yoki buyurtma bosqichiga mos emas',
    'progress_batch_status_action_mismatch' =>
      'Progress partiya holati va amali bir-biriga mos emas',
    'waiting_wip_has_owner' =>
      'Kutilayotgan WIP foydalanish yoki qayta ishlash egasiga biriktirilgan',
    'waiting_wip_missing_location' =>
      'Kutilayotgan WIP uchun joriy aparat ko‘rsatilmagan',
    'in_use_wip_missing_usage' =>
      'Ishlatilayotgan WIP uchun sessiya yoki aparat ko‘rsatilmagan',
    'in_use_wip_location_mismatch' =>
      'Ishlatilayotgan WIPning joriy aparati foydalanish egasiga mos emas',
    'in_use_wip_session_not_found' => 'Ishlatilayotgan WIP sessiyasi topilmadi',
    'processed_wip_missing_processor' =>
      'Qayta ishlangan WIP uchun sessiya yoki aparat ko‘rsatilmagan',
    'processed_wip_session_not_found' =>
      'Qayta ishlangan WIP sessiyasi topilmadi',
    'accepted_wip_missing_stock_id' =>
      'Ombor qabul qilgan WIP uchun tayyor mahsulot identifikatori ko‘rsatilmagan',
    'progress_batch_self_parent' =>
      'Progress partiya o‘zini ota partiya sifatida ko‘rsatgan',
    'progress_batch_parent_order_mismatch' =>
      'Progress partiya boshqa buyurtma partiyasiga ulanib qolgan',
    'progress_batch_parent_apparatus_mismatch' =>
      'Farzand progress partiya ota partiyaning keyingi aparatiga kirmaydi',
    'progress_batch_parent_not_found' =>
      'Progress partiyaning ota partiyasi topilmadi',
    'paused_session_progress_mismatch' =>
      'Pauzadagi sessiyaga mos pauza progress partiyasi topilmadi',
    'invalid_apparatus_transfer_receipt' =>
      'Aparat ko‘chirish qaydi to‘liq emas',
    'unknown_order_apparatus_transfer' =>
      'Aparat ko‘chirish qaydi mavjud bo‘lmagan buyurtmaga tegishli',
    'invalid_apparatus_transfer_route' =>
      'Aparat ko‘chirish yo‘nalishi noto‘g‘ri',
    'apparatus_transfer_missing_reason' =>
      'Aparat ko‘chirish sababi ko‘rsatilmagan',
    'apparatus_transfer_map_mismatch' =>
      'Aparat ko‘chirish qaydi buyurtma xaritasiga mos emas',
    'apparatus_transfer_session_mismatch' =>
      'Aparat ko‘chirish sessiyasi maqsadli aparatdagi pauza holatiga mos emas',
    'apparatus_transfer_progress_mismatch' =>
      'Aparat ko‘chirish progress partiyasi maqsadli aparatdagi pauza holatiga mos emas',
    'apparatus_transfer_queue_mismatch' =>
      'Aparat ko‘chirishdan keyin navbat holati noto‘g‘ri',
    'duplicate_capacity_profile' => 'Aparat uchun quvvat profili takrorlangan',
    'invalid_capacity_profile' =>
      'Aparat quvvati yoki samaradorlik qiymati noto‘g‘ri',
    'invalid_apparatus_downtime' =>
      'Aparat ishlamay qolish vaqti ma’lumotlari noto‘g‘ri',
    'unknown_order_schedule_reservation' =>
      'Rejalashtirilgan navbat mavjud bo‘lmagan buyurtmaga tegishli',
    'invalid_schedule_reservation' =>
      'Rejalashtirilgan navbat ma’lumotlari to‘liq yoki noto‘g‘ri',
    'duplicate_schedule_idempotency_key' =>
      'Rejalashtirilgan navbat amal kaliti takrorlangan',
    'capacity_overbooked' =>
      'Aparat quvvati bir vaqtdagi buyurtmalar bilan oshirib yuborilgan',
    _ => 'Ish jarayoni ma’lumotlarida nomuvofiqlik aniqlandi',
  };
}

class _AuditCountChip extends StatelessWidget {
  const _AuditCountChip({
    required this.icon,
    required this.label,
    required this.value,
  });
  final IconData icon;
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    return Chip(
      avatar: Icon(icon, size: 17),
      label: UrduAwareText('$label: $value'),
    );
  }
}

class _WorkerWatchBody extends StatelessWidget {
  const _WorkerWatchBody({
    this.ordersPage,
    this.compactList = false,
    this.displayStatesByApparatus = const {},
    this.sequencePositionsByApparatus = const {},
    this.queueLimit = WorkerQueueLimitStore.defaultLimit,
    required this.workActivityByApparatus,
    required this.queuePoliciesByApparatus,
    required this.workerRole,
    required this.workerRef,
    required this.apparatus,
    required this.assignedApparatus,
    required this.orders,
    required this.completedOrders,
    required this.sequenceByApparatus,
    required this.visibleOrderIdsByApparatus,
    required this.queueStatesByApparatus,
    required this.stageStatesByOrderId,
    required this.queueActionControlsByApparatus,
    required this.orderStatusesByOrderId,
    required this.orderControlsByOrderId,
    required this.searchQuery,
    required this.bottomPadding,
    required this.tabController,
    required this.onTapCompletedOrder,
    required this.onLongPressCompletedOrder,
    required this.onTapWatchOrder,
    required this.onLongPressWatchOrder,
  });
  final Map<String, Map<String, AdminQueueWorkActivity>>
  workActivityByApparatus;
  final Map<String, AdminApparatusQueuePolicy> queuePoliciesByApparatus;
  final String workerRole;
  final String workerRef;
  final Widget? ordersPage;
  final List<AdminApparatus> apparatus;
  final List<String> assignedApparatus;
  final List<ProductionMapSaved> orders;
  final List<AdminCompletedQueueOrder> completedOrders;
  final Map<String, List<String>> sequenceByApparatus;
  final Map<String, Map<String, int>> sequencePositionsByApparatus;
  final Map<String, List<String>> visibleOrderIdsByApparatus;
  final Map<String, Map<String, String>> queueStatesByApparatus;
  final Map<String, Map<String, String>> stageStatesByOrderId;
  final Map<String, Map<String, AdminApparatusQueueOrderActionControl>>
  queueActionControlsByApparatus;
  final Map<String, AdminProductionOrderStatusDetail> orderStatusesByOrderId;
  final Map<String, AdminOrderControlState> orderControlsByOrderId;
  final String searchQuery;
  final double bottomPadding;
  final TabController tabController;
  final ValueChanged<_WorkerCompletedOrderEntry> onTapCompletedOrder;
  final ValueChanged<_WorkerCompletedOrderEntry> onLongPressCompletedOrder;
  final void Function({
    required AdminApparatus apparatus,
    required ProductionMapSaved order,
  })
  onTapWatchOrder;
  final Future<void> Function({
    required AdminApparatus apparatus,
    required ProductionMapSaved order,
  })
  onLongPressWatchOrder;
  final int queueLimit;
  final bool compactList;
  final Map<String, Map<String, String>> displayStatesByApparatus;

  String _tabLabel(BuildContext context, _WorkerWatchTab tab) {
    if (tab.isOrders) return context.l10n.adminText('production.orders');
    if (tab.isCompleted) {
      return context.l10n.productionText('worker.queue.tab.completed');
    }
    return tab.apparatus!.name.trim();
  }

  List<T> _limitOrders<T>(Iterable<T> orders) =>
      (queueLimit == WorkerQueueLimitStore.allLimit
              ? orders
              : orders.take(queueLimit))
          .toList(growable: false);

  List<ProductionMapSaved> _ordersForApparatus(AdminApparatus item,
      {bool unfiltered = false}) {
    if (compactList) {
      final byId = {for (final order in orders) order.map.id: order};
      return [
        for (final id in visibleOrderIdsByApparatus[item.id] ?? const <String>[])
          if (byId[id] != null &&
              queueStatesByApparatus[item.id]?[id] != 'frozen' &&
              orderControlsByOrderId[id] != AdminOrderControlState.frozen)
            byId[id]!,
      ];
    }
    final visibleOrders = _productionMapOrdersForApparatus(
      orders: orders,
      apparatus: item,
      visibleOrderIdsByApparatus: visibleOrderIdsByApparatus,
      sequenceByApparatus: sequenceByApparatus,
      queuePoliciesByApparatus: queuePoliciesByApparatus,
      queueStatesByApparatus: queueStatesByApparatus,
      stageStatesByOrderId: stageStatesByOrderId,
      queueActionControlsByApparatus: queueActionControlsByApparatus,
      orderStatusesByOrderId: orderStatusesByOrderId,
      workerMode: true,
      orderControlsByOrderId: orderControlsByOrderId,
      excludeFrozen: true,
      query: unfiltered ? '' : searchQuery,
    );
    return unfiltered ? visibleOrders : _limitOrders(visibleOrders);
  }

  Map<String, int> _sequencePositionsForApparatus(AdminApparatus item) =>
      sequencePositionsByApparatus[item.id.trim()] ?? {
        // Legacy full snapshots still retain ranks across local search.
        for (final (index, order) in
            _ordersForApparatus(item, unfiltered: true).indexed)
          order.map.id.trim(): index + 1,
      };

  @override
  Widget build(BuildContext context) {
    final tabs = _workerWatchTabs(
      apparatus: apparatus,
      assignedApparatus: assignedApparatus,
      includeOrders: ordersPage != null,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          color: Theme.of(context).colorScheme.surfaceContainer,
          child: TabBar(
            controller: tabController,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelPadding: const EdgeInsets.symmetric(horizontal: 16),
            tabs: [
              for (final tab in tabs)
                Tab(height: 38, text: _tabLabel(context, tab)),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: tabController,
            children: [
              if (ordersPage != null) ordersPage!,
              for (final tab in tabs.where((tab) => !tab.isOrders))
                Builder(
                  builder: (context) => tab.isCompleted
                      ? _AparatchiCompletedOrdersPage(
                          orders: _limitOrders(_workerCompletedOrders(
                            orders: orders,
                            completedOrders: completedOrders,
                            apparatus: apparatus,
                            assignedApparatus: assignedApparatus,
                            orderControlsByOrderId: orderControlsByOrderId,
                            queueStatesByApparatus: queueStatesByApparatus,
                            queueActionControlsByApparatus:
                                queueActionControlsByApparatus,
                            orderStatusesByOrderId: orderStatusesByOrderId,
                            query: searchQuery,
                          )),
                          bottomPadding: bottomPadding,
                          onTapOrder: onTapCompletedOrder,
                          onLongPressOrder: onLongPressCompletedOrder,
                        )
                      : _AparatchiWatchSequencePage(
                          displayStates: displayStatesByApparatus[tab.apparatus!.id] ?? const {},
                          sequencePositions: _sequencePositionsForApparatus(tab.apparatus!),
                          queueActionControls:
                              queueActionControlsByApparatus[tab.apparatus!.id
                                  .trim()] ??
                              const {},
                          workActivity:
                              workActivityByApparatus[tab.apparatus!.id
                                  .trim()] ??
                              const {},
                          workerRole: workerRole,
                          workerRef: workerRef,
                          apparatus: tab.apparatus!,
                          orders: _ordersForApparatus(tab.apparatus!),
                          bottomPadding: bottomPadding,
                          isAssigned: _isAssignedWatchApparatus(
                            tab.apparatus!,
                            assignedApparatus: assignedApparatus,
                          ),
                          queueStates: _queueStatesForApparatus(
                            tab.apparatus!,
                            queueStatesByApparatus: queueStatesByApparatus,
                          ),
                          orderStatusesByOrderId: orderStatusesByOrderId,
                          orderControlsByOrderId: orderControlsByOrderId,
                          stageStatesByOrderId: stageStatesByOrderId,
                          onTapOrder: (order) => onTapWatchOrder(
                            apparatus: tab.apparatus!,
                            order: order,
                          ),
                          onLongPressOrder: (order) => unawaited(
                            onLongPressWatchOrder(
                              apparatus: tab.apparatus!,
                              order: order,
                            ),
                          ),
                        ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AparatchiWatchSequencePage extends StatelessWidget {
  const _AparatchiWatchSequencePage({
    this.displayStates = const {},
    this.sequencePositions = const {},
    required this.workActivity,
    required this.workerRole,
    required this.workerRef,
    required this.apparatus,
    required this.orders,
    required this.bottomPadding,
    required this.isAssigned,
    required this.queueStates,
    required this.queueActionControls,
    required this.orderStatusesByOrderId,
    required this.orderControlsByOrderId,
    required this.stageStatesByOrderId,
    required this.onTapOrder,
    required this.onLongPressOrder,
  });
  final Map<String, AdminQueueWorkActivity> workActivity;
  final Map<String, String> displayStates;
  final String workerRole;
  final String workerRef;
  final AdminApparatus apparatus;
  final Map<String, int> sequencePositions;
  final List<ProductionMapSaved> orders;
  final double bottomPadding;
  final bool isAssigned;
  final Map<String, String> queueStates;
  final Map<String, AdminApparatusQueueOrderActionControl> queueActionControls;
  final Map<String, AdminProductionOrderStatusDetail> orderStatusesByOrderId;
  final Map<String, AdminOrderControlState> orderControlsByOrderId;
  final Map<String, Map<String, String>> stageStatesByOrderId;
  final ValueChanged<ProductionMapSaved> onTapOrder;
  final ValueChanged<ProductionMapSaved> onLongPressOrder;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // The delegate keeps element identity when a live delta inserts, removes or
    // reorders rows. Only viewport/cache rows are built, not the whole queue.
    final indexByKey = <Key, int>{
      for (var index = 0; index < orders.length; index++)
        ValueKey('worker-order-${orders[index].map.id.trim()}'): index,
    };
    return ColoredBox(
      color: AppTheme.shellStart(context),
      child: CustomScrollView(
        key: PageStorageKey('worker-sequence-${apparatus.id.trim()}'),
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              _openedOrderPanelCardGap,
              _openedOrderPanelTopGap,
              _openedOrderPanelCardGap,
              bottomPadding,
            ),
            sliver: SliverMainAxisGroup(
              slivers: [
                if (isAssigned)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
                      child: Text(
                        context.l10n.productionText(
                          'worker.queue.your.apparatus',
                        ),
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                if (orders.isEmpty)
                  SliverToBoxAdapter(
                    child: _EmptyOpenedOrders(
                      message: context.l10n.productionText(
                        'worker.queue.empty.orders',
                        values: {'apparatus': apparatus.name.trim()},
                      ),
                    ),
                  )
                else
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) => Padding(
                        key: ValueKey(
                          'worker-order-${orders[index].map.id.trim()}',
                        ),
                        padding: EdgeInsets.only(
                          top: index == 0 ? 0 : M3SegmentedListGeometry.gap,
                        ),
                        child: _SequenceOrderRow(
                          slot:
                              M3SegmentedListGeometry.standaloneListSlotForIndex(
                                index,
                                orders.length,
                              ),
                          order: orders[index],
                          showApparatusCount: !isWorkerListPresentationOrder(orders[index]),
                          index: index,
                          position: sequencePositions[orders[index].map.id.trim()],
                          readOnly: true,
                          apparatusLabel: queueActionControls[
                                      orders[index].map.id.trim()]
                                  ?.temporarilyPaused == true ||
                                  (queueStates[orders[index].map.id.trim()] == 'paused' &&
                                      isWorkerListOrderTemporarilyPaused(
                                          orders[index], apparatus.id))
                              ? context.l10n.productionText(
                                  'worker.temporary_pause.status')
                              : '',
                          onTap: () => onTapOrder(orders[index]),
                          onLongPress: () => onLongPressOrder(orders[index]),
                          tone: displayStates.containsKey(orders[index].map.id)
                              ? _adminSequenceTone(
                                  // A successful temporary-pause POST can
                                  // precede the next compact display snapshot.
                                  queueStates[orders[index].map.id] == 'paused' &&
                                          displayStates[orders[index].map.id] ==
                                              'in_progress'
                                      ? 'paused'
                                      : displayStates[orders[index].map.id]!)
                              : _resolveWorkerOrderCardTone(
                            printPreflightPassed: _orderPrintPreflightPassed(
                              orderId: orders[index].map.id,
                              apparatusId: apparatus.id,
                              queueStates: {apparatus.id: queueStates},
                              controls: {apparatus.id: queueActionControls},
                            ),
                            workActivity:
                                workActivity[orders[index].map.id.trim()],
                            workerRole: workerRole,
                            workerRef: workerRef,
                            orderStatus:
                                orderStatusesByOrderId[orders[index].map.id
                                    .trim()],
                            orderControl: adminProductionMapOrderControlFor(
                              orderControlsByOrderId,
                              orders[index].map.id.trim(),
                            ),
                            apparatusState: _apparatusOrderCardState(
                              map: orders[index].map,
                              apparatusId: apparatus.id,
                              queueState: apparatusQueueOrderStateFromRaw(
                                queueStates[orders[index].map.id.trim()],
                              ),
                              stageStates: stageStatesByOrderId[
                                      orders[index].map.id.trim()] ??
                                  const {},
                              control: queueActionControls[
                                  orders[index].map.id.trim()],
                            ),
                          ),
                        ),
                      ),
                      childCount: orders.length,
                      findChildIndexCallback: (key) => indexByKey[key],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

enum _LaminatsiyaWorkerLongPressChoice {
  cancelStart,
  finishWork,
  continueRoll,
  removeRoll,
  temporaryPause,
  rePause,
  reclose,
}

enum _BosmaWorkerLongPressChoice {
  finishWork,
  astatkaReport,
  temporaryPause,
  rePause,
  reclose,
}

class _BosmaWorkerFinishSheet extends StatelessWidget {
  const _BosmaWorkerFinishSheet({
    required this.canFinish,
    this.canTemporaryPause = false,
    this.canRePause = false,
    this.canReclose = false,
  });

  final bool canFinish;
  final bool canTemporaryPause;
  final bool canReclose;
  final bool canRePause;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.productionText('worker.bosma.astatka.title'),
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(l10n.productionText('worker.finish.description')),
            const SizedBox(height: 16),
            if (canTemporaryPause)
              _WorkerTemporaryPauseButton(
                onPressed: () => Navigator.of(context)
                    .pop(_BosmaWorkerLongPressChoice.temporaryPause),
              ),
            if (canRePause)
              _WorkerRePauseButton(onPressed: () => Navigator.of(context)
                  .pop(_BosmaWorkerLongPressChoice.rePause)),
            if (canReclose)
              _WorkerRecloseButton(onPressed: () => Navigator.of(context)
                  .pop(_BosmaWorkerLongPressChoice.reclose)),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context)
                  .pop(_BosmaWorkerLongPressChoice.astatkaReport),
              icon: const Icon(Icons.assignment_outlined),
              label: Text(l10n.productionText('worker.bosma.astatka.title')),
            ),
            if (canFinish) ...[
              const SizedBox(height: 16),
              Text(l10n.productionText('worker.bosma.finish.description')),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: () => Navigator.of(context)
                    .pop(_BosmaWorkerLongPressChoice.finishWork),
                icon: const Icon(Icons.logout_rounded),
                label: Text(l10n.productionText('worker.finish.title')),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _LaminatsiyaWorkerFinishSheet extends StatelessWidget {
  const _LaminatsiyaWorkerFinishSheet({
    this.isRezka = false,
    this.isLamination = false,
    this.canTemporaryPause = false,
    this.canRePause = false,
    this.canReclose = false,
    this.canCancelStart = false,
    this.showWorkActions = true,
    this.rezkaSettings,
  });

  final bool canRePause;
  final bool canTemporaryPause;
  final bool isRezka;
  final bool canReclose;
  final bool isLamination;
  final bool canCancelStart;
  final bool showWorkActions;
  final Widget? rezkaSettings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final title = context.l10n.productionText(
      isRezka
          ? 'worker.rezka.astatka.title'
          : 'worker.laminatsiya.astatka.title',
    );
    final settings = rezkaSettings;
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (settings != null) settings,
        if (settings != null && showWorkActions) const Divider(height: 24),
        if (showWorkActions) ...[
          Text(
            title,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            context.l10n.productionText(
              isLamination
                  ? 'worker.lamination_astatka.description'
                  : 'worker.finish.description',
            ),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 16),
          if (canCancelStart)
            _WorkerCancelStartButton(
              onPressed: () =>
                  Navigator.of(context)
                      .pop(_LaminatsiyaWorkerLongPressChoice.cancelStart),
            ),
          if (canTemporaryPause)
            _WorkerTemporaryPauseButton(
              onPressed: () => Navigator.of(context)
                  .pop(_LaminatsiyaWorkerLongPressChoice.temporaryPause),
            ),
          if (canRePause)
            _WorkerRePauseButton(
              onPressed: () =>
                  Navigator.of(context)
                      .pop(_LaminatsiyaWorkerLongPressChoice.rePause),
            ),
          if (canReclose)
            _WorkerRecloseButton(
              onPressed: () =>
                  Navigator.of(context)
                      .pop(_LaminatsiyaWorkerLongPressChoice.reclose),
            ),
          FilledButton.icon(
            onPressed: () =>
                Navigator.of(context)
                    .pop(_LaminatsiyaWorkerLongPressChoice.finishWork),
            icon: const Icon(Icons.logout_rounded),
            label: Text(
              canReclose
                  ? context.l10n.productionText('worker.action.complete')
                  : title,
            ),
          ),
        ],
      ],
    );
    const padding = EdgeInsets.fromLTRB(20, 8, 20, 20);
    return SafeArea(
      child: settings == null
          ? Padding(padding: padding, child: content)
          : SingleChildScrollView(padding: padding, child: content),
    );
  }
}

enum _RezkaOrderOption {
  duplicateLabels('calculate.duplicate_rezka_labels'),
  includeBobina('calculate.include_bobina_in_net'),
  printSide('order.print_side');

  const _RezkaOrderOption(this.labelKey);

  final String labelKey;
}

class _RezkaOrderQuickSettings extends StatefulWidget {
  const _RezkaOrderQuickSettings({
    required this.map,
    required this.onSaved,
    this.showWorkOptions = true,
    this.showBobina = true,
  });

  final ProductionMapDefinition map;
  final VoidCallback onSaved;
  final bool showWorkOptions;
  final bool showBobina;

  @override
  State<_RezkaOrderQuickSettings> createState() =>
      _RezkaOrderQuickSettingsState();
}

class _RezkaOrderQuickSettingsState extends State<_RezkaOrderQuickSettings> {
  final _scope = currentSessionReadScope();
  late var _map = widget.map;
  bool _busy = false;
  bool _needsReopen = false;
  String? _error;

  Future<void> _confirmChange(_RezkaOrderOption option, bool enabled) async {
    if (_busy || _needsReopen || _scope != currentSessionReadScope()) return;
    final onSaved = widget.onSaved;
    final l10n = context.l10n;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final confirmed = await showM3ConfirmDialog(
        context: context,
        title: l10n.confirmTitle,
        message: option == _RezkaOrderOption.printSide
            ? l10n.productionText('order.print_side.confirm', values: {
                'side': l10n.productionText(_orderPrintSideLabelKey(enabled)),
              })
            : l10n.adminText(
                enabled
                    ? 'rezka_master.confirm_enable'
                    : 'rezka_master.confirm_disable',
                values: {'setting': l10n.adminText(option.labelKey)},
              ),
        cancelLabel: l10n.productionText('worker.action.cancel'),
        confirmLabel: l10n.productionText('worker.action.confirm'),
      );
      if (confirmed != true ||
          !mounted ||
          _scope != currentSessionReadScope()) {
        return;
      }
      if (option == _RezkaOrderOption.printSide) {
        await MobileApi.instance.rezkaMasterSavePrintSide(
          orderId: _map.id,
          standard: enabled,
          previous: _map.standardPrintSide,
        );
        if (_scope != currentSessionReadScope()) return;
        if (mounted) {
          setState(() => _map = _map.copyWith(standardPrintSide: enabled));
        }
        onSaved();
        return;
      }
      final nextDuplicate = option == _RezkaOrderOption.duplicateLabels
          ? enabled
          : _map.duplicateRezkaLabels == true;
      final nextIncludeBobina = option == _RezkaOrderOption.includeBobina
          ? enabled
          : _map.includeBobinaInNet == true;
      await _saveRezkaOrderOptions(
        _map,
        duplicateLabels: nextDuplicate,
        includeBobina: nextIncludeBobina,
      );
      if (_scope != currentSessionReadScope()) return;
      if (mounted) {
        setState(
          () => _map = _map.copyWith(
            duplicateRezkaLabels: nextDuplicate,
            includeBobinaInNet: nextIncludeBobina,
          ),
        );
      }
      onSaved();
    } catch (error) {
      if (!mounted || _scope != currentSessionReadScope()) return;
      setState(() {
        _error = _rezkaOrderSettingsError(context, error);
        _needsReopen =
            error is MobileApiException &&
            const {
              'print_side_changed',
              'rezka_order_settings_changed',
              'rezka_order_settings_order_finished',
            }.contains(error.code);
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabled = !_busy && !_needsReopen;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.l10n.adminText('rezka_master.order_settings'),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        if (widget.showWorkOptions)
          RezkaOrderOptionSwitches(
            showBobina: widget.showBobina,
            duplicateLabels: _map.duplicateRezkaLabels == true,
            includeBobina: _map.includeBobinaInNet == true,
            onDuplicateLabelsChanged: enabled
                ? (value) =>
                      _confirmChange(_RezkaOrderOption.duplicateLabels, value)
                : null,
            onIncludeBobinaChanged: enabled
                ? (value) =>
                      _confirmChange(_RezkaOrderOption.includeBobina, value)
                : null,
          ),
        Material(
          type: MaterialType.transparency,
          child: SwitchListTile.adaptive(
            key: const ValueKey('rezka-master-print-side'),
            contentPadding: EdgeInsets.zero,
            title: Text(context.l10n.productionText('order.print_side')),
            subtitle: Text(context.l10n.productionText(
              _orderPrintSideLabelKey(_map.standardPrintSide),
            )),
            value: _map.standardPrintSide == true,
            onChanged: enabled
                ? (value) => _confirmChange(_RezkaOrderOption.printSide, value)
                : null,
          ),
        ),
        if (_error != null)
          Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
      ],
    );
  }
}

class _LaminatsiyaWorkerHandoffSheet extends StatelessWidget {
  const _LaminatsiyaWorkerHandoffSheet({this.showAstatka = false});

  final bool showAstatka;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.l10n.productionText('worker.handoff.title'),
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              context.l10n.productionText('worker.handoff.description'),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => Navigator.of(context).pop(
                _LaminatsiyaWorkerLongPressChoice.continueRoll,
              ),
              icon: const Icon(Icons.play_arrow_rounded),
              label: Text(
                context.l10n.productionText('worker.handoff.continue'),
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).pop(
                _LaminatsiyaWorkerLongPressChoice.removeRoll,
              ),
              icon: const Icon(Icons.unarchive_rounded),
              label: Text(
                context.l10n.productionText('worker.handoff.detach'),
              ),
            ),
            if (showAstatka) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                key: const ValueKey('lamination-astatka-action'),
                onPressed: () => Navigator.of(context)
                    .pop(_LaminatsiyaWorkerLongPressChoice.finishWork),
                icon: const Icon(Icons.layers_outlined),
                label: Text(context.l10n
                    .productionText('worker.laminatsiya.astatka.title')),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AparatchiCompletedOrdersPage extends StatelessWidget {
  const _AparatchiCompletedOrdersPage({
    required this.orders,
    required this.bottomPadding,
    required this.onTapOrder,
    required this.onLongPressOrder,
  });
  final List<_WorkerCompletedOrderEntry> orders;
  final double bottomPadding;
  final ValueChanged<_WorkerCompletedOrderEntry> onTapOrder;
  final ValueChanged<_WorkerCompletedOrderEntry> onLongPressOrder;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return ColoredBox(
      color: AppTheme.shellStart(context),
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          _openedOrderPanelCardGap,
          _openedOrderPanelTopGap,
          _openedOrderPanelCardGap,
          bottomPadding,
        ),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
            child: Text(
              context.l10n.productionText('worker.queue.completed.heading'),
              style: theme.textTheme.labelLarge?.copyWith(
                color: scheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (orders.isEmpty)
            _EmptyOpenedOrders(
              message: context.l10n.productionText(
                'worker.queue.completed.empty',
              ),
            )
          else
            M3SegmentSpacedColumn(
              padding: EdgeInsets.zero,
              children: [
                for (var index = 0; index < orders.length; index++)
                  Builder(
                    key: ValueKey((
                      'worker-completed-order',
                      orders[index].order.map.id.trim(),
                      orders[index].apparatusId,
                    )),
                    builder: (context) {
                      final frozen = orders[index].isFrozen;
                      final partial = !frozen && orders[index].isInProgress;
                      final operation = orders[index].apparatus?.operation.trim();
                      final rezkaMaster = AppSession.instance.profile?.role ==
                          UserRole.rezkaMaster;
                      return _SequenceOrderRow(
                        slot:
                            M3SegmentedListGeometry.standaloneListSlotForIndex(
                          index,
                          orders.length,
                        ),
                        order: orders[index].order,
                        apparatusLabel: orders[index].apparatus?.name ??
                            orders[index].apparatusId,
                        index: index,
                        readOnly: true,
                        onTap: () => onTapOrder(orders[index]),
                        onLongPress: (rezkaMaster && operation == 'cut') ||
                                (!frozen && !orders[index].hasFreezeIssue &&
                                    operation == 'print')
                            ? () => onLongPressOrder(orders[index])
                            : null,
                        backgroundColor: frozen
                            ? const Color(0xFFBBDEFB)
                            : partial
                                ? const Color(0xFFFFECB3)
                                : const Color(0xFFC8E6C9),
                        titleColor: frozen
                            ? const Color(0xFF0D47A1)
                            : partial
                                ? const Color(0xFF6D4C00)
                                : const Color(0xFF18361B),
                        secondaryColor: frozen
                            ? const Color(0xFF1565C0)
                            : partial
                                ? const Color(0xFF8A6A00)
                                : const Color(0xFF3F6042),
                        statusLabel: frozen
                            ? context.l10n.productionText(
                                'worker.queue.status.frozen',
                              )
                            : partial
                                ? context.l10n.productionText(
                                    'worker.queue.status.completed_partial',
                                  )
                                : context.l10n.productionText(
                                    'worker.queue.status.completed',
                                  ),
                        statusBackgroundColor: frozen
                            ? const Color(0xFF64B5F6)
                            : partial
                                ? const Color(0xFFFFD54F)
                                : const Color(0xFFA5D6A7),
                        statusForegroundColor: frozen
                            ? const Color(0xFF0D47A1)
                            : partial
                                ? const Color(0xFF6D4C00)
                                : const Color(0xFF18361B),
                      );
                    },
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
