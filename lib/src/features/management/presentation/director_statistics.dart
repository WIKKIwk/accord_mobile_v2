part of 'director_views.dart';

Map<String, num> _totals(_Rows rows) {
  final result = <String, num>{};
  for (final r in rows) {
    for (final key in ['kg', 'meters']) {
      if (r[key] case final num n) result[key] = (result[key] ?? 0) + n;
    }
  }
  return result;
}

String _quantity(Map<String, num> totals) => totals.isEmpty
    ? '—'
    : _join([
        if (totals['kg'] case final num kg) '${_number(kg)} kg',
        if (totals['meters'] case final num m) '${_number(m)} m',
      ]);

extension _Stats on _ViewState {
  Widget reports() => AppRefreshIndicator(
        onRefresh: reload,
        allowRefreshOnShortContent: true,
        child: ListView(
          physics: const TopRefreshScrollPhysics(),
          children: [
            MenuActionRow(
                slot: _slot(0, 2),
                title: 'Ishlab chiqarish hisoboti',
                icon: Icons.download_outlined,
                onTap: () =>
                    Navigator.of(context).pushNamed(AppRoutes.adminReport)),
            MenuActionRow(
                slot: _slot(1, 2),
                title: 'Chiqindi omborlari',
                icon: Icons.recycling_outlined,
                onTap: () =>
                    Navigator.of(context).pushNamed(AppRoutes.wasteWarehouses)),
          ],
        ),
      );

