import 'dart:convert';

import 'report_data.dart';

part 'report_analytics.dart';

class ReportTable {
  ReportTable(this.title, String labels, this.body)
      : columns = labels.split('|');
  final String title;
  final List<String> columns;
  final List<List<Object?>> body;
}

String localTime(dynamic raw) {
  if (raw == null) return '';
  final t =
      DateTime.parse(raw.toString()).toUtc().add(const Duration(hours: 5));
  return t.toIso8601String().substring(0, 19).replaceFirst('T', ' ');
}

String _day(dynamic raw) => localTime(raw).split(' ').first;
num? _number(dynamic v) => num.tryParse('$v');
num? _round(num? n) => n == null ? null : (n * 1000000).round() / 1000000;
num? total(Iterable<RecordRow> list, String field) {
  num n = 0;
  for (final r in list) {
    final v = _number(r[field]);
    if (v == null) return null;
    n += v;
  }
  return _round(n);
}

String _waste(Iterable<RecordRow> list) {
  final sums = <String, num>{};
  for (final r in list) {
    final n = _number(r['waste']);
    if (n == null) continue;
    final unit = value(r, 'unit');
    sums[unit] = (sums[unit] ?? 0) + n;
  }
  return sums.entries
      .map((e) => '${_round(e.value)} ${e.key}'.trim())
      .join(', ');
}

String _label(dynamic state) =>
    const {
      'pending': 'Boshlanmagan',
      'not_started': 'Boshlanmagan',
      'running': 'Ishlayapti',
      'in_progress': 'Ishlayapti',
      'paused': 'Pauza',
      'frozen': 'Muzlatilgan',
      'completed': 'Tugallangan',
      'ready': 'Tayyor',
      'waiting': 'Kutmoqda',
      'in_use': 'Ishlatilmoqda',
      'processed': 'Ishlangan',
      'partially_completed': 'Qisman tugallangan',
      'waiting_next_stage': 'Keyingi bosqichni kutmoqda',
      'print_preflight': 'Bosmaga tayyorlash',
      'cancelled': 'Bekor qilingan',
      'released': 'Ochilgan',
      'aparatchi': 'Aparatchi',
      'rezka_master': 'Rezka ustasi',
      'start': 'Boshlash',
      'complete': 'Tugatish',
      'resume': 'Davom ettirish',
      'pause': 'Pauza',
      'freeze': 'Muzlatish',
      'roll_complete': 'Rulon tugadi',
      'detach_roll': 'Rulon ajratildi',
      'merge': 'Birlashtirish',
      'consumption_posted': 'Sarf',
      'consumption_reversed': 'Sarf bekor qilindi',
      'order_reserved': 'Band qilindi',
      'usage_started': 'Ishlatish boshlandi',
      'order_unreserved': 'Banddan olindi',
      'delivery_received': 'Qabul qilindi',
      'receipt_posted': 'Kirim'
    }[state] ??
    state?.toString() ??
    '';

class _Stats {
  final output = <RecordRow>[];
  final people = <String>{}, orders = <String>{};
  int active = 0,
      paused = 0,
      frozen = 0,
      pauses = 0,
      detached = 0,
      detachSeconds = 0;
  String person = '', role = '';
  void add(RecordRow r) {
    orders.add(value(r, 'oid'));
    if (value(r, 'worker').isNotEmpty) people.add(value(r, 'worker'));
    person = value(r, 'person');
    role = _label(r['role']);
  }

  void interval(RecordRow r, int seconds, bool first) {
    add(r);
    switch (r['state']) {
      case 'in_progress':
        active += seconds;
      case 'paused':
        final count = first && r['carried'] != true;
        if (r['action'] == 'detach_roll') {
          detachSeconds += seconds;
          if (count) detached++;
        } else {
          paused += seconds;
          if (count && r['action'] == 'pause') pauses++;
        }
      case 'frozen':
        frozen += seconds;
    }
  }

