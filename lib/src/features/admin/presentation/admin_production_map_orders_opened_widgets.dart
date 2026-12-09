part of 'admin_production_map_orders_screen.dart';

const _watermarkHorizontalGap = 8.0;

const _maxWatermarkColumns = 4;

const _watermarkRotationAngle = -0.122;

const _watermarkStampSafetyPadding = 8.0;

class _OpenedOrderList extends StatelessWidget {
  const _OpenedOrderList({
    this.asSliver = false,
    this.pendingOrders = const [],
    this.orderRows = const {},
    this.pendingRows = const [],
    this.onPendingRow,
    this.onPendingOrder,
    required this.orders,
    required this.apparatusCatalog,
    required this.customerNameByMapId,
    required this.orderStatusesByOrderId,
    required this.orderControlsByOrderId,
    required this.queueStatesByApparatus,
    required this.stageStatesByOrderId,
    required this.queueActionControlsByApparatus,
    required this.visibleOrderIdsByApparatus,
    this.selectedOrderId = '',
    required this.onInfoOrder,
    required this.onLongPressOrder,
  });
  final List<PendingOrder> pendingOrders;
  final Map<String, AdminOrderListRow> orderRows;
  final List<AdminPendingOrderListRow> pendingRows;
  final ValueChanged<AdminPendingOrderListRow>? onPendingRow;
  final bool asSliver;
  final ValueChanged<PendingOrder>? onPendingOrder;
  final List<ProductionMapSaved> orders;
  final List<AdminApparatus> apparatusCatalog;
  final Map<String, String> customerNameByMapId;
  final Map<String, AdminProductionOrderStatusDetail> orderStatusesByOrderId;
  final Map<String, AdminOrderControlState> orderControlsByOrderId;
  final Map<String, Map<String, String>> queueStatesByApparatus;
  final Map<String, Map<String, String>> stageStatesByOrderId;
  final Map<String, Map<String, AdminApparatusQueueOrderActionControl>>
      queueActionControlsByApparatus;
  final Map<String, List<String>> visibleOrderIdsByApparatus;
  final String selectedOrderId;
  final ValueChanged<ProductionMapSaved>? onInfoOrder;
  final ValueChanged<ProductionMapSaved> onLongPressOrder;