  Widget statistics() {
    final area = widget.area;
    final byMachine = <String, _Rows>{};
    for (final row in metrics) {
      if (row['area'] != area || row['kind'] != 'output') continue;
      // Older Qadoq responses only have the name. In preparation, 'machine'
      // may be a warehouse, so never use it as an apparatus identifier.
      final id = !row.containsKey('apparatus_id') && !production
          ? _txt(row['machine'])
          : _txt(row['apparatus_id']);
      (byMachine[id] ??= []).add(row);
    }
    final names = {
      for (final group in byMachine.entries)
        group.key: group.key.isEmpty
            ? 'Apparat ko‘rsatilmagan'
            : _txt(group.value.first['machine']).isEmpty
                ? group.key
                : _txt(group.value.first['machine']),
    };
    final seen = <String>{};
    final repeated = names.values.where((name) => !seen.add(name)).toSet();
    String labelFor(String id) =>
        repeated.contains(names[id]) ? '${names[id]} · $id' : names[id]!;
    final waste = metrics
        .where((r) => r['area'] == area && r['kind'] == 'waste')
        .toList();
    final events = incidents
        .where((r) => r['area'] == area || r['area'] == 'shared')
        .toList();
    final orderedIds = byMachine.keys.toList()
      ..sort((a, b) {
        if (a.isEmpty) return 1;
        if (b.isEmpty) return -1;
        return labelFor(a).toLowerCase().compareTo(labelFor(b).toLowerCase());
      });
    final selectedId = statsApparatus != null &&
            byMachine.containsKey(statsApparatus)
        ? statsApparatus
        : null;
    final single = byMachine.length == 1;
    final outputRows = [
      if (byMachine.isEmpty)
        ('Ish hajmi', <_Row>[], '—', 'Qayd topilmadi'),
      for (final id in orderedIds)
        (
          single ? 'Ish hajmi' : labelFor(id),
          byMachine[id]!,
          id.isEmpty && byMachine[id]!.length > 1
              ? ''
              : _quantity(_totals(byMachine[id]!)),
          _join([
            if (single) labelFor(id),
            '${byMachine[id]!.length} ta yozuv',
          ]),
        ),
    ];
    final overviewRows = [
      (
        'Chiqindi',
        Icons.recycling_outlined,
        waste,
        _quantity(_totals(waste)),
        waste.isEmpty ? 'Qayd topilmadi' : '${waste.length} ta yozuv',
        true,
      ),
      (
        'Baxtsiz hodisalar',
        Icons.health_and_safety_outlined,
        events,
        '${events.length} ta',
        events.isEmpty ? 'Qayd topilmadi' : '${events.length} ta yozuv',
        false,
      ),
    ];

    List<Widget> selectedApparatusContent(String id) {
      final rows = byMachine[id] ?? const <_Row>[];
      final machineWaste = id.isEmpty
          ? const <_Row>[]
          : waste
              .where((r) =>
                  _txt(r['apparatus_id']) == id ||
                  (!production && _txt(r['machine']) == id))
              .toList();
      final orderCount = rows
          .map((r) => _txt(r['order_id']))
          .where((o) => o.isNotEmpty)
          .toSet()
          .length;
      final byWorker = <String, _Rows>{};
      for (final row in rows) {
        final worker = _txt(row['person']);
        if (worker.isEmpty) continue;
        (byWorker[worker] ??= []).add(row);
      }
      final workerEntries = byWorker.entries.toList()
        ..sort((a, b) {
          final ak = _totals(a.value)['kg'] ?? 0;
          final bk = _totals(b.value)['kg'] ?? 0;
          final byKg = bk.compareTo(ak);
          return byKg != 0
              ? byKg
              : a.key.toLowerCase().compareTo(b.key.toLowerCase());
        });
      final outputValue =
          id.isEmpty && rows.length > 1 ? '' : _quantity(_totals(rows));
      final outputSubtitle = _join([
        if (orderCount > 0) '$orderCount ta buyurtma',
        '${rows.length} ta yozuv',
      ]);
      final wasteValue = _quantity(_totals(machineWaste));
      final wasteSubtitle = machineWaste.isEmpty
          ? 'Qayd topilmadi'
          : '${machineWaste.length} ta yozuv';

      return [
        _StatsApparatusOverviewCard(
          outputValue: outputValue.isEmpty ? '—' : outputValue,
          outputSubtitle: outputSubtitle,
          onTapOutput: () => _open(context, 'Ish hajmi', sources(rows)),
          wasteValue: wasteValue,
          wasteSubtitle: wasteSubtitle,
          accentWaste: machineWaste.isNotEmpty,
          onTapWaste: () => _open(context, 'Chiqindi', sources(machineWaste)),
          workers: [
            for (final entry in workerEntries)
              (
                name: entry.key,
                value: _quantity(_totals(entry.value)),
                meta: '${entry.value.length} ta yozuv',
                onTap: () => _open(context, entry.key, sources(entry.value)),
              ),
          ],
        ),
        if (rows.isNotEmpty) ...[
          const _StatsSectionHeader('Yozuvlar'),
          for (final (i, row) in rows.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: _sourceRow(
                row,
                _slot(i, rows.length),
                hideMachine: true,
              ),
            ),
        ],
      ];
    }

    return Column(children: [
      period,
      if (orderedIds.isNotEmpty)
        ExpandableFilterChip<String?>(
          chipKey: const ValueKey('director-stats-apparatus-filter'),
          label: 'Apparat',
          emptyLabel: 'Barchasi',
          icon: Icons.precision_manufacturing_rounded,
          selectedValue: selectedId,
          expanded: statsApparatusExpanded,
          onToggle: () => change(
            () => statsApparatusExpanded = !statsApparatusExpanded,
          ),
          onSelect: (value) => change(() {
            statsApparatus = value;
            statsApparatusExpanded = false;
          }),
          optionKeyPrefix: 'director-stats-apparatus-option',
          options: [
            const FilterChipOption<String?>(
              key: ValueKey('director-stats-apparatus-option-all'),
              value: null,
              label: 'Barchasi',
            ),
            for (final id in orderedIds)
              FilterChipOption<String?>(
                key: ValueKey('director-stats-apparatus-option-$id'),
                value: id,
                label: labelFor(id),
              ),
          ],
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
        ),
      Expanded(
          child: AppRefreshIndicator(
        onRefresh: reload,
        allowRefreshOnShortContent: true,
        child: ListView(
          physics: const TopRefreshScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 16),
          children: selectedId != null
              ? selectedApparatusContent(selectedId)
              : [
                  if (byMachine.length > 1)
                    const _StatsSectionHeader('Ish hajmi', topPadding: 4),
                  for (final (i, item) in outputRows.indexed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: _StatsMetricRow(
                        slot: _slot(i, outputRows.length),
                        leading: const SquareIconBadge.large(
                          Icons.precision_manufacturing_outlined,
                        ),
                        title: item.$1,
                        value: item.$3,
                        meta: item.$4,
                        onTap: () =>
                            _open(context, item.$1, sources(item.$2)),
                      ),
                    ),
                  const SizedBox(height: 10),
                  for (final (i, item) in overviewRows.indexed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: _StatsMetricRow(
                        slot: _slot(i, overviewRows.length),
                        leading: _StatsTonalIcon(
                          icon: item.$2,
                          errorTint: item.$6 && item.$3.isNotEmpty,
                        ),
                        title: item.$1,
                        value: item.$4,
                        meta: item.$5,
                        onTap: () =>
                            _open(context, item.$1, sources(item.$3)),
                      ),
                    ),
                ],
        ),
      )),
    ]);
  }

  Widget _sourceRow(
    _Row r,
    M3SegmentVerticalSlot slot, {
    bool hideMachine = false,
  }) {
    final incident = r['occurred_at'] != null;
    final rowTitle = _txt(r['place'] ?? r['item'] ?? r['id']);
    final date = _when(r['stamp'] ?? r['occurred_at']);
    final value = incident
        ? _txt((sections[r['area']] ??
            _areas[r['area']] ??
            (production ? title : null)))
        : _quantity(_totals([r]));
    final orderId = _txt(r['order_id']);
    final meta = _join([
      if (orderId.isNotEmpty) '#$orderId',
      date,
      if (!hideMachine) r['machine'],
      r['person'] ?? r['description'],
    ]);
    return _StatsRecordRow(
      slot: slot,
      title: rowTitle,
      meta: meta,
      value: value,
      onTap: () => _open(
          context,
          rowTitle,
          _details({
            'Vaqt (Toshkent)': date,
            'Yo‘nalish': (sections[r['area']] ??
                _areas[r['area']] ??
                (production ? title : null)),
            'Buyurtma': r['order_id'],
            'Uskuna yoki ombor': r['machine'],
            'Xodim': r['person'],
            'Miqdor': incident ? null : _quantity(_totals([r])),
            'Hodisa tafsilotlari': r['description'],
            'Ko‘rilgan choralar': r['action'],
            'Kiritgan': r['editor_name'],
            'Manba': r['id'],
          })),
    );
  }

  Widget sources(_Rows data, {Future<void> Function()? onRefresh}) => _list(
      data.length,
      (i, slot) => _sourceRow(data[i], slot),
      onRefresh: onRefresh);
}

