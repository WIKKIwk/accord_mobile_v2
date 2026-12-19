part of '../production_orders_screen.dart';

extension _ManualCutPanel on _PreparationOrdersListState {
  Widget _cutLayout(bool manual, bool visible, Widget content) => LayoutBuilder(
        builder: (context, box) => Column(
          children: [
            Expanded(
              child: Stack(fit: StackFit.expand, children: [
                content,
              ]),
            ),
            if (visible)
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: box.maxHeight * 0.65),
                child: SingleChildScrollView(
                  primary: false,
                  child: SizedBox(width: double.infinity, child: _cutSummary()),
                ),
              ),
          ],
        ),
      );

  void _manualDetails() {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ValueListenableBuilder<int>(
        valueListenable: _listRevision,
        builder: (context, _, __) {
          final cut = _activeCut ?? _manualCutDraft;
          final limits = cut == null
              ? null
              : CuttingLimits.fromSettings(_cutSettings, cut.micron);
          if (!_current || cut == null || limits == null || !_cutDataReady) {
            return const DetailSheet(children: [Text('Bichim yangilanmoqda…')]);
          }
          final run = cut.run;
          final groups = _manualGroups(run);
          return _ManualCutDetails(
            cut: cut,
            groups: groups,
            limits: limits,
            width: _manualWidth(Theme.of(context), run, limits),
          );
        },
      ),
    );
  }

  List<_ManualCutGroup> _manualGroups(CuttingRun run) {
    final rows = {
      for (final row in _rows)
        if (run.lanes.containsKey(row.id)) row.id: row
    };
    // Match the order used by preparationCuttingPlanPayload. A conversion
    // uses an existing lane, only standalone variants add to the web width.
    return [
      for (final id in run.lanes.keys.toList()..sort())
        (
          order: rows[id]!,
          label:
              rows[id]!.code.isEmpty ? rows[id]!.orderNumber : rows[id]!.code,
          width: rows[id]!.cuttingWidthMm!,
          count: run.lanes[id]!,
        ),
      for (final variant in run.variants)
        if (variant.orderId == null)
          (
            order: null,
            label: 'Variant',
            width: variant.width,
            count: variant.lanes
          ),
    ];
  }

  _ManualWidth _manualWidth(
      ThemeData theme, CuttingRun run, CuttingLimits limits) {
    final colors = theme.colorScheme;
    final fits = limits.allows(run.width);
    final over = !fits && run.width > limits.maximum;
    final difference = fits || over
        ? (limits.maximum - run.width).abs()
        : limits.minimum - run.width;
    final mm = '${_cutNumber(difference)} mm';
    final status = fits
        ? (difference < 0.0005 ? 'En to‘ldi' : '$mm bo‘sh')
        : over
            ? '$mm ortiq'
            : 'Minimumga $mm kerak';
    final accent = fits
        ? (theme.brightness == Brightness.dark
            ? Colors.green.shade200
            : Colors.green.shade800)
        : over
            ? colors.error
            : (theme.brightness == Brightness.dark
                ? Colors.amber.shade200
                : Colors.orange.shade900);
    return (fits: fits, over: over, value: mm, status: status, accent: accent);
  }

  Widget _manualPanel(_MicronRun cut, CuttingLimits limits) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final run = cut.run;
    final groups = _manualGroups(run);
    final width = _manualWidth(theme, run, limits);
    final count = groups.fold<int>(0, (sum, group) => sum + group.count);
    final manual = _cutMode == _CutMode.manual;
    final canFill =
        manual && !_variantCutApproved && _canFillCutWidth(cut, limits);
    return Material(
      key: const ValueKey('preparation-cut-summary'),
      color: colors.surfaceContainerLowest,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      children: [
                        Text('${_cutNumber(run.width)} mm',
                            style: theme.textTheme.titleMedium),
                        Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(
                              width.fits
                                  ? Icons.check_circle_outline_rounded
                                  : width.over
                                      ? Icons.error_outline_rounded
                                      : Icons.info_outline_rounded,
                              color: width.accent,
                              size: 16),
                          const SizedBox(width: 4),
                          Flexible(
                              child: Text(width.status,
                                  style: theme.textTheme.labelMedium
                                      ?.copyWith(color: width.accent))),
                        ]),
                      ],
                    ),
                    if (!_manualCutCollapsed)
                      Text(
                          'Apparat ${_cutNumber(limits.minimum)}–${_cutNumber(limits.maximum)} mm'
                          '${limits.extra > 0 ? ' · +${_cutNumber(limits.extra)} mm qo‘shimcha' : ''}',
                          style: theme.textTheme.bodySmall
                              ?.copyWith(color: colors.onSurfaceVariant)),
                  ],
                ),
              ),
              if (!manual)
                _cutIconButton(
                  icon: Icons.close_rounded,
                  tooltip: 'Bichishni yopish',
                  onPressed: _closeCut,
                ),
              _cutIconButton(
                  icon: _manualCutCollapsed
                      ? Icons.expand_less_rounded
                      : Icons.expand_more_rounded,
                  tooltip: _manualCutCollapsed
                      ? 'Bichim panelini kengaytirish'
                      : 'Bichim panelini yig‘ish',
                  onPressed: () => _updateCut(
                      () => _manualCutCollapsed = !_manualCutCollapsed)),
            ]),
            const SizedBox(height: 6),
            _ManualCutStrip(groups, run, limits),
            if (!_manualCutCollapsed) ...[
              if (!manual && _shownCutRuns.length > 1)
                Row(children: [
                  _cutIconButton(
                    icon: Icons.chevron_left_rounded,
                    tooltip: 'Oldingi bichim',
                    onPressed: _runIndex == 0
                        ? null
                        : () => _updateCut(() => _runIndex--),
                  ),
                  Expanded(
                      child: Text(
                          '${_runIndex + 1}/${_shownCutRuns.length} bichim · ${cut.micron} µm',
                          textAlign: TextAlign.center)),
                  _cutIconButton(
                    icon: Icons.chevron_right_rounded,
                    tooltip: 'Keyingi bichim',
                    onPressed: _runIndex + 1 == _shownCutRuns.length
                        ? null
                        : () => _updateCut(() => _runIndex++),
                  ),
                ])
              else if (!manual && _micron == null)
                Text('${cut.micron} µm', style: theme.textTheme.bodySmall),
              if (!manual && _cutHasUnplanned && !_variantCutApproved)
                Text('Qolgan metraj uchun en oralig‘iga mos bichim topilmadi.',
                    style: theme.textTheme.bodySmall),
              if (canFill || _variantCutRuns.isNotEmpty)
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    if (canFill) _fillCutWidthButton(cut.micron, limits),
                    if (_variantCutRuns.isNotEmpty) _variantButton(),
                  ],
                ),
              const SizedBox(height: 4),
              Row(children: [
                Expanded(
                  flex: 6,
                  child: Tooltip(
                    message: 'Bichim tafsilotlari',
                    child: InkWell(
                      onTap: _manualDetails,
                      borderRadius: BorderRadius.circular(10),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: Row(children: [
                          Expanded(
                              child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                  'Keng rulon · ${_cutNumber(run.metres)}\u00a0m',
                                  style: theme.textTheme.labelMedium),
                              Text('$count kadr · Tafsilotlar',
                                  style: theme.textTheme.labelMedium
                                      ?.copyWith(color: colors.primary)),
                            ],
                          )),
                          Icon(Icons.expand_less_rounded,
                              color: colors.primary),
                        ]),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                    flex: 5,
                    child: ConstrainedBox(
                      constraints:
                          const BoxConstraints(minWidth: 120, minHeight: 46),
                      child: _cutSubmitButton(width.fits ? cut : null),
                    )),
              ]),
            ],
          ],
        ),
      ),
    );
  }
}

