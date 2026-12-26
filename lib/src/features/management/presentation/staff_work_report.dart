part of 'director_views.dart';

String _workLabel(List<StaffMachineWork> groups) {
  if (groups.isEmpty) return '—';
  if (groups.length == 1) {
    final group = groups.single;
    final amount = _join([group.quantity('kg'), group.quantity('meters')]);
    if (amount.isNotEmpty && !group.missing.keys.any(group.totals.containsKey)) {
      return amount;
    }
  }
  final records =
      groups.fold<int>(0, (count, group) => count + group.rows.length);
  return '$records ta yozuv';
}

String _workItem(_Row row) => _join([
      if (row['kind'] == 'waste') 'Chiqindi',
      row['item'],
      row['order_id'],
    ]);

String _workQuantity(_Row row) => _join([
      if (row['kg'] != null) '${workAmount(row['kg'])} kg',
      if (row['meters'] != null) '${workAmount(row['meters'])} m',
    ]);

extension _StaffReport on _ViewState {
  Iterable<Widget> staffReport(
      _Row person, List<StaffMachineWork> groups) sync* {
    final end = DateTime.parse(
        person['work_date'] as String? ?? productionToday().toIso8601String());
    final start = DateTime(end.year, end.month, end.day - days + 1);
    String date(DateTime d) => d.toIso8601String().split('T').first;
    final from = date(start), to = date(end);
    yield ListTile(
      title: Text('$days kunlik ish hajmi'),
      subtitle: Text(groups.isEmpty ? 'Qayd topilmadi' : '$from – $to'),
      trailing: groups.isEmpty
          ? null
          : Builder(
              builder: (ctx) => IconButton(
                    tooltip: 'Hisobotni saqlash (CSV)',
                    icon: const Icon(Icons.download_outlined),
                    onPressed: () async {
                      if (!current) return;
                      try {
                        final id = _txt(person['id'])
                            .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
                        await FilePicker.platform.saveFile(
                          fileName: 'ishchi_${id}_${from}_$to.csv',
                          bytes: staffWorkCsv(person, groups),
                        );
                      } catch (_) {
                        if (ctx.mounted && current) {
                          ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(
                              content: Text('Faylni saqlab bo‘lmadi')));
                        }
                      }
                    },
                  )),
    );
    for (var i = 0; i < groups.length; i++) {
      final group = groups[i];
      final title = staffWork!.labels[group.key]!;
      final sectionName = sections[group.key.$1] ?? _areas[group.key.$1];
      yield Builder(
          builder: (ctx) => CatalogListRow(
                slot: _slot(i, groups.length),
                icon: Icons.precision_manufacturing_outlined,
                title: title,
                subtitle: _join([
                  sectionName,
                  group.quantity('kg'),
                  group.quantity('meters'),
                  if (group.quantity('waste') case final value?)
                    'Chiqindi $value',
                  if (group.missing.keys.any(group.totals.containsKey))
                    'O‘lchovlar to‘liq emas',
                ]),
                value: '${group.rows.length} ta yozuv',
                subtitleMaxLines: 2,
                onTap: () {
                  if (!current) return;
                  _open(
                      ctx,
                      _name(person),
                      WorkerOutputHistory<_Row>(
                        title: title,
                        subtitle: '$from – $to',
                        items: group.rows,
                        summary: WorkerOutputSummary(
                          title: '${group.rows.length} ta yozuv',
                          children: [
                            for (final (field, label) in const [
                              ('kg', 'Netto'),
                              ('meters', 'Uzunlik'),
                              ('waste', 'Chiqindi')
                            ])
                              if (group.quantity(field) case final value?)
                                WorkerOutputTotalLine(
                                    label: label,
                                    value: value,
                                    missingCount: group.missing[field] ?? 0),
                            if (group.key.$1 == 'qadoq' &&
                                group.identified &&
                                person['role'] == 'worker')
                              Builder(
                                  builder: (context) => TextButton.icon(
                                        icon:
                                            const Icon(Icons.download_outlined),
                                        label: const Text('Excel hisoboti'),
                                        onPressed: () {
                                          if (!current) return;
                                          final condition = ReportCondition()
                                            ..workers[_txt(person['id'])] =
                                                _name(person)
                                            ..machines[group.key.$2] = title;
                                          showProductionReportFiles(context,
                                              title: _name(person),
                                              period: '$from – $to',
                                              active: () =>
                                                  context.mounted && current,
                                              request: {
                                                'from': from,
                                                'to': to,
                                                'format': 'Excel',
                                                'conditions': [
                                                  condition.toJson()
                                                ],
                                                'order_ids': <String>[],
                                              });
                                        },
                                      )),
                          ],
                        ),
                        itemBuilder: (row, index) => WorkerOutputCard(
                          index: index,
                          title: _workItem(row).isEmpty
                              ? _txt(row['id'])
                              : _workItem(row),
                          children: [
                            Text(_when(row['stamp'])),
                            Text(_workQuantity(row)),
                            if (_txt(row['barcode']).isNotEmpty)
                              Text(_txt(row['barcode'])),
                          ],
                          onTap: () => _open(
                              ctx,
                              _name(person),
                              _details(
                                {
                                  'Buyurtma': row['order_id'],
                                  'Manba': _formatSourceLabel(row),
                                  'Vaqt (Toshkent)': _when(row['stamp']),
                                  'Boshlanish': row['started_at'] == null
                                      ? null
                                      : _when(row['started_at']),
                                  'Xodim': _name(person),
                                  'Uskuna yoki ombor': row['machine'],
                                  'Bo‘lim': sectionName,
                                  'Miqdor': _workQuantity(row),
                                  'Brutto (kg)': row['gross_kg'],
                                  'Bobina (kg)': row['bobina_kg'],
                                  'Shtrix-kod': row['barcode'],
                                  'Bichim ID': row['job_id'],
                                  'Amal': row['action'],
                                  row['kind'] == 'waste' ? 'Sabab' : 'Mahsulot':
                                      _parseBatchLabel(_txt(row['item']))
                                          .product,
                                },
                                sourceId: _txt(row['id']),
                              )),
                        ),
                      ));
                },
              ));
    }
  }
}
