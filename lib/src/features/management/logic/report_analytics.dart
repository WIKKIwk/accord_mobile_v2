part of 'report_tables.dart';

String? _flag(dynamic v) => v == null
    ? null
    : v == true
        ? 'Ha'
        : 'Yo‘q';

// Reversals carry the opposite stock delta. Reservations are not consumption.
num? _used(RecordRow row) {
  if (!const {'consumption_posted', 'consumption_reversed'}
      .contains(row['kind'])) {
    return null;
  }
  final delta = _number(row['delta']);
  return delta == null ? null : -delta;
}

RecordRow _snapshot(dynamic raw) {
  if (raw is Map<String, dynamic>) return raw;
  if (raw is String && raw.trimLeft().startsWith('{')) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is RecordRow) return decoded;
    } on FormatException {
      // The original text remains in the audit table.
    }
  }
  return {};
}

Iterable<List<Object?>> _changes(RecordRow h, String number) sync* {
  final before = _snapshot(h['old_value']), after = _snapshot(h['new_value']);
  for (final key in {...before.keys, ...after.keys}..remove('payload_json')) {
    final a = before[key], b = after[key];
    if (a == b) continue;
    yield [
      number,
      h['batch'],
      localTime(h['at_time']),
      key,
      a,
      b,
      a is num && b is num ? _round(b - a) : null,
      h['person'],
      h['reason'],
      h['event_id'],
      h['oid'],
      h['worker']
    ];
  }
}

num? _known(List<RecordRow> output, String key) {
  final measured = output.where((r) => _number(r[key]) != null);
  return output.isNotEmpty && measured.isEmpty ? null : total(measured, key);
}