  @override
  Widget build(BuildContext context) {
    final pendingCount = pendingOrders.length + pendingRows.length;
    final totalCount = pendingCount + orders.length;
    final orderActivityStates = queueActivityStatesForOrders(
      orderIds: orders.map((order) => order.map.id),
      queueStatesByApparatus: queueStatesByApparatus,
      visibleOrderIdsByApparatus: visibleOrderIdsByApparatus,
    );
    final l10n = context.l10n;
    Widget buildChild(int rowIndex) {
      if (rowIndex < pendingRows.length) {
        final pending = pendingRows[rowIndex];
        return PendingOrderSummaryCard(
          key: ValueKey('pending-order-${pending.id}'),
          row: pending,
          slot: M3SegmentedListGeometry.standaloneListSlotForIndex(
              rowIndex, totalCount),
          onTap: () => onPendingRow?.call(pending),
        );
      }
      if (rowIndex < pendingCount) {
        final pending = pendingOrders[rowIndex - pendingRows.length];
        return PendingOrderCard(
          key: ValueKey('pending-order-${pending.id}'),
          order: pending,
          slot: M3SegmentedListGeometry.standaloneListSlotForIndex(
            rowIndex,
            totalCount,
          ),
          onTap: () => onPendingOrder?.call(pending),
        );
      }
      final index = rowIndex - pendingCount;
      final order = orders[index];
      final orderId = order.map.id.trim();
      final summary = orderRows[orderId];
      final tone = summary != null ? _adminSequenceTone(summary.displayState) : _resolveOrderCardTone(
        printPreflightPassed: _orderPrintPreflightPassed(
          orderId: orderId,
          queueStates: queueStatesByApparatus,
          controls: queueActionControlsByApparatus,
        ),
        orderStatus: orderStatusesByOrderId[orderId],
        orderControl: adminProductionMapOrderControlFor(
          orderControlsByOrderId,
          orderId,
        ),
        orderActivityState: orderActivityStates[orderId],
      );
      return _OpenedOrderRow(
          key: ValueKey('opened-order-$orderId'),
          slot: M3SegmentedListGeometry.standaloneListSlotForIndex(
            pendingCount + index,
            totalCount,
          ),
          order: order,
          // Canonical customer authority: snapshot first, map fallback
          // immediately so the first frame already shows the final subtitle.
          customerName: resolveCanonicalOrderCustomer(
            map: order.map,
            customersByMapId: customerNameByMapId,
          ),
          includeApparatusCount: summary == null,
          watermarks: summary != null ? _summaryOrderWatermarks(summary,
              apparatusCatalog, l10n) : _orderWatermarks(
            order: order,
            tone: tone,
            apparatusCatalog: apparatusCatalog,
            queueStatesByApparatus: queueStatesByApparatus,
            stageStates: stageStatesByOrderId[orderId] ?? const {},
            l10n: l10n,
          ),
          tone: tone,
          selected: orderId == selectedOrderId,
          onInfo: onInfoOrder == null ? null : () => onInfoOrder!(order),
          onLongPress: () => onLongPressOrder(order),
        );
    }
    if (asSliver) {
      return SliverList(delegate: SliverChildBuilderDelegate(
        (context, index) => Padding(
          key: ValueKey(index < pendingRows.length
              ? 'pending-${pendingRows[index].id}'
              : index < pendingCount
              ? 'pending-${pendingOrders[index - pendingRows.length].id}'
              : 'order-${orders[index - pendingCount].map.id}'),
          padding: const EdgeInsets.only(bottom: 4),
          child: buildChild(index),
        ),
        childCount: totalCount,
      ));
    }
    return M3SegmentSpacedColumn(
      children: [for (var index = 0; index < totalCount; index++) buildChild(index)],
    );
  }
}

class _OpenedOrderRow extends StatelessWidget {
  const _OpenedOrderRow({
    super.key,
    required this.slot,
    required this.order,
    required this.customerName,
    required this.watermarks,
    required this.tone,
    this.selected = false,
    this.includeApparatusCount = true,
    required this.onInfo,
    required this.onLongPress,
  });
  final M3SegmentVerticalSlot slot;
  final ProductionMapSaved order;
  final String customerName;
  final List<_OrderWatermarkData> watermarks;
  final _OrderCardTone tone;
  final bool selected;
  final bool includeApparatusCount;
  final VoidCallback? onInfo;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final map = order.map;
    final passed = tone == _OrderCardTone.printPreflightPassed;
    final passedForeground = passed ? const Color(0xFF102A0B) : null;
    final subtitle = _openedOrderSubtitle(
      map,
      customerName: customerName,
      includeApparatusCount: includeApparatusCount,
      l10n: context.l10n,
    );

    final title = _OpenedOrderTitleLine(
      map: map,
      theme: theme,
      scheme: scheme,
      titleColor: passedForeground,
      secondaryColor: passedForeground,
    );

    Widget withDocumentNumber(Widget line, {bool numberFirst = true}) {
      if (order.documentOrderNumber.isEmpty) return line;
      return LayoutBuilder(
        builder: (context, constraints) {
          final number = ConstrainedBox(
            constraints: BoxConstraints(maxWidth: constraints.maxWidth * 0.4),
            child: _OrderDocumentNumberLabel(
              number: order.documentOrderNumber,
            ),
          );
          return Row(
            children: [
              if (numberFirst) ...[number, const SizedBox(width: 6)],
              Expanded(child: line),
              if (!numberFirst) ...[const SizedBox(width: 6), number],
            ],
          );
        },
      );
    }

