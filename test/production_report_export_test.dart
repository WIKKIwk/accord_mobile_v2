import 'dart:convert';

import 'package:accord_mobile_v2/src/features/management/logic/report_condition.dart';
import 'package:accord_mobile_v2/src/features/management/logic/report_data.dart';
import 'package:accord_mobile_v2/src/features/management/logic/report_export.dart';
import 'package:accord_mobile_v2/src/features/management/logic/report_tables.dart';
import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xml/xml.dart';

const period = '2026-10-13';
const date = '2026-10-13T06:00:00Z';

RecordRow fixture() => {
      'author': 'Admin',
      'generated': date,
      'orders': [
        {
          'oid': 'o',
          'number': '123',
          'product': '=unsafe',
          'kg': '50',
          'stages': [
            {
              'node': 'n',
              'machine': 'a',
              'final': false,
              'next': ['p']
            },
            {'node': 'p', 'machine': 'b', 'final': true}
          ]
        },
        {
          'oid': 'other',
          'number': 'OTHER',
          'stages': [
            {'node': 'z', 'machine': 'b', 'final': true}
          ]
        }
      ],
      'states': [
        {'oid': 'o', 'node': 'n', 'machine': 'a', 'state': 'completed'}
      ],
      'batches': [
        for (final (id, w, m, qty) in [
          ('r1', '1', 'a', 20),
          ('r2', '2', 'a', 30),
          ('r3', '3', 'b', 42)
        ])
          {
            'oid': m == 'a' ? 'o' : 'other',
            'session': 's',
            'batch': id,
            'worker': w,
            'person': 'Operator $w',
            'role': 'aparatchi',
            'machine': m,
            'node': m == 'a' ? 'n' : 'z',
            'finished': date,
            'meters': qty,
            'net': qty / 2,
            'waste': 1,
            'unit': 'kg',
            'qr': 'ID-$id'
          }
      ],
      'events': [
        {
          'oid': 'o',
          'worker': '1',
          'person': 'Operator 1',
          'role': 'aparatchi',
          'machine': 'a',
          'node': 'n',
          'state': 'in_progress',
          'since': '2026-10-12T18:00:00Z',
          'until': '2026-10-12T20:00:00Z'
        },
      ],
      'history': [
        {
          'oid': 'o',
          'batch': 'r2',
          'worker': '2',
          'producer': 'Operator 2',
          'kind': 'Tuzatish',
          'old_value': 'old'
        }
      ],
      'materials': [
        {'oid': 'o', 'worker': '1', 'machine': 'a', 'kind': 'usage_started'}
      ],
      'paint': [
        {'oid': 'o', 'worker': '1', 'machine': 'a', 'status': 'OK'}
      ],
      'plates': [
        {'oid': 'o', 'worker': '1', 'machine': 'a', 'code': 'PLATE'}
      ],
    };
