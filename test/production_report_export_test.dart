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
      'all orders, physical final output, split shifts, and ten rectangular tables',
      () {
    final tables = reportTables(sample(), period, 'All');
    expect(tables.length, 10);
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
        zip.files.where((f) => f.name.startsWith('xl/worksheets/')).length, 10);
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
  test('CSV protects formulas and scopes all ten sections per selected worker',
      () async {
    final selected = ReportCondition()..workers.addAll({'1': 'A', '2': 'B'});
    final result =
        await ReportExport(sample(conditions: [selected]), 'CSV', period, 'All')
            .create();
    final general = ZipDecoder().decodeBytes(result.first.bytes);
    expect(general.files.length, 10);
    expect(utf8.decode(general.files[1].content), contains("'=unsafe"));
    expect(utf8.decode(general.files[6].content), isNot(contains('ID-r3')));
    expect(ZipDecoder().decodeBytes(result.last.bytes).files.length, 20);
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