typedef _ManualCutGroup = ({
  PreparationOrderListRow? order,
  String label,
  double width,
  int count,
});

typedef _ManualWidth = ({
  bool fits,
  bool over,
  String value,
  String status,
  Color accent,
});

class _ManualCutStrip extends StatelessWidget {
  const _ManualCutStrip(this.groups, this.run, this.limits);

  final List<_ManualCutGroup> groups;
  final CuttingRun run;
  final CuttingLimits limits;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final extra = limits.extra;
    final free = max(0.0, limits.maximum - run.width);
    final over = !limits.allows(run.width) && run.width > limits.maximum;
    int flex(double width) => max(1, (width * 1000).round());
    return SizedBox(
      key: const ValueKey('manual-cut-strip'),
      height: 46,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(9),
        child: ColoredBox(
          color: colors.surfaceContainerHigh,
          child: Row(
            textDirection: TextDirection.ltr,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, group) in groups.indexed)
                Expanded(
                  flex: flex(group.width * group.count),
                  child: LayoutBuilder(builder: (context, box) {
                    final foreground = over
                        ? colors.onErrorContainer
                        : index.isEven
                            ? colors.onPrimaryContainer
                            : colors.onSecondaryContainer;
                    final width = '${_cutNumber(group.width)} mm';
                    final individual = box.maxWidth / group.count >= 54;
                    final background = over
                        ? colors.errorContainer
                        : index.isEven
                            ? colors.primaryContainer
                            : colors.secondaryContainer;
                    return Semantics(
                      label: '${group.label} · ${group.count} × $width',
                      excludeSemantics: true,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: background,
                          border: index == 0
                              ? null
                              : Border(
                                  left: BorderSide(
                                      color: foreground, width: 1.5)),
                        ),
                        child: CustomPaint(
                          painter: CutLaneDividers(List.filled(group.count, 1),
                              foreground.withValues(alpha: .5)),
                          child: Row(
                            textDirection: TextDirection.ltr,
                            children: [
                              for (var i = 0;
                                  i < (individual ? group.count : 1);
                                  i++)
                                Expanded(
                                    child: Center(
                                        child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: ColoredBox(
                                      color: background,
                                      child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(group.label,
                                                style: theme
                                                    .textTheme.labelMedium
                                                    ?.copyWith(
                                                        color: foreground,
                                                        fontWeight:
                                                            FontWeight.bold)),
                                            Text(
                                                individual || group.count == 1
                                                    ? width
                                                    : '${group.count} × $width',
                                                style: theme
                                                    .textTheme.labelSmall
                                                    ?.copyWith(
                                                        color: foreground)),
                                          ])),
                                ))),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              if (extra > 0)
                Expanded(
                    flex: flex(extra),
                    child: ColoredBox(color: colors.outline)),
              if (free > 0) Spacer(flex: flex(free)),
            ],
          ),
        ),
      ),
    );
  }
}