class _StatsSectionHeader extends StatelessWidget {
  const _StatsSectionHeader(this.title, {this.topPadding = 16});

  final String title;
  final double topPadding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(12, topPadding, 12, 8),
      child: Text(
        title,
        style: theme.textTheme.labelLarge?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.1,
        ),
      ),
    );
  }
}

class _StatsTonalIcon extends StatelessWidget {
  const _StatsTonalIcon({required this.icon, this.errorTint = false});

  final IconData icon;
  final bool errorTint;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox.square(
      dimension: 36,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: errorTint
              ? scheme.errorContainer.withValues(alpha: 0.65)
              : scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(
          icon,
          size: 18,
          color: errorTint ? scheme.onErrorContainer : scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

typedef _StatsWorkerItem = ({
  String name,
  String value,
  String meta,
  VoidCallback onTap,
});

class _StatsApparatusOverviewCard extends StatelessWidget {
  const _StatsApparatusOverviewCard({
    required this.outputValue,
    required this.outputSubtitle,
    required this.onTapOutput,
    required this.wasteValue,
    required this.wasteSubtitle,
    required this.accentWaste,
    required this.onTapWaste,
    required this.workers,
  });

  final String outputValue;
  final String outputSubtitle;
  final VoidCallback onTapOutput;
  final String wasteValue;
  final String wasteSubtitle;
  final bool accentWaste;
  final VoidCallback onTapWaste;
  final List<_StatsWorkerItem> workers;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dividerColor = scheme.outlineVariant.withValues(alpha: 0.45);
    return Material(
      color: scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _StatsKpiCell(
                    icon: Icons.inventory_2_outlined,
                    label: 'Ish hajmi',
                    value: outputValue,
                    subtitle: outputSubtitle,
                    onTap: onTapOutput,
                  ),
                ),
                VerticalDivider(
                  width: 1,
                  thickness: 1,
                  indent: 14,
                  endIndent: 14,
                  color: dividerColor,
                ),
                Expanded(
                  child: _StatsKpiCell(
                    icon: Icons.recycling_outlined,
                    label: 'Chiqindi',
                    value: wasteValue,
                    subtitle: wasteSubtitle,
                    accentWaste: accentWaste,
                    onTap: onTapWaste,
                  ),
                ),
              ],
            ),
          ),
          if (workers.isNotEmpty) ...[
            Divider(height: 1, thickness: 1, color: dividerColor),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Text(
                'Xodimlar',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            for (var i = 0; i < workers.length; i++) ...[
              if (i > 0)
                Divider(
                  height: 1,
                  thickness: 1,
                  indent: 58,
                  endIndent: 16,
                  color: dividerColor,
                ),
              _StatsWorkerInlineRow(item: workers[i]),
            ],
            const SizedBox(height: 4),
          ],
        ],
      ),
    );
  }
}

