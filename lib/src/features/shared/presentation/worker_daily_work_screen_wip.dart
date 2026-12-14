part of 'worker_daily_work_screen.dart';

class _DailyWorkWipCardState extends State<_DailyWorkWipCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final itemName = _dailyWorkProductTitle(widget.batch, widget.index + 1);
    final workerName = AppSession.instance.profile?.role == UserRole.rezkaMaster
        ? _dailyWorkFirstNotEmpty([
            widget.batch.workerDisplayName,
            widget.batch.executorName,
          ])
        : '';
    final current = _dailyWorkFirstNotEmpty([
      widget.batch.currentLocation,
      widget.batch.currentApparatus,
      widget.batch.apparatus,
    ]);
    return Card.filled(
      margin: EdgeInsets.zero,
      color: scheme.surfaceContainerHighest,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => setState(() => _expanded = !_expanded),
        onLongPress: widget.onLongPress,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(14, 14, 10, 14),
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
                    child: UrduAwareText('${widget.index + 1}'),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      itemName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  _DailyWorkStatusChip(batch: widget.batch),
                  const SizedBox(width: 2),
                  Icon(
                    _expanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: scheme.onSurfaceVariant,
                  ),
                ],
              ),
              if (workerName.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: DetailInfoRow(
                    labelWidth: 124,
                    padding: const EdgeInsets.only(top: 5),
                    label: context.l10n.productionText('worker.wip.info.worker'),
                    value: workerName,
                  ),
                ),
              const SizedBox(height: 10),
              AnimatedSize(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeInOut,
                alignment: Alignment.topCenter,
                child: _expanded
                    ? Column(
                        key: const ValueKey('daily-work-expanded-details'),
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (widget.onEdit != null)
                            Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: IconButton.filledTonal(
                                key: ValueKey(
                                  'daily-work-wip-edit-${widget.batch.batchId}',
                                ),
                                onPressed: widget.onEdit,
                                tooltip: context.l10n.productionText(
                                  'worker.daily.edit_wip',
                                ),
                                icon: const Icon(Icons.edit_rounded),
                              ),
                            ),
                          DetailInfoRow(
                            labelWidth: 124,
                            padding: const EdgeInsets.only(top: 5),
                            label: context.l10n.productionText(
                              'worker.wip.info.qr',
                            ),
                            value: _dailyWorkQrOrDash(widget.batch),
                          ),
                          _DailyWorkMetricsGrid(batch: widget.batch),
                          if (widget.batch.startedAtUnix > 0)
                            DetailInfoRow(
                              labelWidth: 124,
                              padding: const EdgeInsets.only(top: 5),
                              label: context.l10n.productionText(
                                'worker.wip.info.started',
                              ),
                              value: productionDateTimeLabel(
                                widget.batch.startedAtUnix,
                              ),
                            ),
                          if (widget.batch.completedAtUnix > 0)
                            DetailInfoRow(
                              labelWidth: 124,
                              padding: const EdgeInsets.only(top: 5),
                              label: context.l10n.productionText(
                                'worker.wip.info.finished',
                              ),
                              value: productionDateTimeLabel(
                                widget.batch.completedAtUnix,
                              ),
                            ),
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Row(
                              children: [
                                Expanded(
                                  child: _DailyWorkCompactValue(
                                    label: context.l10n.productionText(
                                      'worker.wip.info.source',
                                    ),
                                    value: widget.apparatusLabel(
                                      widget.batch.apparatus,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _DailyWorkCompactValue(
                                    label: context.l10n.productionText(
                                      'worker.wip.info.location',
                                    ),
                                    value: widget.apparatusLabel(current),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (widget.batch.nextApparatus.trim().isNotEmpty)
                            DetailInfoRow(
                              labelWidth: 124,
                              padding: const EdgeInsets.only(top: 5),
                              label: context.l10n.productionText(
                                'worker.wip.info.next_machine',
                              ),
                              value: widget.apparatusLabel(
                                widget.batch.nextApparatus,
                              ),
                            ),
                          if (widget.batch.description.trim().isNotEmpty)
                            DetailInfoRow(
                              labelWidth: 124,
                              padding: const EdgeInsets.only(top: 5),
                              label: context.l10n.productionText(
                                'worker.wip.info.note',
                              ),
                              value: widget.batch.description.trim(),
                            ),
                        ],
                      )
                    : _DailyWorkCompactDetails(batch: widget.batch),
              ),
              const SizedBox(height: 8),
              Text(
                _expanded
                    ? context.l10n.productionText(
                        'worker.daily.card.collapse_hint',
                      )
                    : context.l10n.productionText(
                        'worker.daily.card.expand_hint',
                      ),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DailyWorkCompactDetails extends StatelessWidget {
  const _DailyWorkCompactDetails({required this.batch});

  final AdminProgressBatch batch;

  @override
  Widget build(BuildContext context) {
    final lengthM = _dailyWorkLengthM(batch);
    final lengthText = lengthM == null
        ? formatQuantityWithUnit(
            batch.producedQty,
            batch.uom,
            trimTrailingZeros: true,
          )
        : formatQuantityWithUnit(lengthM, 'm', trimTrailingZeros: true);
    return Row(
      children: [
        Expanded(
          child: _DailyWorkCompactValue(
            label: context.l10n.productionText('worker.wip.info.qr'),
            value: _dailyWorkDisplayCode(batch),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _DailyWorkCompactValue(
            label: context.l10n.productionText('worker.daily.field.length'),
            value: lengthText,
          ),
        ),
      ],
    );
  }
}

class _DailyWorkMetricsGrid extends StatelessWidget {
  const _DailyWorkMetricsGrid({required this.batch});

  final AdminProgressBatch batch;

  @override
  Widget build(BuildContext context) {
    final lengthM = _dailyWorkLengthM(batch);
    final lengthText = lengthM == null
        ? formatQuantityWithUnit(
            batch.producedQty,
            batch.uom,
            trimTrailingZeros: true,
          )
        : formatQuantityWithUnit(lengthM, 'm', trimTrailingZeros: true);
    final cells = <_DailyWorkCompactValue>[
      _DailyWorkCompactValue(
        label: context.l10n.productionText('worker.daily.field.length'),
        value: lengthText,
      ),
      if (batch.finishedGoodsKg != null)
        _DailyWorkCompactValue(
          label: context.l10n.productionText('worker.daily.field.weight'),
          value: formatQuantityWithUnit(
            batch.finishedGoodsKg!,
            'kg',
            trimTrailingZeros: true,
          ),
        ),
      if (batch.bobinaKg != null)
        _DailyWorkCompactValue(
          label: context.l10n.productionText('worker.daily.field.roll'),
          value: formatQuantityWithUnit(
            batch.bobinaKg!,
            'kg',
            trimTrailingZeros: true,
          ),
        ),
      if (batch.diameter != null)
        _DailyWorkCompactValue(
          label: context.l10n.productionText('worker.daily.field.diameter'),
          value: formatQuantityWithUnit(
            batch.diameter!,
            'mm',
            trimTrailingZeros: true,
          ),
        ),
    ];
    if (cells.isEmpty) return const SizedBox.shrink();
    // Kalta raqamlar (12 m, 12 kg, 12 mm) bitta qatorda 4 tadan sig'adi.
    // 4 alohida InfoRow (~90px) o'rniga 1 grid qator (~40px).
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < cells.length; i++) ...[
            if (i > 0) const SizedBox(width: 10),
            Expanded(child: cells[i]),
          ],
        ],
      ),
    );
  }
}

class _DailyWorkCompactValue extends StatelessWidget {
  const _DailyWorkCompactValue({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelSmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _DailyWorkWipCorrectionDraft {
  const _DailyWorkWipCorrectionDraft({
    required this.producedQty,
    required this.uom,
    required this.returnInkKg,
    required this.laminationPrintLeftoverRolls,
    required this.laminationFilmLeftoverRolls,
    required this.rezkaBosmaWaste,
    required this.rezkaLaminationWaste,
    required this.rezkaEdgeWaste,
    required this.totalWaste,
    required this.finishedGoodsKg,
    required this.bobinaKg,
    required this.finishedGoodsMeter,
    required this.diameter,
    required this.description,
  });

  final double producedQty;
  final String uom;
  final double? returnInkKg;
  final double? laminationPrintLeftoverRolls;
  final double? laminationFilmLeftoverRolls;
  final double? rezkaBosmaWaste;
  final double? rezkaLaminationWaste;
  final double? rezkaEdgeWaste;
  final double? totalWaste;
  final double? finishedGoodsKg;
  final double? bobinaKg;
  final double? finishedGoodsMeter;
  final double? diameter;
  final String description;

  AdminProgressBatchCorrectionInput toInput({
    required AdminProgressBatch batch,
    required String reason,
  }) {
    return AdminProgressBatchCorrectionInput(
      batchId: batch.batchId,
      expectedRevision: batch.revision,
      producedQty: producedQty,
      uom: uom,
      returnInkKg: returnInkKg,
      laminationPrintLeftoverRolls: laminationPrintLeftoverRolls,
      laminationFilmLeftoverRolls: laminationFilmLeftoverRolls,
      rezkaBosmaWaste: rezkaBosmaWaste,
      rezkaLaminationWaste: rezkaLaminationWaste,
      rezkaEdgeWaste: rezkaEdgeWaste,
      totalWaste: totalWaste,
      finishedGoodsKg: finishedGoodsKg,
      bobinaKg: bobinaKg,
      finishedGoodsMeter: finishedGoodsMeter,
      diameter: diameter,
      description: description,
      reason: reason,
    );
  }
}

class _DailyWorkWipEditDialog extends StatefulWidget {
  const _DailyWorkWipEditDialog({
    required this.batch,
    required this.operation,
  });

  final AdminProgressBatch batch;
  final String operation;

  @override
  State<_DailyWorkWipEditDialog> createState() =>
      _DailyWorkWipEditDialogState();
}