ReportData sample(
        {List<ReportCondition> conditions = const [],
        Set<String> selected = const {}}) =>
    ReportData(fixture(), conditions, [], selected);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
      'all orders, physical final output, split shifts, and rectangular tables',
      () {
    final tables = reportTables(sample(), period, 'All');
    expect(tables.length, 18);
    for (final t in tables) {
      for (final row in t.body) {
        expect(row.length, t.columns.length, reason: t.title);
      }
    }
    expect(
        tables.first.body
            .firstWhere((r) => r.first == 'Tayyor mahsulot, kg')[1],
        21);
    expect(tables[3].body.where((r) => r[1] == 'Operator 1').map((r) => r[9]),
        [1, 1]);
    expect(tables[6].body.length, 3);
  });
  test('AND stage filters and actual producer restrict a single workbook',
      () async {
    final c = ReportCondition()
      ..workers['1'] = 'Operator 1'
      ..machines['a'] = 'A'
      ..statuses.add(ReportStatus.completed);
    final next = ReportCondition()
      ..machines['b'] = 'B'
      ..statuses.add(ReportStatus.pending);
    final data = sample(conditions: [c, next]);
    expect(data.orders.keys, ['o']);
    final result =
        await ReportExport(data, 'Excel', period, 'Filtered').create();
    expect(result.single.filename, endsWith('.xlsx'));
    final zip = ZipDecoder().decodeBytes(result.single.bytes);
    for (final file in zip.files) {
      final content = utf8.decode(file.content);
      XmlDocument.parse(content);
      expect(content, isNot(contains('Operator 2')));
      expect(content, isNot(contains('OTHER')));
    }
    expect(utf8.decode(zip.findFile('xl/worksheets/sheet7.xml')!.content),
        contains('ID-r1'));
    expect(
        zip.files.where((f) => f.name.startsWith('xl/worksheets/')).length, 18);
    next.statuses
      ..clear()
      ..add(ReportStatus.completed);
    expect(sample(conditions: [c, next]).empty, isTrue);
  });
  test('two workers on one session get distinct ZIP entries, same name is safe',
      () async {
    final raw = fixture();
    for (final b in rows(raw, 'batches')) {
      b['person'] = 'A/B';
    }
    final result = await compute((ReportExport export) => export.create(),
        ReportExport(ReportData(raw, [], [], {'o'}), 'Excel', period, 'All'));
    expect(result.length, 2);
    final files = ZipDecoder().decodeBytes(result.last.bytes).files;
    expect(files.length, 2);
    for (final (i, f) in files.indexed) {
      expect(f.name, isNot(contains('/')));
      final workbook = ZipDecoder().decodeBytes(f.content);
      final content =
          utf8.decode(workbook.findFile('xl/worksheets/sheet7.xml')!.content);
      expect(content, contains('ID-r${i + 1}'));
      expect(content, isNot(contains('ID-r${2 - i}')));
    }
  });
  test('CSV protects formulas and scopes all sections per selected worker',
      () async {
    final selected = ReportCondition()..workers.addAll({'1': 'A', '2': 'B'});
    final result =
        await ReportExport(sample(conditions: [selected]), 'CSV', period, 'All')
            .create();
    final general = ZipDecoder().decodeBytes(result.first.bytes);
    expect(general.files.length, 18);
    expect(utf8.decode(general.files[1].content), contains("'=unsafe"));
    expect(utf8.decode(general.files[6].content), isNot(contains('ID-r3')));
    expect(ZipDecoder().decodeBytes(result.last.bytes).files.length, 36);
    expect(
        await ReportExport(sample(selected: {'missing'}), 'CSV', period, '')
            .create(),
        isEmpty);
  });
  test('ambiguous historic machine cannot claim final output or missing weight',
      () {
    final raw = jsonDecode(jsonEncode(fixture())) as RecordRow;
    final first = rows(raw, 'batches').first;
    first.remove('node');
    first['net'] = null;
    rows(raw, 'orders').first['stages'] = [
      {'node': 'a1', 'machine': 'a', 'final': false},
      {'node': 'a2', 'machine': 'a', 'final': true}
    ];
    final tables = reportTables(ReportData(raw, [], [], {'o'}), period, 'All');
    expect(
        tables.first.body.firstWhere((r) => r.first == 'Ishlov, netto kg')[1],
        isNull);
    expect(
        tables.first.body
            .firstWhere((r) => r.first == 'Tayyor mahsulot, kg')[1],
        0);
  });
  test('daily analysis reconciles inputs, moves, waste and operator time',
      () async {
    final raw = fixture();
    final first = rows(raw, 'batches').first;
    first['inputs'] = [
      {'input_batch_id': 'a'},
      {'input_batch_id': 'b'}
    ];
    first['item'] = '2026-10-13';
    final e = rows(raw, 'events').single;
    raw['events'] = [
      e,
      for (final action in ['detach_roll', 'pause'])
        {
          ...e,
          'action': action,
          'state': 'paused',
          'since': '2026-10-13T06:00:00Z',
          'until': '2026-10-13T06:01:00Z'
        }
    ];
    final base = <String, dynamic>{
      'worker': '1',
      'oid': 'o',
      'machine': 'a',
      'node': 'n',
      'batch': 'r1'
    };
    raw['sessions'] = [
      {...base, 'session': 's'}
    ];
    raw['scans'] = [
      {...base, 'claim_id': 'C'}
    ];
    raw['pallets'] = [
      for (final kind in ['Joylandi', 'Olindi']) {...base, 'kind': kind}
    ];
    raw['waste_bins'] = [
      {...base, 'reported_kg': 3, 'recorded_kg': 2.75}
    ];
    raw['history'] = [
      {
        ...base,
        'kind': 'Tuzatish',
        'old_value': '{"finished_goods_kg":12}',
        'new_value': '{"finished_goods_kg":10}'
      }
    ];
    final data = ReportData(
        raw, [ReportCondition()..workers['1'] = 'Operator 1'], [], {});
    final tables = reportTables(data, period, '', worker: '1');
    for (final t in tables) {
      for (final row in t.body) {
        expect(row.length, t.columns.length, reason: t.title);
      }
    }
    ReportTable find(String title) =>
        tables.singleWhere((t) => t.title == title);
    final daily = find('Kunlik tahlil');
    final record = Map.fromIterables(
        daily.columns, daily.body.singleWhere((r) => r[0] == period));
    expect(record['Netto, kg'], 10);
    expect(record['Tayyor, kg'], isNull);
    expect(record['Faol, soniya'], 3600);
    expect(record['Netto kg/soat'], 10);
    expect(record['Qo‘lda pauza, soni'], 1);
    expect(record['Rulon ajratish, soni'], 1);
    expect(record['Pauza, soniya'], 60);
    expect(record['Ajratilgandan keyin, soniya'], 60);
    expect(find('Rulon manbalari').body.map((r) => r[2]), ['a', 'b']);
    expect(find('Paddon harakati').body.length, 2);
    expect(find('Tuzatishlar').body.single[6], -2);
    expect(find('Chiqindi qutisi').body.single[6], 2.75);
    expect(find('Rulonlar').body.length, 1);
    final file =
        (await ReportExport(data, 'Excel', period, '').create()).single;
    final zip = ZipDecoder().decodeBytes(file.bytes);
    final xml = utf8.decode(zip.findFile('xl/worksheets/sheet11.xml')!.content);
    expect(xml, contains('r="AA2"'));
    expect(xml, contains('r="A3" s="4"><v>'));
    expect(xml, contains('autoFilter ref="A2:AJ4"'));
    final rolls =
        utf8.decode(zip.findFile('xl/worksheets/sheet7.xml')!.content);
    expect(rolls, contains('r="G3" s="6"><v>'));
    expect(rolls, contains('>2026-10-13</t>'));
  });
  test(
      'supply-only operators get files, reversals offset consumption, custody is separate',
      () async {
    final raw = fixture();
    raw['materials'] = [
      for (final (kind, delta) in [
        ('consumption_posted', -15),
        ('consumption_reversed', 4),
        ('order_reserved', -20)
      ])
        {
          'oid': 'o',
          'worker': '4',
          'producer': 'Operator 4',
          'kind': kind,
          'owner': 'Supplier',
          'delta': delta,
          'unit': 'kg'
        },
      {
        'oid': 'o',
        'worker': null,
        'person': 'Supplier',
        'kind': 'receipt_posted',
        'delta': 90,
        'unit': 'kg'
      }
    ];
    raw['paint'] = [
      {'oid': 'o', 'worker': '5', 'person': 'Paint', 'role': 'aparatchi'}
    ];
    final all = ReportData(raw, [], [], {'o'});
    expect(all.workers.keys, unorderedEquals(['1', '2', '4', '5']));
    final data = ReportData(
        raw, [ReportCondition()..workers['4'] = 'Operator 4'], [], {});
    final tables = reportTables(data, period, '', worker: '4');
    expect(tables[1].body.single.first, '123');
    expect(tables[6].body, isEmpty);
    expect(tables[7].body.length, 3);
    expect(tables.last.body.singleWhere((r) => r[0] == 'Sof sarf, kg')[1], 11);
    final file = (await ReportExport(data, 'CSV', period, '').create()).single;
    final csv =
        utf8.decode(ZipDecoder().decodeBytes(file.bytes).files[7].content);
    expect(csv, isNot(contains('—')));
    expect(csv, isNot(contains('receipt_posted')));
  });
  test(
      'known totals survive missing net without counting unmeasured rolls as zero',
      () {
    final raw = jsonDecode(jsonEncode(fixture())) as RecordRow;
    final second = rows(raw, 'batches')[1];
    second['net'] = null;
    second['worker'] = '1';
    final tables = reportTables(ReportData(raw, [], [], {'o'}), period, '');
    final t = tables[10];
    final r =
        Map.fromIterables(t.columns, t.body.singleWhere((r) => r[0] == period));
    expect(r['Netto, kg'], isNull);
    expect(r['Ma’lum netto, kg'], 10);
    expect(r['Netto yo‘q, dona'], 1);
    expect(r['Netto kg/soat'], isNull);
  });
  test('single worker PDF renders from bundled fonts with all sections',
      () async {
    final assets = <Uint8List>[];
    for (final path in [
      'assets/fonts/google_sans/GoogleSans-Regular.ttf',
      'assets/fonts/google_sans/GoogleSans-Bold.ttf',
      'assets/fonts/noto_naskh_arabic/NotoNaskhArabic.ttf',
      'assets/branding/accord_pdf_wordmark.png'
    ]) {
      final x = await rootBundle.load(path);
      assets.add(x.buffer.asUint8List(x.offsetInBytes, x.lengthInBytes));
    }
    final data =
        sample(conditions: [ReportCondition()..workers['1'] = 'Operator 1']);
    final result =
        await ReportExport(data, 'PDF', period, 'Selected', assets: assets)
            .create();
    expect(result.single.filename, endsWith('.pdf'));
    expect(ascii.decode(result.single.bytes.take(5).toList()), '%PDF-');
  });
}
