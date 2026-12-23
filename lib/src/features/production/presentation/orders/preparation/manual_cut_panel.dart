part of '../production_orders_screen.dart';

extension _ManualCutPanel on _PreparationOrdersListState {
  void Function(int, int)? _laneMover(_MicronRun cut) {
    if (_loading || _metreEditor(cut) == null) return null;
    final revision = _cutRevision;
    return (from, to) {
      if (_loading || !_cutEditorCurrent(cut, revision)) return;
      _applyCutEdit(cut, cut.run.moveLane(from, to));
    };
  }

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
          final cut = _cutForEditor;
          final limits = cut == null
              ? null
              : CuttingLimits.fromSettings(_cutSettings, cut.micron);
          if (!_current || cut == null || limits == null) {
            return const DetailSheet(children: [Text('Bichim yangilanmoqda…')]);
          }
          final run = cut.run;
          final groups = _manualGroups(run);
          return _ManualCutDetails(
            cut: cut,
            groups: groups,
            limits: limits,
            width: _manualWidth(Theme.of(context), run, limits),
            onEdit: _loading ? null : _metreEditor(cut),
            onMove: _laneMover(cut),
            onHadavoy: _loading ? null : _hadavoyEditor(cut, limits),
          );
        },
      ),
    );
  }

  List<PreparationCutGroup> _manualGroups(CuttingRun run) {
    final rows = {
      for (final row in _rows)
        if (run.lanes.containsKey(row.id)) row.id: row
    };
    // Match the order used by preparationCuttingPlanPayload. A conversion
    // uses an existing lane, only standalone variants add to the web width.
    return [
      for (final id in run.lanes.keys.toList()..sort())
        (
          orderId: id,
          hadavoyIndex: null,
          title: rows[id]!.title,
          metres: run.output(id),
          label:
              rows[id]!.code.isEmpty ? rows[id]!.orderNumber : rows[id]!.code,
          width: rows[id]!.cuttingWidthMm!,
          count: run.lanes[id]!,
        ),
      for (final (index, variant) in run.variants.indexed)
        if (variant.orderId == null)
          (
            orderId: null,
            hadavoyIndex: variant.hadavoy ? index : null,
            title: variant.hadavoy && run.metres > variant.metres
                ? 'Astatka · ${_cutNumber(run.metres - variant.metres)} m' : '',
            metres: variant.total,
            label: variant.hadavoy ? 'Hadavoy' : 'Variant',
            width: variant.width,
            count: variant.lanes
          ),
    ];
  }

  Widget _cutOverruns(CuttingRun run, {bool compact = false}) {
    final theme = Theme.of(context);
    final lines = <String>[];
    var stock = 0;
    for (final group in _manualGroups(run)) {
      final id = group.orderId;
      if (id == null && group.hadavoyIndex == null) continue;
      final lengths = id == null ? [group.metres] : run.laneMetres(id);
      if (id == null) stock++;
      for (final (index, length) in lengths.indexed) {
        final tail = run.metres - length;
        if (tail <= 1e-7) continue;
        final source = id == null
            ? 'Hadavoy $stock'
            : '${group.label} · ${index + 1}-kadr';
        lines.add('$source · ${_cutNumber(group.width)} mm × ${_cutNumber(tail)} m');
      }
    }
    if (lines.isEmpty) {
      return compact ? const SizedBox.shrink() : const Text('Astatka yo‘q');
    }
    final style = compact ? theme.textTheme.bodySmall : theme.textTheme.bodyMedium;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Astatka', style: style?.copyWith(
            fontWeight: FontWeight.bold,
            color: theme.brightness == Brightness.dark
                ? Colors.amber.shade300 : Colors.amber.shade900,
          )),
          for (final line in lines) Text(line, style: style),
        ],
      ),
    );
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
            PreparationCutStrip(groups,
                key: const ValueKey('manual-cut-strip'),
                laneOrder: run.physicalLanes,
                onMove: _laneMover(cut),
                onLaneLongPress: _metreEditor(cut),
                onHadavoy: _hadavoyEditor(cut, limits),
                locks: run.locks,
                lengths: {for (final id in run.lanes.keys) id: run.laneMetres(id)},
                extra: limits.extra,
                free: max(0.0, limits.maximum - run.width),
                over: width.over),
            if (run.overrunMetres > 0) _cutOverruns(run, compact: true),
            if (_overVariantLimit(run))
              Text('Variant limitidan oshdi',
                  style: theme.textTheme.bodySmall?.copyWith(color: colors.error)),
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
                      child: _cutSubmitButton(width.fits && !_overVariantLimit(run) ? cut : null),
                    )),
              ]),
            ],
          ],
        ),
      ),
    );
  }
}

typedef _ManualWidth = ({
  bool fits,
  bool over,
  String value,
  String status,
  Color accent,
});
