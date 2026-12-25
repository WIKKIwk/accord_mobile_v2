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
    final waste = metrics
        .where((r) => r['area'] == area && r['kind'] == 'waste')
        .toList();
    final events = incidents
        .where((r) => r['area'] == area || r['area'] == 'shared')
        .toList();
    final single = byMachine.length == 1;
    final list = [
      if (byMachine.isEmpty)
        ('Ish hajmi', Icons.inventory_2_outlined, <_Row>[], '—'),
      for (final MapEntry(key: id, value: rows) in byMachine.entries)
        (
          repeated.contains(names[id]) ? '${names[id]} · $id' : names[id]!,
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
    return Column(children: [
      period,
      Expanded(
          child: AppRefreshIndicator(
        onRefresh: reload,
        allowRefreshOnShortContent: true,
        child: ListView(
          physics: const TopRefreshScrollPhysics(),
          padding: const EdgeInsets.all(6),
          children: [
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
                      onTap: () => _open(context, entry.$1, sources(entry.$3)))),
          ],
        ),
      )),
    ]);
  }

  Widget sources(_Rows data, {Future<void> Function()? onRefresh}) =>
      _list(data.length, (i, slot) {
        final r = data[i];
        final incident = r['occurred_at'] != null;
        final rowTitle = _txt(r['place'] ?? r['item'] ?? r['id']);
        final date = _when(r['stamp'] ?? r['occurred_at']);
        return SummaryCard(
            slot: slot,
            cornerRadius: 18,
            title: rowTitle,
            subtitle:
                _join([date, r['machine'], r['person'] ?? r['description']]),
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
      }, onRefresh: onRefresh);
}