    return M3SegmentFilledSurface(
      slot: slot,
      cornerRadius: M3SegmentedListGeometry.cornerRadiusForSlot(slot),
      backgroundColor: _orderCardBackgroundGradient(tone) == null
          ? _orderCardBackgroundColor(context, tone)
          : null,
      backgroundGradient: _orderCardBackgroundGradient(tone),
      child: InkWell(
        onTap: onInfo,
        onLongPress: onLongPress,
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            if (watermarks.isNotEmpty)
              Positioned.fill(
                child: _OrderWatermark(
                  key: ValueKey(
                    'opened-order-active-watermark-${map.id.trim()}',
                  ),
                  apparatuses: watermarks,
                ),
              ),
            // Cover chapda suzadi (Positioned): qator balandligini faqat
            // matn belgilaydi, rasm o'lchami ta'sir qilmaydi.
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: kAdminOrderCoverWidth,
              child: _ProductionMapOrderCoverImage(map: map),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                kAdminOrderCoverWidth + 12,
                8,
                12,
                8,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (subtitle.isEmpty)
                          withDocumentNumber(title, numberFirst: false)
                        else ...[
                          title,
                          const SizedBox(height: 4),
                          withDocumentNumber(
                            Text(
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color:
                                    passedForeground ?? scheme.onSurfaceVariant,
                                height: 1.05,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (selected) ...[
                    const SizedBox(width: 8),
                    Icon(
                      Icons.check_circle_rounded,
                      key: ValueKey('opened-order-selected-${map.id.trim()}'),
                      color: passedForeground ?? scheme.primary,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrderDocumentNumberLabel extends StatelessWidget {
  const _OrderDocumentNumberLabel({
    required this.number,
    this.showFullNumber = false,
  });

  final String number;
  final bool showFullNumber;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final label = context.l10n.adminText('production.document_number_field');
    final style = showFullNumber
        ? theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700)
        : theme.textTheme.bodySmall?.copyWith(height: 1.05);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF213A29) : const Color(0xFFDFF3DF),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: 6,
          vertical: showFullNumber ? 2 : 0,
        ),
        child: Text(
          showFullNumber ? '$label: $number' : number,
          semanticsLabel: '$label: $number',
          maxLines: showFullNumber ? null : 1,
          overflow: showFullNumber ? TextOverflow.visible : TextOverflow.ellipsis,
          style: style?.copyWith(
            color: dark ? const Color(0xFFADDFB6) : const Color(0xFF1C512D),
          ),
        ),
      ),
    );
  }
}

class _OrderWatermarkData {
  const _OrderWatermarkData({
    required this.label,
  });
  final String label;
}

List<_OrderWatermarkData> _activeApparatusWatermarks({
  required ProductionMapSaved order,
  required List<AdminApparatus> apparatusCatalog,
  required Map<String, Map<String, String>> queueStatesByApparatus,
}) {
  final orderId = order.map.id.trim();
  if (orderId.isEmpty) {
    return const [];
  }
  final seen = <String>{};
  final active = <_OrderWatermarkData>[];
  for (final stage in productionMapLinearWorkStages(order.map)) {
    final apparatusId = stage.apparatusId?.trim() ?? '';
    if (apparatusId.isEmpty || !seen.add(apparatusId)) {
      continue;
    }
    final rawState = queueStatesByApparatus[apparatusId]?[orderId];
    if (apparatusQueueOrderStateFromRaw(rawState) !=
        ApparatusQueueOrderState.inProgress) {
      continue;
    }
    final label = _canonicalApparatusWatermarkLabel(
      apparatusId,
      apparatusCatalog: apparatusCatalog,
    );
    active.add(
      _OrderWatermarkData(
        label: label,
      ),
    );
  }
  return List.unmodifiable(active);
}

List<_OrderWatermarkData> _orderWatermarks({
  required ProductionMapSaved order,
  required _OrderCardTone tone,
  required List<AdminApparatus> apparatusCatalog,
  required Map<String, Map<String, String>> queueStatesByApparatus,
  required Map<String, String> stageStates,
  required AppLocalizations l10n,
}) {
  return switch (tone) {
    _OrderCardTone.printPreflight ||
    _OrderCardTone.printPreflightPassed =>
      const [],
    _OrderCardTone.inProgress => _activeApparatusWatermarks(
        order: order,
        apparatusCatalog: apparatusCatalog,
        queueStatesByApparatus: queueStatesByApparatus,
      ),
    _OrderCardTone.waitingNextStage => _waitingNextStageWatermarks(
        order: order,
        apparatusCatalog: apparatusCatalog,
        queueStatesByApparatus: queueStatesByApparatus,
        stageStates: stageStates,
        l10n: l10n,
      ),
    _OrderCardTone.paused => _stageStatusWatermarks(
        order: order,
        apparatusCatalog: apparatusCatalog,
        queueStatesByApparatus: queueStatesByApparatus,
        l10n: l10n,
        targetState: ApparatusQueueOrderState.paused,
        statusKey: 'orders.watermark.paused',
      ),
    _OrderCardTone.frozen => _stageStatusWatermarks(
        order: order,
        apparatusCatalog: apparatusCatalog,
        queueStatesByApparatus: queueStatesByApparatus,
        l10n: l10n,
        targetState: ApparatusQueueOrderState.frozen,
        statusKey: 'orders.watermark.frozen',
      ),
    _OrderCardTone.issue => _stageStatusWatermarks(
        order: order,
        apparatusCatalog: apparatusCatalog,
        queueStatesByApparatus: queueStatesByApparatus,
        l10n: l10n,
        targetState: ApparatusQueueOrderState.frozen,
        statusKey: 'orders.watermark.issue',
      ),
    _OrderCardTone.neutral || _OrderCardTone.completed => const [],
  };
}

List<_OrderWatermarkData> _waitingNextStageWatermarks({
  required ProductionMapSaved order,
  required List<AdminApparatus> apparatusCatalog,
  required Map<String, Map<String, String>> queueStatesByApparatus,
  required Map<String, String> stageStates,
  required AppLocalizations l10n,
}) {
  final orderId = order.map.id.trim();
  if (orderId.isEmpty) {
    return const [];
  }
  final nodesById = {for (final node in order.map.nodes) node.id: node};
  var completedSeen = false;
  for (final stage in productionMapLinearWorkStages(order.map)) {
    final apparatusId = stage.apparatusId?.trim() ?? '';
    final node = nodesById[stage.nodeId];
    if (apparatusId.isEmpty || node == null) {
      continue;
    }
    // Server stage states include shared alternative completion and distinguish
    // repeated occurrences. An unused candidate's own queue can stay pending.
    final state = productionMapNodeQueueState(
      node: node,
      orderId: orderId,
      currentStation: '',
      currentQueueStates: const {},
      queueStatesByApparatus: queueStatesByApparatus,
      stageStates: stageStates,
    );
    if (state == ApparatusQueueOrderState.completed) {
      completedSeen = true;
      continue;
    }
    if (completedSeen && state == ApparatusQueueOrderState.pending) {
      final label = _canonicalApparatusWatermarkLabel(
        apparatusId,
        apparatusCatalog: apparatusCatalog,
      );
      return [
        _OrderWatermarkData(
          label: l10n.adminText(
            'orders.watermark.waiting',
            values: {'apparatus': label},
          ),
        ),
      ];
    }
  }
  return [
    _OrderWatermarkData(
      label: l10n.adminText('orders.watermark.waiting_generic'),
    ),
  ];
}

List<_OrderWatermarkData> _stageStatusWatermarks({
  required ProductionMapSaved order,
  required List<AdminApparatus> apparatusCatalog,
  required Map<String, Map<String, String>> queueStatesByApparatus,
  required AppLocalizations l10n,
  required ApparatusQueueOrderState targetState,
  required String statusKey,
}) {
  final orderId = order.map.id.trim();
  if (orderId.isEmpty) {
    return const [];
  }
  final seen = <String>{};
  final matchingLabels = <String>[];
  final unfinishedLabels = <String>[];
  final allLabels = <String>[];
  for (final stage in productionMapLinearWorkStages(order.map)) {
    final apparatusId = stage.apparatusId?.trim() ?? '';
    if (apparatusId.isEmpty || !seen.add(apparatusId)) {
      continue;
    }
    final label = _canonicalApparatusWatermarkLabel(
      apparatusId,
      apparatusCatalog: apparatusCatalog,
    );
    allLabels.add(label);
    final state = apparatusQueueOrderStateFromRaw(
      queueStatesByApparatus[apparatusId]?[orderId],
    );
    if (state == targetState) {
      matchingLabels.add(label);
    } else if (state != ApparatusQueueOrderState.completed) {
      unfinishedLabels.add(label);
    }
  }
  final labels = matchingLabels.isNotEmpty
      ? matchingLabels
      : unfinishedLabels.isNotEmpty
          ? [unfinishedLabels.first]
          : allLabels.isNotEmpty
              ? [allLabels.first]
              : <String>[];
  if (labels.isEmpty) {
    return [
      _OrderWatermarkData(
        label: l10n.adminText(statusKey),
      ),
    ];
  }
  return [
    for (final label in labels)
      _OrderWatermarkData(
        label: l10n.adminText(
          statusKey,
          values: {'apparatus': label},
        ),
      ),
  ];
}

String _canonicalApparatusWatermarkLabel(
  String apparatusId, {
  required List<AdminApparatus> apparatusCatalog,
}) {
  final catalogLabel = canonicalApparatusDisplayLabel(
    apparatusId,
    apparatusCatalog,
  ).trim();
  if (catalogLabel.isNotEmpty && catalogLabel != apparatusId) {
    return catalogLabel;
  }
  // A map stage title can be a group label rather than the physical
  // apparatus name. Never use it as a fallback: the canonical id is more
  // truthful until the catalog is available.
  return apparatusId;
}

class _OrderWatermark extends StatelessWidget {
  const _OrderWatermark({
    super.key,
    required this.apparatuses,
  });
  final List<_OrderWatermarkData> apparatuses;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: IgnorePointer(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return Row(
              children: [
                for (final apparatus in apparatuses)
                  Expanded(
                    child: _OrderWatermarkLane(
                      apparatus: apparatus,
                      availableWidth: constraints.maxWidth /
                          (apparatuses.isEmpty ? 1 : apparatuses.length),
                      availableHeight: constraints.maxHeight,
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _OrderWatermarkLane extends StatelessWidget {
  const _OrderWatermarkLane({
    required this.apparatus,
    required this.availableWidth,
    required this.availableHeight,
  });
  final _OrderWatermarkData apparatus;
  final double availableWidth;
  final double availableHeight;

  @override
  Widget build(BuildContext context) {
    final stampSize = _watermarkStampSize(context, apparatus);
    final columns = _watermarkRepeatCount(
      availableWidth: availableWidth,
      itemSize: stampSize.width,
      maxCount: _maxWatermarkColumns,
    );
    final repeatCount = columns;
    final horizontalPitch = stampSize.width + _watermarkHorizontalGap;
    final occupiedWidth = stampSize.width * repeatCount +
        _watermarkHorizontalGap * (repeatCount - 1);
    final startX = (availableWidth - occupiedWidth) / 2;
    final maxStartY =
        (availableHeight - stampSize.height).clamp(0.0, double.infinity);
    final startY = ((availableHeight - stampSize.height) / 2)
        .clamp(0.0, maxStartY)
        .toDouble();
    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          for (var index = 0; index < repeatCount; index++)
            Positioned.fromRect(
              rect: Rect.fromLTWH(
                startX + horizontalPitch * index,
                startY,
                stampSize.width,
                stampSize.height,
              ),
              child: Center(
                child: _OrderWatermarkStamp(apparatus: apparatus),
              ),
            ),
        ],
      ),
    );
  }
}

int _watermarkRepeatCount({
  required double availableWidth,
  required double itemSize,
  required int maxCount,
}) {
  if (!availableWidth.isFinite ||
      availableWidth <= 0 ||
      !itemSize.isFinite ||
      itemSize <= 0) {
    return 1;
  }
  return ((availableWidth + _watermarkHorizontalGap) /
          (itemSize + _watermarkHorizontalGap))
      .floor()
      .clamp(1, maxCount);
}

Size _watermarkStampSize(
  BuildContext context,
  _OrderWatermarkData apparatus,
) {
  final textPainter = TextPainter(
    text: TextSpan(
      text: apparatus.label,
      style: _orderWatermarkTextStyle(context),
    ),
    maxLines: 1,
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
  )..layout();
  final rowHeight = textPainter.height;
  final rowWidth = textPainter.width;
  final angle = _watermarkRotationAngle.abs();
  final rotatedWidth = rowWidth * cos(angle) + rowHeight * sin(angle);
  final rotatedHeight = rowWidth * sin(angle) + rowHeight * cos(angle);
  return Size(
    rotatedWidth + _watermarkStampSafetyPadding * 2,
    rotatedHeight + _watermarkStampSafetyPadding * 2,
  );
}

TextStyle? _orderWatermarkTextStyle(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return Theme.of(context).textTheme.titleSmall?.copyWith(
        color: scheme.onSurface,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.2,
      );
}

class _OrderWatermarkStamp extends StatelessWidget {
  const _OrderWatermarkStamp({required this.apparatus});
  final _OrderWatermarkData apparatus;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: 0.10,
      child: Transform.rotate(
        angle: _watermarkRotationAngle,
        child: Text(
          apparatus.label,
          maxLines: 1,
          style: _orderWatermarkTextStyle(context),
        ),
      ),
    );
  }
}

class _OpenedOrderCardRow extends StatelessWidget {
  const _OpenedOrderCardRow({
    required this.slot,
    required this.order,
    required this.leading,
    required this.trailing,
    this.onTap,
    this.borderRadiusOverride,
    this.disabled = false,
  });
  final M3SegmentVerticalSlot slot;
  final ProductionMapSaved order;
  final Widget leading;
  final Widget trailing;
  final VoidCallback? onTap;
  final BorderRadius? borderRadiusOverride;
  final bool disabled;

  @override
  Widget build(BuildContext context) => TransferListRow(
        slot: slot,
        title: _OpenedOrderTitleLine(
            map: order.map,
            theme: Theme.of(context),
            scheme: Theme.of(context).colorScheme),
        subtitle: _openedOrderSubtitle(order.map, l10n: context.l10n),
        identity: order.map.id,
        leading: leading,
        trailing: trailing,
        onTap: onTap,
        borderRadiusOverride: borderRadiusOverride,
        disabled: disabled,
      );
}

class _OpenedOrderTitleLine extends StatelessWidget {
  const _OpenedOrderTitleLine(
      {required this.map,
      required this.theme,
      required this.scheme,
      this.titleColor,
      this.secondaryColor});
  final ProductionMapDefinition map;
  final ThemeData theme;
  final ColorScheme scheme;
  final Color? titleColor;
  final Color? secondaryColor;

  @override
  Widget build(BuildContext context) => TransferItemTitle(
        code: _openedOrderDisplayCode(map),
        title: _openedOrderPrimaryTitle(map, l10n: context.l10n),
        identity: map.id,
        theme: theme,
        scheme: scheme,
        titleColor: titleColor,
        secondaryColor: secondaryColor,
      );
}

typedef _OpenedOrderIndexBadge = TransferIndexBadge;

class _EmptyOpenedOrders extends StatelessWidget {
  const _EmptyOpenedOrders({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 120, 24, 0),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: Theme.of(
          context,
        ).textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
      ),
    );
  }
}
