part of 'opened_order_list.dart';

const _watermarkHorizontalGap = 8.0;

const _maxWatermarkColumns = 4;

const _watermarkRotationAngle = -0.122;

const _watermarkStampSafetyPadding = 8.0;

List<_OrderWatermarkData> _summaryOrderWatermarks(AdminOrderListRow row,
        List<AdminApparatus> catalog, AppLocalizations l10n) =>
    [
      for (final mark in row.watermarks)
        _OrderWatermarkData(
            label: mark.kind == 'active'
                ? _canonicalApparatusWatermarkLabel(mark.apparatusId,
                    apparatusCatalog: catalog)
                : l10n.adminText(
                    mark.kind == 'waiting' && mark.apparatusId.isEmpty
                        ? 'orders.watermark.waiting_generic'
                        : 'orders.watermark.${mark.kind}',
                    values: mark.apparatusId.isEmpty
                        ? const {}
                        : {
                            'apparatus': _canonicalApparatusWatermarkLabel(
                                mark.apparatusId,
                                apparatusCatalog: catalog)
                          })),
    ];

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
  required OrderCardTone tone,
  required List<AdminApparatus> apparatusCatalog,
  required Map<String, Map<String, String>> queueStatesByApparatus,
  required Map<String, String> stageStates,
  required AppLocalizations l10n,
}) {
  return switch (tone) {
    OrderCardTone.printPreflight ||
    OrderCardTone.printPreflightPassed =>
      const [],
    OrderCardTone.inProgress => _activeApparatusWatermarks(
        order: order,
        apparatusCatalog: apparatusCatalog,
        queueStatesByApparatus: queueStatesByApparatus,
      ),
    OrderCardTone.waitingNextStage => _waitingNextStageWatermarks(
        order: order,
        apparatusCatalog: apparatusCatalog,
        queueStatesByApparatus: queueStatesByApparatus,
        stageStates: stageStates,
        l10n: l10n,
      ),
    OrderCardTone.paused => _stageStatusWatermarks(
        order: order,
        apparatusCatalog: apparatusCatalog,
        queueStatesByApparatus: queueStatesByApparatus,
        l10n: l10n,
        targetState: ApparatusQueueOrderState.paused,
        statusKey: 'orders.watermark.paused',
      ),
    OrderCardTone.frozen => _stageStatusWatermarks(
        order: order,
        apparatusCatalog: apparatusCatalog,
        queueStatesByApparatus: queueStatesByApparatus,
        l10n: l10n,
        targetState: ApparatusQueueOrderState.frozen,
        statusKey: 'orders.watermark.frozen',
      ),
    OrderCardTone.issue => _stageStatusWatermarks(
        order: order,
        apparatusCatalog: apparatusCatalog,
        queueStatesByApparatus: queueStatesByApparatus,
        l10n: l10n,
        targetState: ApparatusQueueOrderState.frozen,
        statusKey: 'orders.watermark.issue',
      ),
    OrderCardTone.neutral || OrderCardTone.completed => const [],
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
