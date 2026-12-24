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
  Widget reports() => ListView(children: [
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
      ]);

  Widget statistics() {
    final area = widget.area;
    final output = metrics
        .where((r) => r['area'] == area && r['kind'] == 'output')
        .toList();
    final waste = metrics
        .where((r) => r['area'] == area && r['kind'] == 'waste')
        .toList();
    final events = incidents
        .where((r) => r['area'] == area || r['area'] == 'shared')
        .toList();
    final list = [
      (
        'Ish hajmi',
        Icons.inventory_2_outlined,
        output,
        _quantity(_totals(output))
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
          child: ListView(padding: const EdgeInsets.all(6), children: [
        for (final (i, entry) in list.indexed)
          Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: SummaryCard(
                  slot: _slot(i, list.length),
                  cornerRadius: 18,
                  title: entry.$1,
                  leading: Icon(entry.$2),
                  subtitle: entry.$3.isEmpty
                      ? 'Qayd topilmadi'
                      : '${entry.$3.length} ta yozuv',
                  value: entry.$4,
                  onTap: () => _open(context, entry.$1, sources(entry.$3)))),
      ])),
    ]);
  }

  Widget sources(_Rows data) => _list(data.length, (i, slot) {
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
      });
}