List<ReportTable> _analytics(
    ReportData source,
    Map<(String, String, String, String, String), _Stats> groups,
    List<RecordRow> batches,
    List<RecordRow> sessions,
    List<RecordRow> pallets,
    List<RecordRow> bins,
    List<RecordRow> scans,
    List<RecordRow> history,
    List<RecordRow> materials,
    List<RecordRow> events) {
  String no(RecordRow r) => value(source.orders[r['oid']] ?? r, 'number');
  String machine(RecordRow r) => source.machine(r['machine']);
  final daily = ReportTable(
      'Kunlik tahlil',
      'Sana|Ishchi ID|Ishchi|Lavozim|Apparat ID|Apparat|Jarayon|Buyurtma ID|Buyurtma|Mijoz|Mahsulot|Artikul|Bosqich ID|Yakuniy bosqich|Rulon|Metr|Brutto, kg|Bobina, kg|Netto, kg|Tayyor, m|Tayyor, kg|Ma’lum metr|Ma’lum netto, kg|Metr yo‘q, dona|Netto yo‘q, dona|Rulon chiqindisi, kg|Faol, soniya|Qo‘lda pauza, soni|Pauza, soniya|Rulon ajratish, soni|Ajratilgandan keyin, soniya|Muzlatilgan, soniya|Metr/soat|Netto kg/soat|Birinchi rulon tugadi|Oxirgi rulon tugadi',
      []);
  final sorted = groups.keys.toList()..sort((a, b) => a.$1.compareTo(b.$1));
  for (final key in sorted) {
    final (day, id, oid, mid, node) = key;
    final s = groups[key]!, o = source.orders[oid]!, output = s.output;
    final last = source.stages[(oid, mid, node)]?['final'];
    final m = total(output, 'meters'), kg = total(output, 'net');
    final waste = output.where(
        (b) => value(b, 'unit').toLowerCase() == 'kg' && b['waste'] != null);
    num? rate(num? n) =>
        s.active > 0 && n != null ? _round(n * 3600 / s.active) : null;
    daily.body.add([
      day,
      id,
      s.person,
      s.role,
      mid,
      source.machine(mid),
      source.families[mid],
      oid,
      o['number'],
      o['customer'],
      o['product'],
      o['item'],
      node,
      _flag(last),
      output.length,
      m,
      total(output, 'gross'),
      total(output, 'tare'),
      kg,
      last == true ? m : null,
      last == true ? kg : null,
      _known(output, 'meters'),
      _known(output, 'net'),
      output.where((b) => b['meters'] == null).length,
      output.where((b) => b['net'] == null).length,
      waste.isEmpty ? null : total(waste, 'waste'),
      s.active,
      s.pauses,
      s.paused,
      s.detached,
      s.detachSeconds,
      s.frozen,
      rate(m),
      rate(kg),
      if (output.isEmpty) ...[
        null,
        null
      ] else ...[
        localTime(output.first['finished']),
        localTime(output.last['finished'])
      ]
    ]);
  }
  final links = ReportTable(
      'Rulon manbalari',
      'Buyurtma|Chiqish ruloni ID|Kirish ruloni ID|Tartib|Manba turi|Manba apparati|Kirish QR|Sessiya|Buyurtma ID|Apparat ID|Bosqich ID|Ishchi ID|Tugash',
      [
        for (final b in batches)
          for (final link in rows(b, 'inputs'))
            [
              no(b),
              b['batch'],
              link['input_batch_id'],
              link['sequence_no'],
              link['source_kind'],
              link['source_apparatus'],
              link['input_qr_payload'],
              b['session'],
              b['oid'],
              b['machine'],
              b['node'],
              b['worker'],
              localTime(b['finished'])
            ]
      ]);
  final distinct = batches.map((b) => b['batch']).toSet();
  final used = <String, List<RecordRow>>{};
  for (final r in materials) {
    if (_used(r) != null) (used[value(r, 'unit')] ??= []).add(r);
  }
  final corrections = history.where((r) => r['kind'] == 'Tuzatish');
  return [
    daily,
    links,
    ReportTable(
        'Sessiyalar',
        'Buyurtma|Sessiya|Apparat|Joriy mas’ul|Rol|Joriy holat|Boshlandi|Yangilandi|So‘nggi amal|Mahsulotsiz yakun|Izoh|Muammo|Buyurtma ID|Apparat ID|Bosqich ID|Mas’ul ID',
        [
          for (final r in sessions)
            [
              no(r),
              r['session'],
              machine(r),
              r['person'],
              r['role'],
              _label(r['status']),
              localTime(r['started']),
              localTime(r['updated']),
              r['last_action'],
              _flag(r['no_output']),
              r['note'],
              r['issue'],
              r['oid'],
              r['machine'],
              r['node'],
              r['worker']
            ]
        ]),
    ReportTable(
        'Paddon harakati',
        'Buyurtma|Vaqt|Amal|Paddon|Joriy joy|Rulon ID|Apparat|Ishlab chiqardi|Amalni bajardi|Buyurtma ID|Apparat ID|Bosqich ID|Ishchi ID|Paddon ID|Bog‘lanish ID',
        [
          for (final r in pallets)
            [
              no(r),
              localTime(r['at_time']),
              r['kind'],
              r['pallet'],
              r['location'],
              r['batch'],
              machine(r),
              r['producer'],
              r['person'],
              r['oid'],
              r['machine'],
              r['node'],
              r['worker'],
              r['paddon_id'],
              r['movement_id']
            ]
        ]),
    ReportTable(
        'Chiqindi qutisi',
        'Buyurtma|Vaqt|Apparat|Ijrochi|Manba|Kiritildi, kg|Qayd etildi, kg|Sabab|Sessiya|Sikl ID|Buyurtma ID|Apparat ID|Bosqich ID|Ijrochi ID|Yozuv ID|Rol',
        [
          for (final r in bins)
            [
              no(r),
              localTime(r['at_time']),
              machine(r),
              r['person'],
              r['origin'],
              r['reported_kg'],
              r['recorded_kg'],
              r['reason'],
              r['session'],
              r['cycle_id'],
              r['oid'],
              r['machine'],
              r['node'],
              r['worker'],
              r['id'],
              r['role']
            ]
        ]),
    ReportTable(
        'Skanlar',
        'Buyurtma|Biriktirildi|Qaytarildi|Apparat|Ishchi|Kirish ruloni ID|Manba turi|Manba apparati|QR|Sessiya|Buyurtma ID|Apparat ID|Bosqich ID|Ishchi ID|Skan ID',
        [
          for (final r in scans)
            [
              no(r),
              localTime(r['linked']),
              localTime(r['returned']),
              machine(r),
              r['person'],
              r['batch'],
              r['source_kind'],
              r['source_apparatus'],
              r['qr'],
              r['session'],
              r['oid'],
              r['machine'],
              r['node'],
              r['worker'],
              r['claim_id']
            ]
        ]),
    ReportTable(
        'Tuzatishlar',
        'Buyurtma|Rulon ID|Vaqt|Maydon|Avval|Keyin|Farq|Tuzatgan|Sabab|Hodisa ID|Buyurtma ID|Ishchi ID',
        [for (final h in corrections) ..._changes(h, no(h))]),
    ReportTable('Nazorat', 'Ko‘rsatkich|Qiymat|Izoh', [
      ['Rulonlar', batches.length, 'Tanlangan davr va filtr bo‘yicha'],
      [
        'Takroriy rulon ID',
        batches.length - distinct.length,
        'Kutilgan qiymat 0'
      ],
      [
        'Kunlik tahlildagi farq',
        batches.length -
            groups.values.fold<int>(0, (n, s) => n + s.output.length),
        'Rulon soni bo‘yicha kutilgan farq 0'
      ],
      [
        'Ishchi ID yo‘q',
        batches.where((b) => value(b, 'worker').isEmpty).length,
        'Faqat umumiy hisobotda'
      ],
      [
        'Bosqich aniqlanmagan',
        batches
            .where((b) => source.stages[stageKey(b)]?['final'] == null)
            .length,
        'Tayyor mahsulotga kiritilmagan rulonlar'
      ],
      ['Metr yo‘q', batches.where((b) => b['meters'] == null).length, 'Rulon'],
      ['Netto yo‘q', batches.where((b) => b['net'] == null).length, 'Rulon'],
      ['Ma’lum metr', _known(batches, 'meters'), 'Faqat o‘lchangan rulonlar'],
      ['Ma’lum netto, kg', _known(batches, 'net'), 'Faqat o‘lchangan rulonlar'],
      [
        'Manba bog‘lanishlari',
        links.body.length,
        'Kirish va chiqish juftliklari'
      ],
      [
        'Sessiyalar',
        sessions.length,
        'Joriy mas’ul rulon ijrochisidan farq qilishi mumkin'
      ],
      [
        'Davrdagi amallar',
        events.where((e) => e['carried'] != true).length,
        'Davrdan oldingi holatlar chiqarildi'
      ],
      ['Paddon harakatlari', pallets.length, 'Joylash va olish'],
      [
        'Ombor qabuli',
        history.where((h) => h['kind'] == 'Ombor qabuli').length,
        'Qabul satrlari'
      ],
      [
        'Tuzatishlar',
        corrections.length,
        'O‘zgargan maydonlar alohida jadvalda'
      ],
      [
        'Qutiga yozildi, kg',
        source.data.containsKey('waste_bins')
            ? total(bins, 'recorded_kg')
            : null,
        'Rulon chiqindisiga qo‘shilmaydi'
      ],
      for (final entry in used.entries)
        [
          'Sof sarf, ${entry.key}',
          _round(entry.value.fold<num>(0, (n, r) => n + _used(r)!)),
          'Sarf minus bekor qilingan sarf'
        ],
      if (!source.data.containsKey('sessions'))
        ['Cheklov', null, 'Server qo‘shimcha jadvallarni yubormadi']
    ])
  ];
}