  List<Object?> metrics() => [
        output.length,
        total(output, 'meters'),
        total(output, 'net'),
        _waste(output),
        _round(active / 3600),
        pauses,
        _round(paused / 60),
        _round(frozen / 60),
        active == 0 || total(output, 'meters') == null
            ? null
            : _round(total(output, 'meters')! * 3600 / active),
        detached,
        _round(detachSeconds / 60)
      ];
}

const _metrics =
    'Rulon|Metr|Netto, kg|Chiqindi|Ish, buyurtma-soat|Qo‘lda pauza, soni|Pauza, min|Muzlatilgan, min|Metr/soat|Rulon ajratish, soni|Ajratilgandan keyin, min';

List<ReportTable> reportTables(ReportData source, String period, String filters,
    {String? worker}) {
  List<RecordRow> get(String key) => source.scoped(key, worker).toList();
  final batches = get('batches'),
      events = get('events'),
      materials = get('materials'),
      paint = get('paint'),
      leftovers = get('leftovers'),
      history = get('history'),
      plates = get('plates'),
      sessions = get('sessions'),
      pallets = get('pallets'),
      bins = get('waste_bins'),
      scans = get('scans');
  final personal = worker != null || source.requested.isNotEmpty;
  final relevant = {
    for (final list in [
      batches,
      events,
      materials,
      paint,
      leftovers,
      history,
      plates,
      sessions,
      pallets,
      bins,
      scans
    ])
      for (final r in list) r['oid']
  };
  final orders = {
    for (final e in source.orders.entries)
      if (!personal || relevant.contains(e.key)) e.key: e.value
  };
  String no(RecordRow r) => value(orders[r['oid']] ?? r, 'number');
  String machine(RecordRow r) => source.machine(r['machine']);
  final perWorker = <(String, String, String, String, String), _Stats>{};
  final perMachine = <String, _Stats>{};
  final byOrder = <String, List<RecordRow>>{};
  final finals = <String, List<RecordRow>>{};
  final scopedStages = <StageKey>{
    for (final list in [
      sessions,
      pallets,
      bins,
      scans,
      history,
      plates,
      materials,
      paint,
      leftovers
    ])
      for (final r in list) stageKey(r)
  };
  _Stats apparatus(RecordRow r) =>
      perMachine.putIfAbsent(value(r, 'machine'), _Stats.new);
  _Stats employee(RecordRow r, String day) => perWorker.putIfAbsent((
        day,
        value(r, 'worker'),
        value(r, 'oid'),
        value(r, 'machine'),
        value(r, 'node')
      ), _Stats.new);
  for (final b in batches) {
    final id = value(b, 'oid');
    (byOrder[id] ??= []).add(b);
    scopedStages.add(stageKey(b));
    if (source.stages[stageKey(b)]?['final'] == true) {
      (finals[id] ??= []).add(b);
    }
    apparatus(b)
      ..add(b)
      ..output.add(b);
    employee(b, _day(b['finished']))
      ..add(b)
      ..output.add(b);
  }
  for (final e in events) {
    scopedStages.add(stageKey(e));
    var start =
        DateTime.parse(e['since']).toUtc().add(const Duration(hours: 5));
    final end =
        DateTime.parse(e['until']).toUtc().add(const Duration(hours: 5));
    if (!const {'in_progress', 'paused', 'frozen'}.contains(e['state'])) {
      continue;
    }
    apparatus(e).interval(source.isOperator(e) ? e : {...e, 'worker': null},
        end.difference(start).inSeconds, true);
    if (!source.isOperator(e)) continue;
    var first = true;
    do {
      final midnight = DateTime.utc(start.year, start.month, start.day + 1);
      final stop = midnight.isBefore(end) ? midnight : end;
      employee(e, start.toIso8601String().split('T').first)
          .interval(e, stop.difference(start).inSeconds, first);
      start = stop;
      first = false;
    } while (start.isBefore(end));
  }
  final finished = finals.values.expand((v) => v);
  final target = worker == null ? 'Umumiy' : source.workers[worker]!;
  final planTotal = total(orders.values, 'kg');
  final ready = total(finished, 'net');
  final summary = ReportTable('Umumiy hisobot', 'Ko‘rsatkich|Qiymat|Izoh', [
    ['Hisobot', target, 'ACCORD  /  Ishlab chiqarish'],
    ['Davr', period, 'Toshkent vaqti (UTC+5)'],
    ['Tayyorladi', source.data['author'], localTime(source.data['generated'])],
    ['Filtr', filters, 'Bosqich holati davr oxiriga'],
    ['Buyurtmalar', orders.length, 'Davrga mos'],
    [
      'Ishchilar',
      worker == null ? source.workers.length : 1,
      'Ijrochi bo‘yicha'
    ],
    ['Apparatlar', perMachine.length, 'Faoliyat qayd etilgan'],
    ['Rulonlar', batches.length, 'Barcha tanlangan bosqichlar'],
    ['Ishlov, metr', total(batches, 'meters'), 'Bosqichlar yig‘indisi'],
    ['Ishlov, netto kg', total(batches, 'net'), 'Bosqichlar yig‘indisi'],
    ['Tayyor mahsulot, metr', total(finished, 'meters'), 'Oxirgi bosqich'],
    ['Tayyor mahsulot, kg', ready, 'Oxirgi bosqich'],
    ['Reja, kg', planTotal, 'Buyurtmalar bo‘yicha'],
    [
      'Bajarilish, %',
      planTotal == null || planTotal <= 0 || ready == null
          ? null
          : _round(100 * ready / planTotal),
      'Davrda tayyorlangan / buyurtmalar rejasi'
    ],
    ['Chiqindi', _waste(batches), 'Rulonlarga yozilgan'],
    [
      'O‘lchov yetishmaydi',
      batches.where((b) => b['net'] == null || b['meters'] == null).length,
      'Shu ko‘rsatkich jami hisoblanmaydi'
    ],
    [
      'Vaqt',
      'Navbat tarixi',
      'Buyurtma va bosqichlar bo‘yicha faol vaqt yig‘indisi. Parallel ishlar alohida hisoblanadi.'
    ],
    [
      'Belgilar',
      'Bo‘sh yoki —',
      'Ma’lumot mavjud emas. Nol o‘lchangan qiymat bo‘lishi mumkin.'
    ],
    [
      'Ishchi va vaqt',
      'Holatni boshlagan ijrochi',
      'Rulon uni ishlab chiqargan ishchiga yoziladi. Holat vaqti tabel emas.'
    ],
    [
      'Tahlil',
      'Kunlik tahlil',
      'Sana, ishchi, buyurtma, apparat va bosqich bo‘yicha. Rulon tugagan kuni hisoblanadi.'
    ],
    [
      'Manbalar',
      'Rulon manbalari',
      'Bir rulonga bir nechta manba bog‘lanishi mumkin. Miqdorlarni faqat Rulonlar jadvalidan jamlang.'
    ],
    [
      'Chiqindi',
      'Alohida manbalar',
      'Rulon, qoldiq hisoboti va chiqindi qutisi miqdorlarini o‘zaro qo‘shmang.'
    ],
    [
      'Nazorat',
      'Ma’lumot sifati',
      'To‘liqlik va moslik tekshiruvlari oxirgi jadvalda.'
    ],
    for (final e in perMachine.entries)
      ['Ishlov, metr', total(e.value.output, 'meters'), source.machine(e.key)]
  ]);
  final orderTable = ReportTable(
      'Buyurtmalar',
      'Buyurtma|Mijoz|Mahsulot|Artikul|Yaratilgan|Joriy holat|Reja, kg|Eni, mm|Reja, rulon|Ishlov, m|Ishlov, kg|Davrda tayyor, kg|Davr/reja, %|Reja − davr, kg|ID|Kod|Joriy sikl|Joriy oqim|Ombor holati|Ishlab chiqarildi|Yopildi|Natija',
      [
        for (final o in orders.values)
          (() {
            final id = o['oid'], plan = _number(o['kg']);
            final done = total(finals[id] ?? [], 'net');
            return <Object?>[
              no(o),
              o['customer'],
              o['product'],
              o['item'],
              localTime(o['created']),
              _label(o['status']),
              plan,
              o['width'],
              o['rolls'],
              total(byOrder[id] ?? [], 'meters'),
              total(byOrder[id] ?? [], 'net'),
              done,
              plan == null || plan <= 0 || done == null
                  ? null
                  : _round(100 * done / plan),
              plan == null || done == null ? null : _round(plan - done),
              id,
              o['code'],
              o['lifecycle'],
              o['flow_status'],
              o['stock_status'],
              localTime(o['completed']),
              localTime(o['closed_at']),
              o['completion_outcome']
            ];
          })()
      ]);
  final products = <String, List<RecordRow>>{};
  for (final p in rows(source.data, 'products')) {
    (products[value(p, 'oid')] ??= []).add(p);
  }
  final tech = ReportTable(
      'Texnik parametrlar',
      'Buyurtma|Artikul|Mahsulot|Material|Qatlam va mikron|Rang|Bosma|Val, mm|Kadr|Kadr, mm|Chet, mm|Chiqindi, %|Standart tomon|Izoh|Buyurtma ID',
      [
        for (final o in orders.values)
          for (final p in products[o['oid']] ?? [o])
            [
              no(o),
              p['item'],
              p['product'],
              p['material'],
              rows(p, 'layers')
                  .map((l) => '${l['material']} · ${l['micron']} µm')
                  .join(' / '),
              p['color'],
              o['method'],
              _number(o['cylinder']),
              _number(o['frames']),
              o['frame_size'],
              _number(o['allowance']),
              _number(o['waste_percent']),
              o['side'],
              p['note'],
              o['oid']
            ]
      ]);
  final workers = ReportTable(
      'Ishchilar',
      'Sana|Ishchi|Lavozim|Buyurtma|Apparat|$_metrics|Bosqich ID|Ishchi ID|Buyurtma ID|Apparat ID',
      [
        for (final e in perWorker.entries)
          [
            e.key.$1,
            e.value.person,
            e.value.role,
            orders[e.key.$3]?['number'],
            source.machine(e.key.$4),
            ...e.value.metrics(),
            e.key.$5,
            e.key.$2,
            e.key.$3,
            e.key.$4
          ]
      ]);
  final machines = ReportTable('Apparatlar',
      'Apparat|Jarayon|Buyurtmalar|Ishchilar|$_metrics|Apparat ID', [
    for (final e in perMachine.entries)
      [
        source.machine(e.key),
        source.families[e.key],
        e.value.orders.length,
        e.value.people.length,
        ...e.value.metrics(),
        e.key
      ]
  ]);
  final stages = source.stages.entries
      .where((e) =>
          orders.containsKey(e.key.$1) &&
          (!personal || scopedStages.contains(e.key)))
      .toList();
  final routeNames = <(String, String), String>{
    for (final e in source.stages.entries)
      (e.key.$1, e.key.$3): machine(e.value)
  };
  final firstAction = <(String, String), DateTime>{};
  for (final r in rows(source.data, 'events')) {
    if (r['state'] != 'in_progress' || r['since'] == null) continue;
    final key = (value(r, 'oid'), value(r, 'node'));
    final at = DateTime.parse(r['since']);
    if (firstAction[key] == null || at.isBefore(firstAction[key]!)) {
      firstAction[key] = at;
    }
  }
  String neighbors(RecordRow r, String field) => (r[field] as List? ?? [])
      .map((n) => routeNames[(r['oid'], n)] ?? n)
      .join(', ');
  num? waiting(RecordRow r) {
    if (r['state'] != 'completed' ||
        r['at_time'] == null ||
        r['next'] is! List ||
        (r['next'] as List).isEmpty) {
      return null;
    }
    final at = DateTime.parse(r['at_time']);
    final next = [
      for (final n in r['next'])
        if (firstAction[(r['oid'], n)] != null) firstAction[(r['oid'], n)]!
    ]..sort();
    if (next.isEmpty || next.first.isBefore(at)) return null;
    return _round(next.first.difference(at).inSeconds / 60);
  }

  final route = ReportTable(
      'Jarayonlar',
      'Buyurtma|Apparat|Bosqich ID|Holat|Oldingi apparat|Keyingi apparat|Kutish, min|Amal|Ishchi|Boshlanish|Tugash|Daqiqa|Izoh|Buyurtma ID|Apparat ID|Ijrochi ID|Rol|Hodisa ID|Avvalgi holat|Amal kodi|Asl vaqt',
      [
        for (final s in stages)
          [
            no(s.value),
            machine(s.value),
            s.key.$3,
            _label(s.value['state'] ?? 'pending'),
            neighbors(s.value, 'previous'),
            neighbors(s.value, 'next'),
            waiting(s.value),
            'Marshrut',
            null,
            localTime(s.value['at_time']),
            null,
            null,
            null,
            s.key.$1,
            s.key.$2,
            ...List.filled(6, null)
          ],
        for (final e in events)
          [
            no(e),
            machine(e),
            e['node'],
            _label(e['state']),
            null,
            null,
            null,
            e['carried'] == true ? 'Davrdan oldin' : _label(e['action']),
            e['person'],
            localTime(e['since']),
            localTime(e['until']),
            _round(DateTime.parse(e['until'])
                    .difference(DateTime.parse(e['since']))
                    .inSeconds /
                60),
            e['note'],
            e['oid'],
            e['machine'],
            e['worker'],
            e['role'],
            e['event_id'],
            e['from_state'],
            e['action'],
            localTime(e['at_time'])
          ]
      ]);
  final rolls = ReportTable(
      'Rulonlar',
      'Buyurtma|Apparat|Ishchi|Rulon ID|Artikul|Boshlanish|Tugash|Metr|Brutto, kg|Bobina, kg|Netto, kg|Diametr|Kadr|Qolip|Holat|Joylashuv|Joriy apparat|Keyingi apparat|Manba rulon|Sessiya|QR|Izoh|Buyurtma ID|Apparat ID|Bosqich ID|Ishchi ID|Rol|Mahsulot|Amal|Rulon holati|Versiya|Bobina nettoga kiradi|Vaqt manbasi|Yakuniy bosqich|Kirishlar soni|Chiqindi|Birlik',
      [
        for (final b in batches)
          [
            no(b),
            machine(b),
            b['person'],
            b['batch'],
            b['item'],
            localTime(b['started']),
            localTime(b['finished']),
            b['meters'],
            b['gross'],
            b['tare'],
            b['net'],
            b['diameter'],
            b['frames'],
            b['plate'],
            _label(b['wip']),
            b['location'],
            source.machine(b['current_machine']),
            source.machine(b['destination']),
            b['parent'],
            b['session'],
            b['qr'],
            b['note'],
            b['oid'],
            b['machine'],
            b['node'],
            b['worker'],
            b['role'],
            b['item_name'],
            b['action'],
            b['status'],
            b['revision'],
            _flag(b['with_tare']),
            b['timing'],
            _flag(source.stages[stageKey(b)]?['final']),
            rows(b, 'inputs').length,
            b['waste'],
            b['unit']
          ]
      ]);
  final supply = ReportTable(
      'Xomashyo va sarf',
      'Buyurtma|Apparat|Ijrochi|Vaqt|Amal|Ombor|Artikul|Nomi|Shtrixkod|O‘zgarish|Birlik|Holat|Aralashma|Qoldiq|Spirt|Qoldiq spirt|Sof sarf spirt|Bo‘yoq|Qoldiq bo‘yoq|Sof sarf bo‘yoq|Qolip|Metr|Rulon|Egasi|Buyurtma ID|Apparat ID|Ishchi ID|Hodisa ID|Amal kodi|Avvalgi holat|Manba|Manba ID|Sof sarf|Sana|Ijrochi roli|Egasi roli|Ishchi',
      [
        for (final r in materials)
          [
            no(r),
            machine(r),
            r['person'],
            localTime(r['at_time']),
            _label(r['kind']),
            r['warehouse'],
            r['item'],
            r['name'],
            r['barcode'],
            r['delta'],
            r['unit'],
            r['status'],
            ...List.filled(11, null),
            r['owner'],
            r['oid'],
            r['machine'],
            r['worker'],
            r['event_id'],
            r['kind'],
            r['previous'],
            r['source_type'],
            r['source_id'],
            _used(r),
            _day(r['at_time']),
            r['role'],
            r['owner_role'],
            r['producer']
          ],
        for (final r in paint)
          [
            no(r),
            machine(r),
            r['person'],
            localTime(r['at_time']),
            'Bo‘yoq, kg',
            ...List.filled(6, null),
            r['status'],
            r['rasxot_mix_total'],
            r['astatka_mix_total'],
            r['rasxot_alcohol'],
            r['astatka_alcohol'],
            r['final_used_alcohol'],
            r['rasxot_pure_paint'],
            r['astatka_pure_paint'],
            r['final_used_paint'],
            null,
            null,
            null,
            null,
            r['oid'],
            r['machine'],
            r['worker'],
            r['id'],
            'paint',
            ...List.filled(4, null),
            _day(r['at_time']),
            r['role'],
            null,
            r['person']
          ],
        for (final r in plates)
          [
            no(r),
            machine(r),
            r['person'],
            localTime(r['at_time']),
            'Qolip',
            ...List.filled(15, null),
            r['code'],
            r['meters'],
            r['batch'],
            null,
            r['oid'],
            r['machine'],
            r['worker'],
            r['cycle_id'],
            'plate',
            ...List.filled(4, null),
            _day(r['at_time']),
            null,
            null,
            r['person']
          ]
      ]);
  final waste = ReportTable(
      'Chiqindi va qoldiqlar',
      'Buyurtma|Apparat|Ishchi|Vaqt|Manba|Bosma|Laminatsiya|Chet|Jami|Birlik|Bosma qoldiq, rulon|Plyonka, rulon|Bo‘yoq, kg|Nuqson|Izoh|Buyurtma ID|Apparat ID|Ishchi ID|Hisobot ID|Boshlanish',
      [
        for (final r in [...batches, ...leftovers])
          if (r['kind'] != null ||
              [
                'waste',
                'printing',
                'laminate',
                'edge',
                'ink',
                'film_left',
                'printed_left'
              ].any((k) => (_number(r[k]) ?? 0) != 0) ||
              value(r, 'issues').isNotEmpty)
            [
              no(r),
              machine(r),
              r['person'],
              localTime(r['finished'] ?? r['at_time']),
              r['batch'] ?? r['kind'],
              r['printing'],
              r['laminate'],
              r['edge'],
              r['waste'],
              r['unit'],
              r['printed_left'],
              r['film_left'],
              r['ink'],
              r['issues'],
              r['note'],
              r['oid'],
              r['machine'],
              r['worker'],
              r['report_id'],
              localTime(r['started'])
            ]
      ]);
  final audit = ReportTable(
      'Ombor va tarix',
      'Buyurtma|Vaqt|Amal|Apparat|Ishchi|Rulon|Paddon|Ombor|Artikul|Miqdor|Birlik|Mas’ul|Avval|Keyin|Sabab|Buyurtma ID|Apparat ID|Bosqich ID|Ishchi ID|Hodisa ID|Zaxira ID',
      [
        for (final h in history)
          [
            no(h),
            localTime(h['at_time']),
            h['kind'],
            machine(h),
            h['producer'],
            h['batch'],
            h['pallet'],
            h['warehouse'],
            h['item'],
            h['qty'],
            h['unit'],
            h['person'],
            h['old_value'],
            h['new_value'],
            h['reason'],
            h['oid'],
            h['machine'],
            h['node'],
            h['worker'],
            h['event_id'],
            h['stock_id']
          ]
      ]);
  return [
    summary,
    orderTable,
    tech,
    workers,
    machines,
    route,
    rolls,
    supply,
    waste,
    audit,
    ..._analytics(source, perWorker, batches, sessions, pallets, bins, scans,
        history, materials, events)
  ];
}
