part of '../production_orders_screen.dart';

class _ManualCutDetails extends StatelessWidget {
  const _ManualCutDetails({
    required this.cut,
    required this.groups,
    required this.limits,
    required this.width,
  });

  final _MicronRun cut;
  final List<_ManualCutGroup> groups;
  final CuttingLimits limits;
  final _ManualWidth width;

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
            group.order != null && group.order!.id == run.limitingOrderId)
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
            _ManualCutStrip(groups, run, limits),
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
      LayoutBuilder(builder: (context, box) {
        final stacked =
            box.maxWidth < MediaQuery.textScalerOf(context).scale(275);
        Widget line(Widget name, String lanes, String total,
            {bool header = false}) {
          final style = header ? caption : numeric;
          if (stacked) {
            return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  name,
                  Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: 8,
                      children: [
                        Text(lanes, style: style),
                        Text(total, style: style),
                      ]),
                ]);
          }
          return Row(children: [
            Expanded(
                flex: 5,
                child: Padding(
                    padding: const EdgeInsetsDirectional.only(end: 6),
                    child: name)),
            Expanded(
                flex: 4,
                child: Text(lanes, style: style, textAlign: TextAlign.center)),
            Expanded(
                flex: 3,
                child: Text(total, style: style, textAlign: TextAlign.end)),
          ]);
        }

        return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (stacked)
                Text('Buyurtmalar', style: theme.textTheme.titleSmall)
              else
                line(Text('Buyurtma', style: caption), 'Kadr × en',
                    'Jami metraj',
                    header: true),
              for (final group in groups) ...[
                const Divider(height: 18),
                line(
                  Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(group.label,
                            style: theme.textTheme.titleSmall
                                ?.copyWith(color: colors.primary)),
                        if (group.order case final order?)
                          if (order.title.isNotEmpty)
                            Text(order.title,
                                style: theme.textTheme.bodyMedium),
                      ]),
                  '${group.count} × ${_cutNumber(group.width)} mm',
                  '${_cutNumber(group.order == null ? group.count * run.metres : run.output(group.order!.id))} m',
                ),
                if (group.order != null)
                  for (final variant in run.variants)
                    if (variant.orderId == group.order!.id)
                      _astatka(theme, variant),
              ],
            ]);
      }),
      if (limiting != null && run.lanes.length > 1) ...[
        const Divider(height: 22),
        Text('Yurish ${limiting.label} buyurtmasiga moslangan.',
            style: caption),
      ],
    ]);
  }

  Widget _astatka(ThemeData theme, CuttingVariant variant) {
    final dark = theme.brightness == Brightness.dark;
    final start = _cutNumber(cut.run.metres - variant.metres);
    final perLane = variant.lanes > 1
        ? ' · ${variant.lanes} × ${_cutNumber(variant.metres)} m'
        : '';
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color:
            dark ? Colors.amber.withValues(alpha: .15) : Colors.amber.shade100,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Wrap(alignment: WrapAlignment.spaceBetween, spacing: 8, children: [
        Text('Astatka · ${_cutNumber(variant.total)} m',
            style: theme.textTheme.labelLarge?.copyWith(
                color: dark ? Colors.amber.shade100 : Colors.brown.shade900)),
        Text('$start m dan keyin$perLane', style: theme.textTheme.bodySmall),
      ]),
    );
  }
}
