part of '../production_orders_screen.dart';

class _ManualCutDetails extends StatelessWidget {
  const _ManualCutDetails({
    required this.cut,
    required this.groups,
    required this.limits,
    required this.width,
    required this.onEdit,
    required this.onMove,
    required this.onHadavoy,
  });

  final _MicronRun cut;
  final List<PreparationCutGroup> groups;
  final CuttingLimits limits;
  final _ManualWidth width;
  final void Function(String, int)? onEdit;
  final void Function(int, int)? onMove;
  final ValueChanged<int?>? onHadavoy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final run = cut.run;
    final count = groups.fold<int>(0, (sum, group) => sum + group.count);
    final caption =
        theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant);
    final numeric = theme.textTheme.titleSmall?.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final status = width.fits
        ? 'Bo‘sh en'
        : width.over
            ? 'Ortiqcha en'
            : 'Yetishmaydi';
    final limiting = groups
        .where((group) =>
            group.orderId != null && group.orderId == run.limitingOrderId)
        .firstOrNull;

    return DetailSheet(children: [
      DetailSheetHeader(
        title: 'Bichim tafsilotlari',
        subtitle:
            '${cut.micron} µm · ${run.lanes.length} ta buyurtma · $count ta kadr',
      ),
      DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            LayoutBuilder(builder: (context, box) {
              final metrics = [
                ('Keng rulon', '${_cutNumber(run.metres)} m', colors.onSurface),
                ('Umumiy en', '${_cutNumber(run.width)} mm', colors.onSurface),
                (status, width.value, width.accent),
              ];
              if (box.maxWidth < MediaQuery.textScalerOf(context).scale(250)) {
                return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (label, value, color) in metrics)
                        Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            spacing: 8,
                            children: [
                              Text(label, style: caption),
                              Text(value,
                                  style: numeric?.copyWith(color: color)),
                            ]),
                    ]);
              }
              return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final (label, value, color) in metrics)
                      Expanded(
                          child: Column(children: [
                        Text(label,
                            style: caption, textAlign: TextAlign.center),
                        const SizedBox(height: 3),
                        Text(value,
                            textAlign: TextAlign.center,
                            style: numeric?.copyWith(
                                color: color,
                                fontWeight: FontWeight.bold,
                                fontSize: 16)),
                      ])),
                  ]);
            }),
            const SizedBox(height: 12),
            PreparationCutStrip(groups,
                key: const ValueKey('manual-cut-strip'),
                laneOrder: run.physicalLanes,
                onMove: onMove,
                onLaneLongPress: onEdit,
                onHadavoy: onHadavoy,
                locks: run.locks,
                lengths: {for (final id in run.lanes.keys) id: run.laneMetres(id)},
                extra: limits.extra,
                free: max(0.0, limits.maximum - run.width),
                over: width.over),
            const SizedBox(height: 8),
            Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 8,
                runSpacing: 3,
                children: [
                  Text(
                      'Apparat ${_cutNumber(limits.minimum)}–${_cutNumber(limits.maximum)} mm',
                      style: caption),
                  if (limits.extra > 0)
                    Text('+${_cutNumber(limits.extra)} mm qo‘shimcha',
                        style: caption),
                ]),
            if (run.rolls case final rolls?) ...[
              const Divider(height: 20),
              Text(rolls.label(_cutNumber), style: numeric),
            ],
          ]),
        ),
      ),
      const SizedBox(height: 18),
      PreparationCutTable(groups,
          notes: (id) => [
                for (final variant in run.variants)
                  if (variant.orderId == id)
                    for (var i = 0; i < variant.lanes; i++)
                      _astatka(variant, variant.laneIndex ?? i),
              ]),
      if (limiting != null && run.lanes.length > 1) ...[
        const Divider(height: 22),
        Text('Yurish ${limiting.label} buyurtmasiga moslangan.',
            style: caption),
      ],
    ]);
  }

  Widget _astatka(CuttingVariant variant, int index) {
    final target = cut.run.metres - variant.metres;
    final rolls = cut.run.rolls;
    if (cut.run.manualCut && rolls != null && rolls.count > 1) {
      return PreparationOverrunNote('${index + 1}-kadr',
          detail: rolls.laneDetails(target, _cutNumber));
    }
    final start = _cutNumber(target);
    return PreparationOverrunNote('Astatka · ${_cutNumber(variant.metres)} m',
        detail: '${index + 1}-kadr · $start m dan keyin');
  }
}
