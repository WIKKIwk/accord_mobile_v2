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
  Widget masters(int index) {
    final rows = staff
        .where(
            (r) => r['role'] == 'tayyorlov_masteri' && _area(r) == widget.area)
        .toList();
    final unassigned = staff
        .where((r) =>
            r['role'] == 'tayyorlov_masteri' &&
            !const {'pe', 'cpp', 'other'}.contains(_area(r)))
        .length;
    return Column(children: [
      if (unassigned > 0)
        ListTile(
            leading: const Icon(Icons.info_outline),
            title: Text('$unassigned ta ustaga HR yo‘nalish biriktirmagan'),
            subtitle: const Text('Barcha ustalarni ko‘rish'),
            onTap: () => DrawerNavigation.openRoute(
                context, AppRoutes.directorPreparation)),
      Expanded(
          child: _list(rows.length, (i, slot) {
        final r = rows[i];
        return MenuActionRow.withSubtitle(
            slot: slot,
            leading: _avatar(r),
            title: _name(r),
            subtitle: _join([_areas[widget.area], _dept(r), _presence(r)]),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => DirectorPreparationScreen(
                    master: AdminUserListEntry(
                        id: r['id'],
                        name: _name(r),
                        phone: r['phone'],
                        kind: AdminUserKind.tayyorlovMasteri),
                    initialIndex: index))));
      }, empty: 'Yo‘nalishga usta biriktirilmagan')),
    ]);
  }

  Widget reports() => ListView(children: [
        MenuActionRow(
            slot: _slot(0, 2),
            title: 'Ishlab chiqarish hisoboti',
            icon: Icons.download_outlined,
            onTap: () =>
                DrawerNavigation.openRoute(context, AppRoutes.adminReport)),
        MenuActionRow(
            slot: _slot(1, 2),
            title: 'Chiqindi omborlari',
            icon: Icons.recycling_outlined,
            onTap: () =>
                DrawerNavigation.openRoute(context, AppRoutes.wasteWarehouses)),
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
        if (polymer) ...[
          const SizedBox(height: 16),
          Text('Ishlab chiqarish jurnali',
              style: Theme.of(context).textTheme.titleMedium),
          for (final row in staff.where(
              (r) => r['role'] == 'tayyorlov_masteri' && _area(r) == area))
            ListTile(
                leading: _avatar(row),
                title: Text(_name(row)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => DirectorPreparationScreen(
                        master: AdminUserListEntry(
                            id: row['id'],
                            name: _name(row),
                            phone: row['phone'],
                            kind: AdminUserKind.tayyorlovMasteri),
                        initialIndex: 1)))),
        ],
      ])),
    ]);
  }

  Widget sources(_Rows data) => _list(data.length, (i, slot) {
        final r = data[i];
        final incident = r['occurred_at'] != null;
        final title = _txt(r['place'] ?? r['item'] ?? r['id']);
        final date = _when(r['stamp'] ?? r['occurred_at']);
        return SummaryCard(
            slot: slot,
            cornerRadius: 18,
            title: title,
            subtitle:
                _join([date, r['machine'], r['person'] ?? r['description']]),
            value: incident ? _txt(_areas[r['area']]) : _quantity(_totals([r])),
            onTap: () => _open(
                context,
                title,
                _details({
                  'Vaqt (Toshkent)': date,
                  'Yo‘nalish': _areas[r['area']],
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