class _StatsKpiCell extends StatelessWidget {
  const _StatsKpiCell({
    required this.icon,
    required this.label,
    required this.value,
    required this.subtitle,
    required this.onTap,
    this.accentWaste = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final String subtitle;
  final VoidCallback onTap;
  final bool accentWaste;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: accentWaste ? scheme.error : scheme.primary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 16,
                  color: scheme.onSurfaceVariant.withValues(alpha: 0.6),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: scheme.onSurface,
                height: 1.2,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const Spacer(),
            const SizedBox(height: 6),
            Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.25,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatsWorkerInlineRow extends StatelessWidget {
  const _StatsWorkerInlineRow({required this.item});

  final _StatsWorkerItem item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return InkWell(
      onTap: item.onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
        child: Row(
          children: [
            InitialAvatar(
              initial: item.name.isEmpty
                  ? '?'
                  : item.name.characters.first.toUpperCase(),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Wrap(
                    spacing: 8,
                    runSpacing: 2,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (item.value.isNotEmpty)
                        Text(
                          item.value,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: scheme.primary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      if (item.meta.isNotEmpty)
                        Text(
                          item.meta,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: scheme.onSurfaceVariant.withValues(alpha: 0.6),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatsMetricRow extends StatelessWidget {
  const _StatsMetricRow({
    required this.slot,
    required this.leading,
    required this.title,
    required this.value,
    required this.meta,
    required this.onTap,
  });

  final M3SegmentVerticalSlot slot;
  final Widget leading;
  final String title;
  final String value;
  final String meta;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final radius = M3SegmentedListGeometry.borderRadius(slot, 20);
    return Material(
      color: scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(borderRadius: radius),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 13, 12, 13),
          child: Row(
            children: [
              leading,
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      runSpacing: 2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (value.isNotEmpty)
                          Text(
                            value,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: scheme.primary,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        if (meta.isNotEmpty)
                          Text(
                            meta,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: scheme.onSurfaceVariant.withValues(alpha: 0.6),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatsRecordRow extends StatelessWidget {
  const _StatsRecordRow({
    required this.slot,
    required this.title,
    required this.meta,
    required this.value,
    required this.onTap,
  });

  final M3SegmentVerticalSlot slot;
  final String title;
  final String meta;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final radius = M3SegmentedListGeometry.borderRadius(slot, 20);
    return Material(
      color: scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(borderRadius: radius),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 13, 12, 13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: scheme.onSurface,
                        height: 1.25,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: scheme.onSurfaceVariant.withValues(alpha: 0.6),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Text(
                      meta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  if (value.isNotEmpty) ...[
                    const SizedBox(width: 10),
                    Text(
                      value,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurface,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
