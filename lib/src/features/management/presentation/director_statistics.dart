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
    final list = [
      if (byMachine.isEmpty)
        ('Ish hajmi', Icons.inventory_2_outlined, <_Row>[], '—'),
      for (final MapEntry(key: id, value: rows) in byMachine.entries)
        (
          labelFor(id),
          Icons.inventory_2_outlined,
          rows,
          id.isEmpty && rows.length > 1 ? '' : _quantity(_totals(rows))
        ),
      ('Chiqindi', Icons.recycling_outlined, waste, _quantity(_totals(waste))),
      (
        'Baxtsiz hodisalar',
        Icons.health_and_safety_outlined,
        events,
        '${events.length} ta'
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
      final summaryItems = [
        (
          'Ish hajmi',
          Icons.inventory_2_outlined,
          rows,
          id.isEmpty && rows.length > 1 ? '' : _quantity(_totals(rows)),
          _join([
            if (orderCount > 0) '$orderCount ta buyurtma',
            '${rows.length} ta yozuv',
          ]),
        ),
        (
          'Chiqindi',
          Icons.recycling_outlined,
          machineWaste,
          _quantity(_totals(machineWaste)),
          machineWaste.isEmpty
              ? 'Qayd topilmadi'
              : '${machineWaste.length} ta yozuv',
        ),
      ];
      return [
        for (final (i, item) in summaryItems.indexed)
          Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: SummaryCard(
                  slot: _slot(i, summaryItems.length),
                  cornerRadius: 18,
                  title: item.$1,
                  leading: Icon(item.$2),
                  subtitle: item.$5,
                  value: item.$4,
                  valueMaxLines: 3,
                  onTap: () => _open(context, item.$1, sources(item.$3)))),
        if (workerEntries.isNotEmpty) ...[
          Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
              child: Text('Xodimlar',
                  style: Theme.of(context).textTheme.titleMedium)),
          for (final (i, entry) in workerEntries.indexed)
            Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: SummaryCard(
                    slot: _slot(i, workerEntries.length),
                    cornerRadius: 18,
                    title: entry.key,
                    leading: const Icon(Icons.person_outline_rounded),
                    subtitle: '${entry.value.length} ta yozuv',
                    value: _quantity(_totals(entry.value)),
                    valueMaxLines: 3,
                    onTap: () =>
                        _open(context, entry.key, sources(entry.value)))),
        ],
        if (rows.isNotEmpty) ...[
          Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
              child: Text('Yozuvlar',
                  style: Theme.of(context).textTheme.titleMedium)),
          for (final (i, row) in rows.indexed)
            Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: _sourceRow(row, _slot(i, rows.length))),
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
          padding: const EdgeInsets.all(6),
          children: selectedId != null
              ? selectedApparatusContent(selectedId)
              : [
                  if (byMachine.length > 1)
                    Padding(
                        padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
                        child: Text('Ish hajmi',
                            style: Theme.of(context).textTheme.titleMedium)),
                  for (final (i, entry) in list.indexed)
                    Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: SummaryCard(
                            slot: _slot(i, list.length),
                            cornerRadius: 18,
                            title: single && i == 0 ? 'Ish hajmi' : entry.$1,
                            leading: Icon(entry.$2),
                            subtitle: entry.$3.isEmpty
                                ? 'Qayd topilmadi'
                                : _join([
                                    if (single && i == 0) entry.$1,
                                    '${entry.$3.length} ta yozuv',
                                  ]),
                            value: entry.$4,
                            valueMaxLines: 3,
                            onTap: () =>
                                _open(context, entry.$1, sources(entry.$3)))),
                ],
        ),
      )),
    ]);
  }

  Widget _sourceRow(_Row r, M3SegmentVerticalSlot slot) {
    final incident = r['occurred_at'] != null;
    final rowTitle = _txt(r['place'] ?? r['item'] ?? r['id']);
    final date = _when(r['stamp'] ?? r['occurred_at']);
    return SummaryCard(
        slot: slot,
        cornerRadius: 18,
        title: rowTitle,
        subtitle: _join([date, r['machine'], r['person'] ?? r['description']]),
        value: incident
            ? _txt((sections[r['area']] ??
                _areas[r['area']] ??
                (production ? title : null)))
            : _quantity(_totals([r])),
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
            })));
  }

  Widget sources(_Rows data, {Future<void> Function()? onRefresh}) => _list(
      data.length,
      (i, slot) => _sourceRow(data[i], slot),
      onRefresh: onRefresh);
}
