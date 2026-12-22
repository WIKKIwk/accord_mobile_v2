import 'dart:async';
import 'dart:convert';
import 'package:accord_mobile_v2/src/app/app_router.dart';
import 'package:accord_mobile_v2/src/core/api/mobile_api.dart';
import 'package:accord_mobile_v2/src/core/localization/app_localizations.dart';
import 'package:accord_mobile_v2/src/core/native_bluetooth_printer.dart';
import 'package:accord_mobile_v2/src/core/zebra_rps_renderer.dart';
import 'package:accord_mobile_v2/src/core/production/production_day.dart';
import 'package:accord_mobile_v2/src/core/printing/session_bluetooth_printer.dart';
import 'package:accord_mobile_v2/src/core/printing/progress_printer_option.dart';
import 'package:accord_mobile_v2/src/core/widgets/feedback/rps_qr_reprint_sheet.dart';
import 'package:accord_mobile_v2/src/core/session/state/app_session.dart';
import 'package:accord_mobile_v2/src/features/shared/logic/worker_daily_work.dart';
import 'package:accord_mobile_v2/src/features/shared/presentation/worker_daily_work_screen.dart';
import 'package:accord_mobile_v2/src/core/test_mode/test_mode_controller.dart';
import 'package:accord_mobile_v2/src/core/theme/app_theme.dart';
import 'package:accord_mobile_v2/src/core/widgets/display/grouped_info_row.dart';
import 'package:accord_mobile_v2/src/core/widgets/feedback/worker_order_detail_sheet.dart';
import 'package:accord_mobile_v2/src/core/widgets/shell/app_shell.dart';
import 'package:accord_mobile_v2/src/features/gscale/gscale_mobile_app.dart';
import 'package:accord_mobile_v2/src/features/preparation/presentation/preparation_worker_workspace.dart';
import 'package:accord_mobile_v2/src/features/aparatchi/presentation/widgets/aparatchi_dock.dart';
import 'package:accord_mobile_v2/src/features/production/presentation/widgets/production_sequence_row.dart';
import 'package:accord_mobile_v2/src/core/widgets/scanner/production_quick_scanner_panel.dart';
import 'package:accord_mobile_v2/src/core/widgets/scanner/raw_material_scan_dialog.dart';
import 'package:accord_mobile_v2/src/features/raw_material_split/models/raw_material_split_models.dart';
import 'package:accord_mobile_v2/src/features/raw_material_split/models/raw_material_split_width_plan.dart';
import 'package:accord_mobile_v2/src/features/raw_material_split/presentation/raw_material_split_screen.dart';
import 'package:accord_mobile_v2/src/features/raw_material_split/presentation/raw_material_split_result_view.dart';
import 'package:accord_mobile_v2/src/features/raw_material_split/presentation/raw_material_split_history_screen.dart';
import 'package:accord_mobile_v2/src/features/raw_material_split/presentation/raw_material_split_print.dart';
import 'package:accord_mobile_v2/src/features/raw_material_split/presentation/raw_split_cut_plan_card.dart';
import 'package:accord_mobile_v2/src/features/raw_material_split/presentation/raw_split_worker_queue.dart';
import 'package:accord_mobile_v2/src/features/raw_material_split/logic/history_labels.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _profile = SessionProfile(
    role: UserRole.homashyoRezkachi,
    displayName: 'Cutter',
    legalName: '',
    ref: 'split-1',
    phone: '',
    avatarUrl: '',
    capabilities: ['raw_material.split']);
const _preparationWorker = SessionProfile(
    role: UserRole.tayyorlovIshchisi,
    displayName: 'Tayyorlov ishchisi',
    legalName: '',
    ref: 'preparation-worker',
    phone: '',
    avatarUrl: '');
const _source = {
  'revision': '1.000000',
  'stock_id': 'parent',
  'barcode': 'parent',
  'warehouse': 'Raw W',
  'item_code': 'FILM',
  'item_name': 'Film',
  'kg': '100',
  'width_mm': '1000',
  'micron': '20'
};
final _result = <String, dynamic>{
  'id': 'split-result',
  'source': _source,
  'source_kg': '100',
  'output_kg': '98',
  'waste_kg': '2',
  'outputs': [
    {
      ..._source,
      'stock_id': 'child1',
      'barcode': 'child1',
      'kg': '39',
      'gross_kg': '40',
      'bobina_kg': '1',
      'length_m': '1000',
      'width_mm': '400'
    },
    {
      ..._source,
      'stock_id': 'child2',
      'barcode': 'child2',
      'kg': '59',
      'gross_kg': '60',
      'bobina_kg': '1',
      'length_m': '1500',
      'width_mm': '600'
    },
  ],
};
Map<String, dynamic> _payload() => {
      'request_id': newRawSplitRequestId(),
      'source_barcode': 'parent',
      'expected_revision': '1.000000',
      'expected_kg': '100',
      'expected_width_mm': '1000',
      'expected_micron': '20',
      'waste_kg': '2',
      'outputs': [
        {
          'kg': '39',
          'width_mm': '400',
          'gross_kg': '40',
          'bobina_kg': '1',
          'length_m': '1000'
        },
        {
          'kg': '59',
          'width_mm': '600',
          'gross_kg': '60',
          'bobina_kg': '1',
          'length_m': '1500'
        }
      ]
    };
http.Response _json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status,
        headers: {'content-type': 'application/json; charset=utf-8'});

Map<String, dynamic> _issueResult(Map<String, dynamic> payload) {
  final command = payload['command'] as Map;
  return {
    'id': 'raw-issue:test',
    'request_id': command['request_id'],
    'source': _source,
    'source_kg': '100.000000',
    'output_kg': '98.000000',
    'entered_waste_kg': command['waste_kg'],
    'waste_kg': '1.000000',
    'difference_kg': '1.000000',
    'kind': 'missing_weight',
    'outputs': command['outputs'],
    'note': (payload['note'] as String).trim(),
    'actor_ref': 'split-1',
    'actor_name': 'Cutter',
    'created_at': '2026-09-08T12:00:00+00:00',
  };
}

Future<void> _submitWidth(WidgetTester tester, int index, String width) async {
  await tester.enterText(
      find.widgetWithText(TextField, 'Eni (mm)').at(index), width);
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pumpAndSettle();
}

Future<void> _tapAddRoll(WidgetTester tester) async {
  await tester.ensureVisible(find.widgetWithText(FilledButton, '+ rulon'));
  await tester.tap(find.widgetWithText(FilledButton, '+ rulon'));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await TestModeController.instance.setEnabled(false);
    AppSession.instance.token = 'token';
    AppSession.instance.profile = _profile;
  });
  tearDown(() {
    AppSession.instance.token = null;
    AppSession.instance.profile = null;
  });
  test(
      'waste errors preserve measurements and distinguish zero, missing and excess',
      () {
    for (final entry in [
      ('0', 'zero_waste', '2 kg hisobga olinmagan'),
      ('00,000000', 'zero_waste', '2 kg hisobga olinmagan'),
      ('1', 'missing_weight', '1 kg hisobga olinmagan'),
      ('2.000001', 'excess_weight', 'Asl vazndan 0.000001 kg oshib ketdi'),
      ('', 'invalid_waste', 'Atxot kg ni kiriting'),
      ('bad', 'invalid_waste', 'Atxot kg ni kiriting'),
      ('-1', 'invalid_waste', 'Atxot kg ni kiriting'),
      ('1.', 'invalid_waste', 'Atxot kg ni kiriting'),
    ]) {
      final check = RawSplitWasteCheck(
          rawSplitQuantity('100'), rawSplitQuantity('98'), entry.$1);
      expect(check.kind, entry.$2);
      expect(check.message, contains(entry.$3));
      if (check.kind == 'invalid_waste') expect(check.difference, isNull);
    }
    expect(
        RawSplitWasteCheck(rawSplitQuantity('100'), rawSplitQuantity('98'), '2')
            .kind,
        isNull);
  });

  test(
      'issue retry survives lost or invalid response and stays separate from stock',
      () async {
    final payload = {
      'command': _payload()..['waste_kg'] = '1',
      'note': 'Tarozi tekshirilsin'
    };
    final calls = <String>[];
    var attempt = 0;
    await http.runWithClient(() async {
      await expectLater(MobileApi.instance.rawSplitReportIssue(payload),
          throwsA(isA<http.ClientException>()));
      expect(await MobileApi.instance.rawSplitIssuePending(), payload);
      expect(await MobileApi.instance.rawSplitPending(), isNull);
      AppSession.instance.profile = _profile.copyWith(ref: 'split-2');
      expect(await MobileApi.instance.rawSplitIssuePending(), isNull);
      AppSession.instance.profile = _profile;
      await expectLater(
          MobileApi.instance
              .rawSplitReportIssue({...payload, 'note': 'Changed'}),
          throwsStateError);
      await expectLater(MobileApi.instance.rawSplitReportIssue(payload),
          throwsFormatException);
      expect(await MobileApi.instance.rawSplitIssuePending(), payload);
      final saved = await MobileApi.instance.rawSplitReportIssue(
          (await MobileApi.instance.rawSplitIssuePending())!);
      expect(saved.check.difference, rawSplitQuantity('1'));
      expect(await MobileApi.instance.rawSplitIssuePending(), isNull);
      expect(calls.length, 3);
      expect(calls.toSet().length, 1);
    },
        () => MockClient((request) async {
              expect(request.url.path, '/v1/mobile/raw-material-split/issues');
              calls.add(request.body);
              attempt++;
              if (attempt == 1) throw http.ClientException('lost response');
              final result = _issueResult(payload);
              if (attempt == 2) result['difference_kg'] = '2.000000';
              return _json(result);
            }));
  });

  test(
      'issue completion preserves exact net, measured waste and signed discrepancy',
      () {
    final source = {..._source, 'kg': '68.25'};
    final result = {
      ..._result,
      'source': source,
      'source_kg': '68.25',
      'output_kg': '63',
      'waste_kg': '2',
      'difference_kg': '3.250000',
      'issue_id': 'raw-issue:test',
      'issue_note': 'Sababi yozilgan',
      'outputs': [
        {
          ...source,
          'stock_id': 'child',
          'barcode': 'child',
          'kg': '63',
          'gross_kg': '64',
          'bobina_kg': '1',
          'width_mm': '700'
        }
      ],
    };
    expect(RawSplitResult.fromJson(result).differenceLabel,
        'Izohli kamomad: 3.25 kg');
    expect(() => RawSplitResult.fromJson({...result, 'issue_id': null}),
        throwsFormatException);
    expect(() => RawSplitResult.fromJson({...result, 'issue_note': ''}),
        throwsFormatException);
    expect(() => RawSplitResult.fromJson({...result, 'difference_kg': '0'}),
        throwsFormatException);
    expect(
        RawSplitResult.fromJson(
            {...result, 'waste_kg': '0', 'difference_kg': '5.250000'}).wasteKg,
        '0');
    expect(
        RawSplitResult.fromJson(
                {...result, 'waste_kg': '6', 'difference_kg': '-0.750000'})
            .differenceLabel,
        'Izohli ortiqcha: 0.75 kg');
  });

  test(
      'lost issue completion retries the same stock command including issue ID',
      () async {
    final payload = _payload()
      ..['waste_kg'] = '1'
      ..['issue_id'] = 'raw-issue:test';
    final calls = <String>[];
    await http.runWithClient(() async {
      await expectLater(MobileApi.instance.rawSplitSave(payload),
          throwsA(isA<http.ClientException>()));
      final pending = (await MobileApi.instance.rawSplitPending())!;
      expect(pending['issue_id'], 'raw-issue:test');
      final saved = await MobileApi.instance.rawSplitSave(pending);
      expect(saved.outputKg, '98');
      expect(saved.wasteKg, '1');
      expect(saved.differenceKg, '1.000000');
      expect(await MobileApi.instance.rawSplitPending(), isNull);
      expect(calls.length, 2);
      expect(calls[0], calls[1]);
    },
        () => MockClient((request) async {
              expect(request.url.path, '/v1/mobile/raw-material-split/split');
              calls.add(request.body);
              if (calls.length == 1) {
                throw http.ClientException('lost response');
              }
              return _json({
                ..._result,
                'waste_kg': '1',
                'difference_kg': '1.000000',
                'issue_id': 'raw-issue:test',
                'issue_note': 'Sababi yozilgan'
              });
            }));
  });

  testWidgets(
      'saved issue permits measured stock and printing; edited measurements need a new report',
      (tester) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Map<String, dynamic>? report;
    Map<String, dynamic>? stockResult;
    const channel = MethodChannel('accord/bluetooth_printer');
    final printed = <Map<Object?, Object?>>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel,
        (call) async {
      if (call.method == 'printLabel') {
        printed.add(Map<Object?, Object?>.from(call.arguments as Map));
      }
      return {'ok': true, 'status': 'done'};
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));
    final posts = <String>[];
    Widget app(Widget home) => MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('uz'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: home,
        );
    Future<void> tap(String text) async {
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      if (find.text(text).evaluate().isEmpty) {
        await tester.scrollUntilVisible(find.text(text), 150,
            scrollable: find.byType(Scrollable).first);
      }
      final action = find.text(text);
      await Scrollable.ensureVisible(tester.element(action), alignment: 0.45);
      await tester.pumpAndSettle();
      await tester.tap(action.hitTestable());
      await tester.pumpAndSettle();
    }

    await http.runWithClient(() async {
      await tester.pumpWidget(app(const RawMaterialSplitScreen()));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'parent');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      await _submitWidth(tester, 0, '700');
      await tester.enterText(
          find.widgetWithText(TextField, 'Og‘irlik (kg)'), '99');
      await tester.enterText(
          find.widgetWithText(TextField, 'Babina (kg)'), '1');
      await tester.enterText(
          find.widgetWithText(TextField, 'Metraj (m)'), '1000');
      final waste = find.widgetWithText(TextField, 'Atxot (kg) *');
      await tester.enterText(waste, '0');
      expect(find.widgetWithText(TextField, 'Farq sababi'), findsNothing);
      await tap('Saqlash va chop etish');
      expect(find.textContaining('2 kg hisobga olinmagan'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Farq sababi'), findsOneWidget);
      expect(posts, isEmpty);
      expect(find.byType(ServerPickerPage), findsNothing);
      expect(tester.widget<TextField>(waste).controller!.text, '0');
      expect(tester.getRect(find.textContaining('2 kg hisobga olinmagan')).top,
          greaterThanOrEqualTo(tester.getRect(waste).bottom));
      await tap('Muammoni saqlash');
      expect(find.text('Farq sababini yozing'), findsOneWidget);
      expect(posts, isEmpty);
      await tester.enterText(waste, '1');
      await tester.enterText(
          find.widgetWithText(TextField, 'Farq sababi'), 'Tarozi tekshirilsin');
      await tap('Muammoni saqlash');
      expect(posts, ['/v1/mobile/raw-material-split/issues']);
      expect(find.text('Muammo saqlandi. Endi chop etishingiz mumkin.'),
          findsOneWidget);
      expect(tester.widget<TextField>(waste).controller!.text, '1');
      // A previously saved reason cannot authorize changed measurements.
      await tester.enterText(
          find.widgetWithText(TextField, 'Og‘irlik (kg)'), '98');
      await tap('Saqlash va chop etish');
      expect(posts.length, 1);
      expect(find.byType(ServerPickerPage), findsNothing);
      expect(printed, isEmpty);
      await tester.enterText(
          find.widgetWithText(TextField, 'Og‘irlik (kg)'), '99');
      await tester.enterText(waste, '2');
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, 'Farq sababi'), findsNothing);
      expect(find.textContaining('Hisob teng ✓'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.enterText(waste, '1');
      await tap('Saqlash va chop etish');
      await tap('Muammoni saqlash');
      expect(posts.length, 2);
      await tester.ensureVisible(find.byTooltip('Printer tanlash'));
      await tester.tap(find.byTooltip('Printer tanlash'));
      await tester.pumpAndSettle();
      tester
          .widget<ServerPickerPage>(find.byType(ServerPickerPage))
          .onSelectBluetooth(const BluetoothPrinterProfile(
              name: 'XP-P323B', address: '00:11:22:33:44:55'));
      await tester.pumpAndSettle();
      await tap('Saqlash va chop etish');
      expect(posts.last, '/v1/mobile/raw-material-split/split');
      expect(posts.length, 3);
      expect(printed, hasLength(1));
      expect(printed.single, containsPair('gross_qty', 99.0));
      expect(printed.single, containsPair('tare_kg', 1.0));
      expect(await MobileApi.instance.rawSplitPending(), isNull);

      await tester.pumpWidget(app(const RawMaterialSplitHistoryScreen()));
      await tester.pumpAndSettle();
      expect(find.text('Muammolar'), findsOneWidget);
      await tester.tap(find.text('Film'));
      await tester.pumpAndSettle();
      expect(find.text('Sabab: Tarozi tekshirilsin'), findsOneWidget);
      expect(find.text('parent'), findsOneWidget);
      expect(find.textContaining('Cutter ·'), findsOneWidget);
      expect(find.byTooltip('Shu rulonni qayta chop etish'), findsNothing);
      expect(find.text('Muammo bo‘yicha rulonlar saqlangan.'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
        () => MockClient((request) async {
              if (request.method == 'POST') {
                posts.add(request.url.path);
                if (request.url.path.endsWith('/split')) {
                  final command = jsonDecode(request.body) as Map;
                  expect(command['issue_id'], 'raw-issue:test');
                  expect(command['waste_kg'], '1.000000');
                  stockResult = {
                    ..._result,
                    'output_kg': '98',
                    'waste_kg': '1',
                    'issue_id': 'raw-issue:test',
                    'issue_note': 'Tarozi tekshirilsin',
                    'difference_kg': '1.000000',
                    'outputs': [
                      {
                        ..._source,
                        'stock_id': 'child1',
                        'barcode': '300000000000000000000001',
                        'width_mm': '700',
                        'kg': '98',
                        'gross_kg': '99',
                        'bobina_kg': '1'
                      }
                    ],
                  };
                  return _json(stockResult!);
                }
                expect(
                    request.url.path, '/v1/mobile/raw-material-split/issues');
                final body =
                    Map<String, dynamic>.from(jsonDecode(request.body) as Map);
                final command = body['command'] as Map;
                expect(command['waste_kg'], '1');
                expect(command['outputs'], [
                  {
                    'kg': '98.000000',
                    'gross_kg': '99.000000',
                    'bobina_kg': '1.000000',
                    'width_mm': '700.000000',
                    'length_m': '1000.000000'
                  }
                ]);
                report = _issueResult(body);
                return _json(report!);
              }
              if (request.url.path.endsWith('/source')) return _json(_source);
              return _json({
                'warehouses': ['Raw W'],
                'history': [if (stockResult != null) stockResult],
                'issues': [if (report != null) report]
              });
            }));
  });
  test('width plans enforce 355 mm, exact total and usable remainder', () {
    final one = RawSplitWidthPlan('700', ['400']);
    expect(one.maxRolls, 1);
    expect(one.remaining, rawSplitQuantity('300'));
    expect(one.canAdd, isFalse);
    one.validateForSave();
    for (final widths in [
      ['350', '350'],
      ['355', '355'],
      ['700.000001'],
      ['NaN'],
      ['-1']
    ]) {
      expect(() => RawSplitWidthPlan('700', widths).validateForSave(),
          throwsFormatException);
    }
    RawSplitWidthPlan('710', ['355', '355']).validateForSave();
    final edge = RawSplitWidthPlan('1000', ['645']);
    expect(edge.canAdd, isTrue);
    expect(edge.validateForSave, throwsFormatException);
    final trim = RawSplitWidthPlan('1000', ['645,000001']);
    expect(trim.remaining, rawSplitQuantity('354.999999'));
    expect(trim.canAdd, isFalse);
    trim.validateForSave();
    final pending = RawSplitWidthPlan('1000', ['600', '']);
    expect(pending.canAdd, isFalse);
    expect(pending.validateForSave, throwsFormatException);
    expect(RawSplitWidthPlan('354.999999', ['']).maxRolls, 0);
  });
  test('a narrow planned width can be cut only for its selected order', () {
    final narrow = rawSplitQuantity('300');
    final first = RawSplitWidthPlan('700', ['400'], plannedWidths: [narrow]);
    expect(first.canAdd, isTrue);
    RawSplitWidthPlan('700', ['400', '300'],
        plannedWidths: [narrow], orderedWidths: {1: narrow}).validateForSave();
    for (final widths in [['400', '299'], ['400', '300']]) {
      final ordered = widths.last == '299' ? {1: narrow} : <int, BigInt>{};
      expect(RawSplitWidthPlan('700', widths,
          plannedWidths: [narrow], orderedWidths: ordered).validateForSave,
          throwsFormatException);
    }
  });
  testWidgets(
      'field-sized plus adds only fitting rolls and preserves entered data',
      (tester) async {
    tester.view.physicalSize = const Size(800, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var sourceWidth = '700';
    var saves = 0;
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light(),
        locale: const Locale('uz'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: const RawMaterialSplitScreen(),
      ));
      await tester.pumpAndSettle();
      Future<void> scan() async {
        await tester.enterText(find.byType(TextField).first, 'parent');
        await tester.testTextInput.receiveAction(TextInputAction.search);
        await tester.pumpAndSettle();
      }

      final widths = find.widgetWithText(TextField, 'Eni (mm)');
      final weights = find.widgetWithText(TextField, 'Og‘irlik (kg)');
      final bobinas = find.widgetWithText(TextField, 'Babina (kg)');
      await scan();
      expect(widths, findsOneWidget);
      expect(tester.widget<TextField>(widths.first).textInputAction,
          TextInputAction.done);
      expect(tester.widget<TextField>(widths.first).decoration!.suffixIcon,
          isNull);
      expect(find.byTooltip('Enni tasdiqlash'), findsNothing);
      expect(tester.getRect(find.text('Netto: —')).top,
          greaterThan(tester.getRect(bobinas.first).bottom));
      final widthBeforeWarning = tester.getRect(widths.first);
      await _submitWidth(tester, 0, '350');
      final warning = find.text('1-rulon: Eni kamida 355 mm bo‘lsin');
      expect(warning, findsOneWidget);
      final widthAfterWarning = tester.getRect(widths.first);
      expect(widthAfterWarning.top, closeTo(widthBeforeWarning.top, 0.1));
      expect(widthAfterWarning.height, closeTo(widthBeforeWarning.height, 0.1));
      expect(widthAfterWarning.top,
          closeTo(tester.getRect(weights.first).top, 0.1));
      expect(
          tester.widget<TextField>(widths.first).decoration!.errorText, isNull);
      expect(
          tester.getRect(warning).top,
          greaterThan(tester
              .getRect(find.widgetWithText(TextField, 'Atxot (kg) *'))
              .bottom));
      expect(widths, findsOneWidget);
      await _submitWidth(tester, 0, '400');
      expect(widths, findsOneWidget);
      expect(find.text('Qolgan 300 mm — atxot'), findsOneWidget);
      expect(find.text('Atxotga ketadi: 300 mm'), findsOneWidget);
      expect(find.text('Rulon qo‘shish'), findsNothing);
      expect(find.text('+ rulon'), findsNothing);
      expect(tester.getRect(find.text('Netto: —')).top,
          greaterThan(tester.getRect(bobinas.first).bottom));

      sourceWidth = '1000';
      await scan();
      await tester.enterText(widths.first, '600');
      await tester.pump();
      expect(widths, findsOneWidget); // Typing alone cannot add rows.
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(widths, findsOneWidget); // Done does not add a roll.
      final add = find.widgetWithText(FilledButton, '+ rulon');
      expect(add, findsOneWidget);
      final addRect = tester.getRect(add);
      final fieldRect = tester.getRect(bobinas.first);
      expect(addRect.width, closeTo(fieldRect.width, 0.1));
      expect(addRect.height, closeTo(fieldRect.height, 0.1));
      final addShape = tester
          .widget<FilledButton>(add)
          .style!
          .shape!
          .resolve({}) as RoundedRectangleBorder;
      final inputShape = Theme.of(tester.element(bobinas.first))
          .inputDecorationTheme
          .enabledBorder as OutlineInputBorder;
      expect(addShape.borderRadius, inputShape.borderRadius);
      expect(tester.getCenter(find.text('Netto: —')).dy,
          closeTo(addRect.center.dy, 0.1));
      await _tapAddRoll(tester);
      expect(widths, findsNWidgets(2));
      expect(add, findsNothing); // An empty draft cannot be added twice.
      await _submitWidth(tester, 0, '600');
      expect(widths, findsNWidgets(2)); // Repeated Done is idempotent.
      await _submitWidth(tester, 0, '700');
      expect(widths, findsOneWidget); // Only the entirely empty row is removed.
      await _submitWidth(tester, 0, '645');
      expect(add, findsOneWidget);
      await _tapAddRoll(tester);
      expect(widths, findsNWidgets(2)); // Exactly 355 mm fits.
      await _submitWidth(tester, 0, '645.000001');
      expect(widths, findsOneWidget);
      await tester.enterText(widths.first, '600');
      await tester.pump();
      await _tapAddRoll(tester);
      expect(widths, findsNWidgets(2));
      await _submitWidth(tester, 1, '400');
      await tester.enterText(weights.at(1), '12');
      await tester.enterText(bobinas.at(1), '1');
      await _submitWidth(tester, 0, '700');
      expect(widths, findsNWidgets(2));
      expect(tester.widget<TextField>(widths.at(1)).controller!.text, '400');
      expect(tester.widget<TextField>(weights.at(1)).controller!.text, '12');
      expect(tester.widget<TextField>(bobinas.at(1)).controller!.text, '1');
      expect(find.textContaining('Enlar yig‘indisi asl endan oshdi'),
          findsNWidgets(2));
      expect(add, findsNothing);
      await tester.ensureVisible(find.text('Saqlash va chop etish'));
      await tester.tap(find.text('Saqlash va chop etish'));
      await tester.pumpAndSettle();
      expect(saves, 0);
      expect(find.byType(ServerPickerPage), findsNothing);
      await tester.ensureVisible(find.byTooltip('Rulonni olib tashlash').last);
      await tester.tap(find.byTooltip('Rulonni olib tashlash').last);
      await tester.pumpAndSettle();
      await _submitWidth(tester, 0, '600');
      await _tapAddRoll(tester);
      await tester.enterText(weights.at(1), '7');
      await _submitWidth(tester, 0, '700');
      expect(widths, findsNWidgets(2)); // A partial draft is not empty.
      expect(tester.widget<TextField>(weights.at(1)).controller!.text, '7');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
        () => MockClient((request) async {
              if (request.method == 'POST') saves++;
              if (request.url.path.endsWith('/source')) {
                return _json({..._source, 'width_mm': sourceWidth});
              }
              return _json({
                'warehouses': ['Raw W'],
                'history': []
              });
            }));
  });
  test('independent role, home, admin kind and fail closed route', () {
    expect(userRoleFromJson('homashyo_rezkachi'), UserRole.homashyoRezkachi);
    expect(userRoleToJson(UserRole.homashyoRezkachi), 'homashyo_rezkachi');
    expect(SessionProfile.fromJson(_profile.toJson()).accessRole,
        UserRole.homashyoRezkachi);
    expect(AppSession.instance.homeRoute, AppRoutes.rawMaterialSplit);
    expect(AppRouter.canOpenRoute(AppRoutes.rawMaterialSplit), isTrue);
    expect(AppRouter.canOpenRoute(AppRoutes.rawMaterialSplitHistory), isTrue);
    expect(AppRouter.canOpenRoute(AppRoutes.rezkaSplit), isFalse);
    expect(AppRouter.canOpenRoute(AppRoutes.apparatusQueue), isFalse);
    final user = AdminUserListEntry.fromJson({
      'id': 'split-1',
      'source': 'system_user',
      'principal_role': 'homashyo_rezkachi',
      'name': 'Cutter',
      'phone': ''
    });
    expect(user.kind, AdminUserKind.homashyoRezkachi);
    expect(user.roleLabel, 'Homashyo rezkachisi');
    AppSession.instance.profile = _profile.copyWith(capabilities: []);
    expect(AppRouter.canOpenRoute(AppRoutes.rawMaterialSplit), isFalse);
    expect(AppRouter.canOpenRoute(AppRoutes.rawMaterialSplitHistory), isFalse);
    AppSession.instance.profile = _profile.copyWith(role: UserRole.aparatchi);
    expect(AppRouter.canOpenRoute(AppRoutes.rawMaterialSplit), isFalse);
    expect(AppRouter.canOpenRoute(AppRoutes.rawMaterialSplitHistory), isFalse);
  });
  test('exact six-place quantities and immutable result validation', () {
    expect(rawSplitQuantity('0,1') + rawSplitQuantity('0.2'),
        rawSplitQuantity('0.3'));
    expect(rawSplitDecimal(rawSplitQuantity('999999999999.999999')),
        '999999999999.999999');
    expect(rawSplitDisplay('100.000000'), '100');
    expect(rawSplitDisplay('0.000000'), '0');
    expect(RawSplitResult.fromJson(_result).outputs.map((o) => o.kg),
        ['39', '59']);
    for (final bad in ['NaN', '-1', '0', '1e2', '1.0000001', '9999999999999']) {
      expect(() => rawSplitQuantity(bad), throwsFormatException);
    }
    expect(() => RawSplitResult.fromJson({..._result, 'output_kg': '100'}),
        throwsFormatException);
    expect(
        () => RawSplitResult.fromJson({
              ..._result,
              'outputs': [_result['outputs'][0], _result['outputs'][0]]
            }),
        throwsFormatException);
  });
  test('split labels replace source dimensions and preserve measured weights',
      () {
    final roll = RawSplitRoll.fromJson({
      ..._source,
      'item_name': 'BOPP METAL 700/12',
      'barcode': '300000000000000000000001',
      'width_mm': '350',
      'micron': '12',
      'kg': '3',
      'gross_kg': '3.5',
      'bobina_kg': '0.5',
      'length_m': '1000',
    });
    final label = rawMaterialSplitPrintRequest(roll);
    expect(label.itemName, 'BOPP METAL 350/12');
    expect(label.grossQty, 3.5);
    expect(label.tareKg, 0.5);
    expect(label.netQty, 3);
    expect(label.progressQty, 1000);
    expect(label.progressUnit, 'm');
    expect(label.tareEnabled, isTrue);
    expect(label.materialProductLabelTitle,
        contains('B:3.5 kg N:3 kg Metri: 1000 m'));
    final zpl = utf8.decode(ZebraRpsRenderer.render(label));
    expect(zpl, contains('BOPP METAL 350/12'));
    expect(zpl, contains('B:3.5 kg N:3 kg Metri: 1000 m'));
    expect(zpl, isNot(contains('700/12')));
    final noCore = rawMaterialSplitPrintRequest(RawSplitRoll.fromJson({
      ..._source,
      'gross_kg': '100',
      'bobina_kg': '0',
    }));
    expect(noCore.materialProductLabelTitle, contains('B:100 kg N:100 kg'));
    final legacy = rawMaterialSplitPrintRequest(RawSplitRoll.fromJson(_source));
    expect(legacy.tareEnabled, isFalse);
    expect(legacy.materialProductLabelTitle, isNot(contains('B:')));
    expect(legacy.materialProductLabelTitle, isNot(contains('Metri:')));
    expect(
        () => RawSplitRoll.fromJson({
              ..._source,
              'gross_kg': '101',
              'bobina_kg': '2',
            }),
        throwsFormatException);
  });
  testWidgets(
      'measured split sends net stock and prints gross core and child dimensions',
      (tester) async {
    tester.view.physicalSize = const Size(800, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const channel = MethodChannel('accord/bluetooth_printer');
    final printed = <Map<Object?, Object?>>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel,
        (call) async {
      if (call.method == 'printLabel') {
        printed.add(Map<Object?, Object?>.from(call.arguments as Map));
      }
      return {'ok': true, 'status': 'done'};
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));
    final source = {
      ..._source,
      'item_name': 'BOPP METAL 800/12',
      'kg': '12',
      'width_mm': '800',
      'micron': '12'
    };
    final result = {
      ..._result,
      'source': source,
      'source_kg': '12',
      'output_kg': '11',
      'waste_kg': '1',
      'outputs': [
        {
          ...source,
          'stock_id': 'child1',
          'barcode': '300000000000000000000001',
          'width_mm': '400',
          'kg': '5',
          'gross_kg': '6',
          'bobina_kg': '1',
          'length_m': '1000'
        },
        {
          ...source,
          'stock_id': 'child2',
          'barcode': '300000000000000000000002',
          'width_mm': '400',
          'kg': '6',
          'gross_kg': '6.5',
          'bobina_kg': '0.5',
          'length_m': '1200'
        },
      ],
    };
    var saves = 0;
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light(),
        locale: const Locale('uz'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: const RawMaterialSplitScreen(),
      ));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'parent');
      await tester.tap(find.byTooltip('Rulonni topish'));
      await tester.pumpAndSettle();
      for (var i = 0; i < 2; i++) {
        await _submitWidth(tester, i, '400');
        if (i == 0) await _tapAddRoll(tester);
        await tester.enterText(
            find.widgetWithText(TextField, 'Og‘irlik (kg)').at(i),
            i == 0 ? '6' : '6.5');
        await tester.enterText(
            find.widgetWithText(TextField, 'Babina (kg)').at(i),
            i == 0 ? '1' : '0.5');
        await tester.enterText(
            find.widgetWithText(TextField, 'Metraj (m)').at(i),
            i == 0 ? '1000' : '1200');
      }
      await tester.enterText(
          find.widgetWithText(TextField, 'Atxot (kg) *'), '1');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      expect(find.text('Netto: 5 kg'), findsOneWidget);
      expect(find.text('Netto: 6 kg'), findsOneWidget);
      await tester.tap(find.byTooltip('Printer tanlash'));
      await tester.pumpAndSettle();
      tester
          .widget<ServerPickerPage>(find.byType(ServerPickerPage))
          .onSelectBluetooth(const BluetoothPrinterProfile(
              name: 'XP-P323B', address: '00:11:22:33:44:55'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Saqlash va chop etish'));
      await tester.tap(find.text('Saqlash va chop etish'));
      await tester.pumpAndSettle();
      expect(saves, 1);
      expect(printed, hasLength(2));
      expect(printed[0], containsPair('item_name', 'BOPP METAL 400/12'));
      expect(printed[0], containsPair('gross_qty', 6.0));
      expect(printed[0], containsPair('tare_kg', 1.0));
      expect(printed[0], containsPair('tare_enabled', true));
      expect(printed[1], containsPair('gross_qty', 6.5));
      expect(printed[1], containsPair('tare_kg', 0.5));
      expect(printed[0], containsPair('progress_qty', 1000.0));
      expect(printed[1], containsPair('progress_qty', 1200.0));
      expect(printed[0]['epc'], isNot(printed[1]['epc']));
      expect(await MobileApi.instance.rawSplitPending(), isNull);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
        () => MockClient((request) async {
              if (request.method == 'POST') {
                expect(request.url.path, '/v1/mobile/raw-material-split/split');
                saves++;
                final payload = jsonDecode(request.body) as Map;
                expect(payload['waste_kg'], '1.000000');
                expect(payload['outputs'], [
                  {
                    'kg': '5.000000',
                    'width_mm': '400.000000',
                    'gross_kg': '6.000000',
                    'bobina_kg': '1.000000',
                    'length_m': '1000.000000'
                  },
                  {
                    'kg': '6.000000',
                    'width_mm': '400.000000',
                    'gross_kg': '6.500000',
                    'bobina_kg': '0.500000',
                    'length_m': '1200.000000'
                  },
                ]);
                return _json(result);
              }
              if (request.url.path.endsWith('/source')) return _json(source);
              return _json({
                'warehouses': ['Raw W'],
                'history': saves == 0 ? [] : [result]
              });
            }));
  });
  test('lost response survives restart and reuses exactly the saved command',
      () async {
    final bodies = <String>[];
    await http.runWithClient(() async {
      final command = _payload();
      await expectLater(MobileApi.instance.rawSplitSave(command),
          throwsA(isA<http.ClientException>()));
      final pending = await MobileApi.instance.rawSplitPending();
      expect(pending, command);
      await expectLater(
          MobileApi.instance.rawSplitSave(_payload()), throwsStateError);
      final result = await MobileApi.instance.rawSplitSave(pending!);
      expect(result.id, 'split-result');
      expect(bodies[0], bodies[1]);
      expect(await MobileApi.instance.rawSplitPending(), isNull);
    },
        () => MockClient((request) async {
              expect(request.headers['Authorization'], 'Bearer token');
              bodies.add(request.body);
              if (bodies.length == 1) {
                throw http.ClientException('lost response');
              }
              return _json(_result);
            }));
  });
  test(
      'malformed success and proxy failure preserve retry; domain rejection clears it',
      () async {
    var response = _json({'id': 'incomplete'});
    await http.runWithClient(() async {
      final command = _payload();
      await expectLater(
          MobileApi.instance.rawSplitSave(command), throwsA(anything));
      expect(await MobileApi.instance.rawSplitPending(), isNotNull);
      response = http.Response('gateway timeout', 504);
      await expectLater(MobileApi.instance.rawSplitSave(command),
          throwsA(isA<MobileApiException>()));
      expect(await MobileApi.instance.rawSplitPending(), isNotNull);
      response =
          _json({'code': 'raw_split_conflict', 'error': 'Rulon band'}, 409);
      await expectLater(MobileApi.instance.rawSplitSave(command),
          throwsA(isA<MobileApiException>()));
      expect(await MobileApi.instance.rawSplitPending(), isNull);
    }, () => MockClient((_) async => response));
  });
  test('uncertain commands are isolated per account', () async {
    await http.runWithClient(() async {
      await expectLater(MobileApi.instance.rawSplitSave(_payload()),
          throwsA(isA<http.ClientException>()));
      AppSession.instance.profile = _profile.copyWith(ref: 'split-2');
      expect(await MobileApi.instance.rawSplitPending(), isNull);
      AppSession.instance.profile = _profile;
      expect(await MobileApi.instance.rawSplitPending(), isNotNull);
    }, () => MockClient((_) async => throw http.ClientException('offline')));
  });
  test('parallel saves blocked; auth denial keeps retry key', () async {
    final started = Completer<void>(), finish = Completer<void>();
    var requests = 0;
    await http.runWithClient(() async {
      final command = _payload();
      final first = expectLater(MobileApi.instance.rawSplitSave(command),
          throwsA(isA<MobileApiException>()));
      await started.future;
      await expectLater(
          MobileApi.instance.rawSplitSave(command), throwsStateError);
      finish.complete();
      await first;
      expect(requests, 1);
      expect(await MobileApi.instance.rawSplitPending(), isNotNull);
    },
        () => MockClient((_) async {
              requests++;
              started.complete();
              await finish.future;
              return _json({'error': 'forbidden'}, 403);
            }));
  });
  test('printer failure and reprint do not submit stock again', () async {
    var saves = 0, prints = 0;
    await http.runWithClient(() async {
      await MobileApi.instance.rawSplitSave(_payload());
      final result = RawSplitResult.fromJson(_result);
      Future<void> print() => printRawSplitOutput(
            result.id,
            result.outputs.first,
            const ProgressPrinterOption(
              server: null,
              printerLabel: 'Godex',
              driverUrl: 'http://printer',
              printer: 'godex',
              printMode: 'label',
            ),
          );
      await expectLater(print(), throwsA(isA<MobileApiException>()));
      await print();
      expect(saves, 1);
      expect(prints, 2);
      expect(await MobileApi.instance.rawSplitPending(), isNull);
    },
        () => MockClient((request) async {
              if (request.url.path.endsWith('/split')) {
                saves++;
                return _json(_result);
              }
              expect(request.url.path, '/v1/mobile/raw-material-split/print');
              expect(jsonDecode(request.body), {
                'split_id': 'split-result',
                'barcode': 'child1',
                'driver_url': 'http://printer',
                'printer': 'godex',
                'print_mode': 'label',
              });
              prints++;
              return prints == 1
                  ? _json({'error': 'printer offline'}, 502)
                  : _json({'ok': true, 'status': 'done', 'barcode': 'child1'});
            }));
  });
  testWidgets(
      'legacy daily response uses the assigned small machine on the selected day',
      (tester) async {
    AppSession.instance.profile = _preparationWorker;
    await tester.binding.setSurfaceSize(const Size(360, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final day = DateTime(2026, 12, 11);
    final roll = {
      ..._source,
      'kg': '44',
      'width_mm': '1105',
      'micron': '30',
      'length_m': '100',
    };
    Map<String, dynamic> split(String id, String stage, String time) => {
          'id': id,
          'apparatus': 'preparation:rezka:$stage',
          'created_at': time,
          'source': roll,
          'source_kg': '44',
          'output_kg': '42.000000',
          'waste_kg': '2.000000',
          'outputs': [
            for (var i = 1; i <= 2; i++)
              {
                ...roll,
                'stock_id': '$id-$i',
                'barcode': '$id-$i',
                'kg': '21.000000',
                'gross_kg': '22.000000',
                'bobina_kg': '1.000000',
                'width_mm': '550',
              },
          ],
        };
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(
        locale: const Locale('uz'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light(),
        home: WorkerDailyWorkScreen(initialDate: day),
      ));
      await tester.pumpAndSettle();
      expect(find.textContaining('Kichik Rezka'), findsOneWidget);
      expect(find.text('Kunlik ish'), findsOneWidget);
      final content = tester.getRect(find.byKey(ValueKey(day)));
      final summary = tester.getRect(
        find.widgetWithIcon(Card, Icons.calendar_month_rounded),
      );
      expect(summary.top - tester.getBottomLeft(find.byType(AppBar)).dy, 4);
      expect(summary.left - content.left, 4);
      expect(content.right - summary.right, 4);
      final rows = find.byType(GroupedInfoRow);
      expect(
        tester.widgetList<GroupedInfoRow>(rows).map((r) => (r.label, r.value)),
        [
          ('Bo‘lingan rulonlar', '1'),
          ('Chiqqan rulonlar', '2'),
          ('Metraj', '200 m'),
          ('Jami netto', '42 kg'),
          ('Jami chiqindi', '2 kg'),
        ],
      );
      for (var i = 1; i < 5; i++) {
        expect(tester.getTopLeft(rows.at(i)).dy,
            greaterThanOrEqualTo(tester.getBottomLeft(rows.at(i - 1)).dy));
      }
      final work = find.byKey(const ValueKey('daily-split-match'));
      expect(work, findsOneWidget);
      expect(
        find.descendant(
            of: work,
            matching: find.textContaining('10:56 • Raw W\n44 → 42 kg')),
        findsOneWidget,
      );
    },
        () => MockClient((request) async {
              expect(request.method, 'GET');
              switch (request.url.path) {
                case '/v1/mobile/preparation/cutting/daily':
                  expect(request.url.queryParameters['date'], '2026-12-11');
                  return _json({'date': '2026-12-11', 'jobs': []});
                case '/v1/mobile/preparation/worker-apparatus':
                  return _json({'apparatus': 'small'});
                case '/v1/mobile/raw-material-split/snapshot':
                  return _json({
                    'warehouses': ['Raw W'],
                    'history': [
                      split('next', 'small', '2026-12-11T19:00:00Z'),
                      split('other', 'large', '2026-12-11T11:00:00+05:00'),
                      split(
                          'match', 'small', '2026-12-11T10:56:17.747357+05:00'),
                      split('prior', 'small', '2026-12-10T18:59:59.999Z'),
                    ],
                  });
                default:
                  throw StateError(request.url.path);
              }
            }));
  });

  test('legacy daily response never reports a truncated day as complete',
      () async {
    AppSession.instance.profile = _preparationWorker;
    await http.runWithClient(() async {
      await expectLater(
        MobileApi.instance.preparationCuttingDaily(date: '2026-12-11'),
        throwsA(isA<MobileApiException>().having(
            (error) => error.code, 'code', 'daily_split_history_incomplete')),
      );
      final complete =
          await MobileApi.instance.preparationCuttingDaily(date: '2026-12-12');
      expect(complete.splits.single.id, 'newest');
    },
        () => MockClient((request) async {
              switch (request.url.path) {
                case '/v1/mobile/preparation/cutting/daily':
                  return _json({
                    'date': request.url.queryParameters['date'],
                    'jobs': []
                  });
                case '/v1/mobile/preparation/worker-apparatus':
                  return _json({'apparatus': 'large'});
                case '/v1/mobile/raw-material-split/snapshot':
                  return _json({
                    'warehouses': ['Raw W'],
                    'history': [
                      for (var i = 0; i < 100; i++)
                        {
                          ..._result,
                          'id': i == 0 ? 'newest' : 'older-$i',
                          'apparatus': 'preparation:rezka:large',
                          'created_at': i == 0
                              ? '2026-12-11T19:00:00Z'
                              : '2026-12-11T18:00:00Z',
                        },
                    ],
                  });
                default:
                  throw StateError(request.url.path);
              }
            }));
  });

  test('daily totals count measured tails only on finished output rolls', () {
    final rolls = _result['outputs'] as List;
    final result = RawSplitResult.fromJson({
      ..._result,
      'outputs': [
        {
          ...rolls.first as Map,
          'astatka': {'order_id': 'zakaz-a', 'code': 'A', 'metres': '250.5'},
        },
        {
          ...rolls.last as Map,
          'lanes': [
            {'code': 'A', 'width_mm': '300', 'order_id': 'zakaz-a',
              'astatka': {'after_m': '1200', 'metres': '300'}},
            {'code': 'B', 'width_mm': '300'},
          ],
        },
      ],
    });
    expect(result.outputs.last.overruns.keys.single.code, 'A');
    expect(result.outputs.first.astatka?.code, 'A');
    expect(rawSplitDisplayUnits(splitDailyTotals([result]).astatka), '250.5');
  });

  testWidgets('cut result ties actual astatka to its roll and order only',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final rolls = _result['outputs'] as List;
    final result = RawSplitResult.fromJson({
      ..._result,
      'created_at': '2026-12-19T06:06:52.258202+00:00',
      'duration_seconds': 0,
      'outputs': [
        {
          ...rolls.first as Map,
          'length_m': '10000',
          'lanes': [
            {'code': '0126', 'width_mm': '400'},
          ],
          'astatka': {'order_id': 'a', 'code': '0126', 'metres': '5000.000000'},
        },
        {
          ...rolls.last as Map,
          'lanes': [
            {'code': '0183', 'width_mm': '300'},
            {'code': '0183', 'width_mm': '300'},
          ],
        },
      ],
    });
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('uz'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      theme: ThemeData.dark(useMaterial3: true),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.5)),
        child: child!,
      ),
      home: Scaffold(body: RawSplitDetailsSheet.readOnly(result: result)),
    ));
    Finder inRoll(int number, String value) => find.descendant(
          of: find.byType(WorkerOrderDetailCard).at(number - 1),
          matching: find.text(value),
        );
    expect(inRoll(1, 'Buyurtma №0126'), findsOneWidget);
    expect(inRoll(1, '1-rulon · 400 mm · 20 µm'), findsOneWidget);
    expect(inRoll(1, 'Jami metraj'), findsOneWidget);
    expect(inRoll(1, '10\u202f000 m'), findsOneWidget);
    expect(inRoll(1, 'Astatka'), findsOneWidget);
    expect(inRoll(1, '5\u202f000 m'), findsNWidgets(2));
    expect(inRoll(1, 'Sof vazn'), findsOneWidget);
    expect(inRoll(1, '39 kg'), findsOneWidget);
    expect(find.text('19.12.2026 11:06'), findsOneWidget);
    expect(find.text('Ish davomiyligi'), findsNothing);
    expect(find.textContaining('T06:06:'), findsNothing);
    expect(inRoll(2, 'Buyurtmalar · 0183 · 2 × 300 mm'), findsOneWidget);
    expect(find.textContaining('Astatka'), findsOneWidget);
    expect(find.textContaining('Metri:'), findsNothing);
    expect(find.byIcon(Icons.print_outlined), findsNothing);
    expect(tester.takeException(), isNull);
  });


  test('split report keeps precise order metres and Tashkent dates', () {
    String? metres(String? length, String? tail) => rawSplitOrderMetres(
          RawSplitRoll.fromJson({
            ..._source,
            'length_m': length,
            'lanes': [{'code': 'A', 'width_mm': '1000'}],
            if (tail != null) 'astatka': {'code': 'A', 'metres': tail},
          }),
        );
    expect(metres('10000', '250.123456'), '9749.876544');
    expect(metres('10000', null), '10000');
    expect(metres('10000', '10000'), '0');
    expect(metres(null, '5000'), isNull);
    expect(metres('10', '11'), isNull);
    expect(rawSplitTime('2026-12-31T20:00:00Z'), '01.01.2027 01:00');
    expect(rawSplitTime('invalid'), isEmpty);
    expect(rawSplitDuration(3601), '1 soat 1 son');
    expect(rawSplitDuration(0), isEmpty);
  });

  for (final stage in ['large', 'small']) {
    testWidgets('$stage split tap opens report, output QR reprints only its label, hold previews the cut',
        (tester) async {
      AppSession.instance.profile = _preparationWorker;
      final apparatus = 'preparation:rezka:$stage';
      const codes = ['30EF987ECB6830B3560E231A', '30EF987ECB6830B3560E231B'];
      final selector = {
        'action': 'reopen',
        'apparatus': apparatus,
        'order_id': 'parent',
        'batch_id': _result['id'],
      };
      final target = {
        ...selector,
        'stage_node_id': 'reopen',
        'session_id': 'session-1',
        'token': 'a' * 64,
      }..remove('action');
      var previews = 0, writes = 0, refreshes = 0;
      final pending = Completer<http.Response>();
      SessionBluetoothPrinter.forget();
      const channel = MethodChannel('accord/bluetooth_printer');
      final printed = <Map>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel,
          (call) async {
        if (call.method == 'printLabel') printed.add(call.arguments as Map);
        return {'ok': true, 'status': 'done'};
      });
      addTearDown(() {
        SessionBluetoothPrinter.forget();
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
      });
      await http.runWithClient(() async {
        await tester.pumpWidget(MaterialApp(
          locale: const Locale('uz'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          home: RawSplitWorkerQueue(
            apparatusLabel: stage == 'large' ? 'Katta rezka №1' : 'Kichik rezka №1',
            snapshot: RawSplitSnapshot.fromJson({
              'warehouses': ['Raw W'],
              'queue': [_source],
              'apparatus': stage,
              'history': [
                {
                  ..._result,
                  'apparatus': apparatus,
                  'outputs': [
                    for (final (i, roll) in (_result['outputs'] as List).indexed)
                      {...roll as Map, 'barcode': codes[i]},
                  ],
                },
              ],
            }),
            selectedWarehouse: null,
            onChooseWarehouse: () {},
            busy: false,
            error: null,
            onRefresh: () async { refreshes++; },
            onOpenRoll: (_) async {},
            printerAction: const SizedBox.shrink(),
            metalayzer: false,
            onWindow: (_, __) {},
            limit: 10,
          ),
        ));
        await tester.pumpAndSettle();
        final tabs = find.byType(TabBar);
        final filter = find.byKey(const ValueKey('worker-queue-limit'));
        final tabBar = tester.widget<TabBar>(tabs);
        expect(tabBar.isScrollable, isFalse);
        expect(tester.getBottomLeft(tabs).dy, lessThan(tester.getTopLeft(filter).dy));
        expect(tester.getCenter(find.widgetWithText(Tab, 'Tugallangan')).dx,
            closeTo(tester.getRect(tabs).left + tester.getSize(tabs).width * .75, 1));

        final tabView = find.byType(TabBarView);
        await tester.drag(tabView, const Offset(-500, 0));
        await tester.pumpAndSettle();
        expect(tabBar.controller!.index, 1);
        await tester.drag(tabView, const Offset(500, 0));
        await tester.pumpAndSettle();
        expect(tabBar.controller!.index, 0);

        final row = find.byType(ProductionSequenceRow);
        await tester.longPress(row);
        await tester.pumpAndSettle();
        expect(previews, 0);
        await tester.tap(find.text('Tugallangan'));
        await tester.pumpAndSettle();
        await tester.tap(row);
        await tester.pumpAndSettle();
        expect(find.byType(RawSplitDetailsSheet), findsOneWidget);
        expect(find.text('Ishni qayta ochish'), findsNothing);
        expect(previews, 0);
        final cards = find.byType(WorkerOrderDetailCard);
        final reprint = find.text('Qayta chop etish');
        await tester.ensureVisible(cards.first);
        await tester.tap(cards.first);
        await tester.pumpAndSettle();
        expect(tester.widget<RpsQrPreview>(find.byType(RpsQrPreview)).payload, codes.first);
        expect(previews, 0);
        await tester.ensureVisible(reprint);
        await tester.tap(reprint);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(ServerPickerPage), findsOneWidget);
        if (stage == 'large') {
          AppSession.instance.profile = _profile;
          tester.widget<ServerPickerPage>(find.byType(ServerPickerPage))
              .onSelectBluetooth(const BluetoothPrinterProfile(
                  name: 'XP-P323B', address: '00:11:22:33:44:55'));
        } else {
          await tester.binding.handlePopRoute();
        }
        await tester.pumpAndSettle();
        expect(printed, isEmpty);
        expect(find.text('Mavjud QR qayta chop etildi'), findsNothing);
        AppSession.instance.profile = _preparationWorker;
        SessionBluetoothPrinter.forget();
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await tester.ensureVisible(cards.last);
        await tester.longPress(cards.last);
        await tester.pumpAndSettle();
        expect(previews, 1);
        expect(find.byType(RpsQrPreview), findsNothing);
        expect(find.textContaining(codes.last), findsOneWidget);
        await tester.tap(find.text('Kesim tafsilotlari va QR'));
        await tester.pumpAndSettle();
        expect(tester.widget<RpsQrPreview>(find.byType(RpsQrPreview)).payload, codes.last);
        await tester.ensureVisible(reprint);
        await tester.tap(reprint);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        tester.widget<ServerPickerPage>(find.byType(ServerPickerPage))
            .onSelectBluetooth(const BluetoothPrinterProfile(
                name: 'XP-P323B', address: '00:11:22:33:44:55'));
        await tester.pumpAndSettle();
        expect(printed.single, containsPair('epc', codes.last));
        expect(printed.single, containsPair('gross_qty', 60.0));
        expect(printed.single, containsPair('tare_kg', 1.0));
        expect(printed.single, containsPair('progress_qty', 1500.0));
        expect(writes, 0);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await tester.longPress(row);
        await tester.pump();
        await tester.longPress(row);
        await tester.pump();
        expect(previews, 2);
        pending.complete(_json({'available': false, 'denial_reason': 'source_not_free'}));
        await tester.pumpAndSettle();
        final reopen = find.byKey(const ValueKey('worker-reactivate-completed-work'));
        expect(tester.widget<FilledButton>(reopen).onPressed, isNull);
        await tester.tap(find.text('Kesim tafsilotlari va QR'));
        await tester.pumpAndSettle();
        expect(find.byType(RawSplitDetailsSheet), findsOneWidget);
        if (stage == 'small') {
          await tester.ensureVisible(cards.first);
          await tester.longPress(cards.first);
        } else {
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          await tester.longPress(row);
        }
        await tester.pumpAndSettle();
        await tester.tap(reopen);
        await tester.pumpAndSettle();
        expect(writes, 0);
        expect(refreshes, 0);
        await tester.tap(find.byKey(const ValueKey('worker-reactivate-confirm')));
        await tester.pumpAndSettle();
        expect(writes, 1);
        expect(refreshes, 1);
        expect(find.byType(RawSplitDetailsSheet), findsNothing);
        expect(row, findsOneWidget);
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpWidget(const SizedBox.shrink());
      }, () => MockClient((request) async {
        expect(request.url.path, '/v1/mobile/preparation/cutting/correction');
        final body = jsonDecode(request.body) as Map;
        if (body.containsKey('target')) {
          writes++;
          expect(body, {...selector, 'target': target});
          return _json({'applied': true});
        }
        expect(body, selector);
        previews++;
        if (previews == 2) return pending.future;
        return _json({'available': true, 'target': target});
      }));
    });
  }

  test('daily totals keep exact kg and do not report partial metres', () {
    final result = RawSplitResult.fromJson(_result);
    final missingLength = RawSplitResult.fromJson({
      ..._result,
      'id': 'another',
      'outputs': [
        for (final roll in _result['outputs'] as List)
          {...roll as Map, 'length_m': null},
      ],
    });
    final totals = splitDailyTotals([result, missingLength]);
    expect(totals.rolls, 4);
    expect(totals.metres, isNull);
    expect(rawSplitDisplayUnits(totals.netKg), '196');
    expect(rawSplitDisplayUnits(totals.wasteKg), '4');
  });

  testWidgets('standalone cutter keeps their existing drawer', (tester) async {
    await http.runWithClient(() async {
      await tester.pumpWidget(const MaterialApp(
        locale: Locale('uz'),
        localizationsDelegates: [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: RawMaterialSplitScreen(),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.menu));
      await tester.pumpAndSettle();
      expect(find.text('Rezka tarixi'), findsOneWidget);
      expect(find.text('Kunlik ish'), findsNothing);
    },
        () => MockClient((request) async => _json({
              'warehouses': ['Raw W'],
              'history': []
            })));
  });

  for (final (stage, label, direct, planned) in [
    ('large', 'Katta Rezka', false, false),
    ('large', 'Katta Rezka', true, false),
    ('large', 'Katta Rezka', true, true),
    ('large', 'Katta Rezka', false, true),
    ('small', 'Kichik Rezka', false, true),
    ('small', 'Kichik Rezka', false, false),
  ]) {
    testWidgets('$label shows roll queue details and scans from sheet or FAB (direct=$direct, planned=$planned)',
        (tester) async {
      AppSession.instance.profile = _preparationWorker;
      final lookups = <String>[];
      var blocked = true;
      Map<String, dynamic>? completed;
      var starts = 0;
      var saves = 0;
      const startedAt = '2026-12-16T05:00:00Z';
      const printer = MethodChannel('accord/bluetooth_printer');
      var printed = 0;
      var failSecondLabel = stage == 'small';
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(printer,
          (call) async {
        if (call.method == 'printLabel') {
          if (failSecondLabel && printed == 1) {
            failSecondLabel = false;
            return {'ok': false, 'status': 'failed'};
          }
          printed++;
        }
        return {'ok': true, 'status': 'done'};
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(printer, null));
      final large = stage == 'large';
      const lane = {'code': '0126', 'width_mm': '400'};
      final roll = {
        ..._source,
        'width_mm': large ? '2000' : '1200',
        'length_m': '4750.000000',
        'lanes': List.filled(large ? 5 : 3, lane),
      };
      await http.runWithClient(() async {
        await tester.pumpWidget(const MaterialApp(
          locale: Locale('uz'),
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: PreparationWorkerWorkspace(),
        ));
        await tester.pumpAndSettle();
        expect(find.byType(ProductionSequenceRow), findsNWidgets(2));
        expect(lookups, isEmpty);
        expect(find.byIcon(Icons.content_cut), findsNothing);
        expect(find.byIcon(Icons.calculate_outlined), findsNWidgets(2));
        expect(find.textContaining('Ombor:'), findsNothing);
        await tester.tap(find.byKey(const ValueKey('app-primary-navigation-button')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Ombor tanlash'));
        await tester.pumpAndSettle();
        expect(find.text('Tayyor rulonlar ombori'), findsOneWidget);
        await tester.tap(find.text('Raw W'));
        await tester.pumpAndSettle();
        expect(find.byType(ProductionSequenceRow), findsOneWidget);
        expect(find.textContaining('Ombor:'), findsNothing);
        await tester.tap(find.byType(ProductionSequenceRow));
        await tester.pumpAndSettle();
        expect(find.text('Apparat biriktirilmagan'), findsOneWidget);
        expect(find.byType(RawSplitCutPlan), findsNothing);
        expect(find.byType(ProductionQuickScannerPanel), findsNothing);
        await tester.tap(find.byType(WorkerOrderDetailCloseButton));
        await tester.pumpAndSettle();
        expect(lookups, ['parent']);
        blocked = false;
        lookups.clear();
        await tester.enterText(find.byType(EditableText), 'parent');
        await tester.pumpAndSettle();
        expect(find.byType(ProductionSequenceRow), findsOneWidget);
        await tester.tap(find.byType(ProductionSequenceRow));
        await tester.pumpAndSettle();
        expect(find.byType(RawMaterialScanDialog), findsNothing);
        expect(find.byType(WorkerOrderDetailViewport), findsOneWidget);
        expect(find.descendant(
          of: find.byType(WorkerOrderDetailHeader),
          matching: find.text('parent'),
        ), findsOneWidget);
        final scanner = find.byType(ProductionQuickScannerPanel);
        expect(scanner.hitTestable(), findsOneWidget);
        expect(find.text('Boshlash'), findsNothing);
        expect(find.text('Tugatish'), findsNothing);
        final scannerToggle = find.byKey(
          const ValueKey('production-quick-scanner-manual-toggle'),
        );
        final inlineManual = find.byKey(
          const ValueKey('production-quick-scanner-manual'),
        );
        final sheetScroll = find.descendant(
          of: find.byType(WorkerOrderDetailList),
          matching: find.byType(Scrollable),
        ).first;
        final cutPlan = find.byType(RawSplitCutPlan);
        Finder inCutPlan(String label) =>
            find.descendant(of: cutPlan, matching: find.text(label));
        final firstRoll = inCutPlan('1-rulon');
        await tester.scrollUntilVisible(
          firstRoll, 100, scrollable: sheetScroll,
        );
        final rollSize = find.text('100 kg · 4750 m');
        final outputCount = find.text(planned && direct
            ? '5 ta kadr · 5 ta rulon'
            : large
                ? '5 ta kadr · 2 ta rulon'
                : '3 ta kadr · 3 ta rulon');
        expect(rollSize, findsOneWidget);
        expect(outputCount, findsOneWidget);
        expect(tester.getTopLeft(rollSize).dy, tester.getTopLeft(outputCount).dy);
        expect(find.byType(RawSplitCutPlan), findsOneWidget);
        expect(firstRoll, findsOneWidget);
        await tester.scrollUntilVisible(find.byType(WorkerOrderDetailHeader), -100,
            scrollable: sheetScroll);
        await tester.pumpAndSettle();
        expect(scannerToggle.hitTestable(), findsOneWidget);
        expect(lookups, ['parent']);
        await tester.tap(scannerToggle);
        await tester.pumpAndSettle();
        await tester.ensureVisible(inlineManual);
        await tester.enterText(inlineManual, 'second');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        expect(find.text('QR kod tanlangan rulonga mos emas.'), findsOneWidget);
        expect(scanner, findsOneWidget);
        expect(lookups, ['parent']);
        await tester.enterText(inlineManual, 'https://example.test/qr?barcode=PARENT');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        expect(scanner, findsNothing);
        expect(find.byType(WorkerOrderDetailViewport), findsOneWidget);
        expect(find.text('Tugatish'), findsNothing);
        expect(find.text('Saqlash va chop etish'), findsNothing);
        expect(starts, 0);
        expect(find.text('Boshlash').hitTestable(), findsOneWidget);
        if (!large) {
          await tester.tap(find.byType(WorkerOrderDetailCloseButton));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('app-primary-navigation-button')));
          await tester.pumpAndSettle();
          await tester.tap(find.text('QR scan qilish'));
          await tester.pumpAndSettle();
          await tester.enterText(find.descendant(
            of: find.byType(RawMaterialScanDialog),
            matching: find.byType(TextField),
          ), 'parent');
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await tester.pumpAndSettle();
          expect(scanner, findsNothing);
          expect(starts, 0);
        }
        final modeSwitch = find.byKey(const ValueKey('rezka-direct-switch'));
        SwitchListTile toggle() => tester.widget<SwitchListTile>(modeSwitch);
        if (planned) {
          expect(find.text('Master tomonidan belgilangan'), findsOneWidget);
          expect(find.byIcon(Icons.lock_outline_rounded), findsOneWidget);
          expect(toggle().onChanged, isNull);
          expect(toggle().value, direct || !large);
          await tester.tap(modeSwitch, warnIfMissed: false);
          await tester.pumpAndSettle();
          expect(toggle().value, direct || !large);
          expect(outputCount, findsOneWidget);
        } else if (large) {
          expect(toggle().onChanged, isNotNull);
          expect(toggle().value, isFalse);
          expect(find.text('Master tomonidan belgilangan'), findsNothing);
          expect(find.text('Ikkiga bo‘lish'), findsOneWidget);
          await tester.tap(find.text('Birdan kadrlarga bo‘lish'));
          await tester.pumpAndSettle();
          expect(toggle().value, isTrue);
          expect(find.text('5 ta kadr · 5 ta rulon'), findsOneWidget);
          if (!direct) {
            await tester.tap(modeSwitch);
            await tester.pumpAndSettle();
            expect(toggle().value, isFalse);
            expect(outputCount, findsOneWidget);
          }
        } else {
          expect(modeSwitch, findsNothing);
          expect(find.text('Ikkiga bo‘lish'), findsNothing);
        }
        await tester.tap(find.text('Boshlash'));
        await tester.pumpAndSettle();
        expect(starts, 1);
        expect(modeSwitch, findsNothing);
        final detailsCard = find.ancestor(
          of: find.byType(RawSplitCutPlan),
          matching: find.byType(WorkerOrderDetailCard),
        );
        expect(detailsCard, findsOneWidget);
        expect(find.byType(WorkerOrderDetailCard), findsOneWidget);
        expect(
          find.descendant(of: detailsCard, matching: find.text('Ombor')),
          findsOneWidget,
        );
        final detach = find.text('Rulonni yechish');
        final complete = find.text('Tugatish');
        await tester.scrollUntilVisible(detach, 100, scrollable: sheetScroll);
        await tester.pumpAndSettle();
        for (final action in [detach, complete]) {
          expect(tester.getTopLeft(action).dy,
              greaterThan(tester.getBottomLeft(detailsCard).dy));
        }
        expect(find.text('Boshlash'), findsNothing);
        expect(find.text('Saqlash va chop etish'), findsNothing);
        await tester.scrollUntilVisible(find.byType(WorkerOrderDetailHeader), -100,
            scrollable: sheetScroll);
        await tester.pumpAndSettle();
        await tester.tap(find.byType(WorkerOrderDetailCloseButton));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(ProductionSequenceRow));
        await tester.pumpAndSettle();
        expect(scanner, findsNothing);
        await tester.scrollUntilVisible(detach, 100, scrollable: sheetScroll);
        await tester.pumpAndSettle();
        await tester.tap(detach);
        await tester.pumpAndSettle();
        expect(starts, 1);
        expect(saves, 0);
        final save = find.text('Saqlash va chop etish');
        final count = direct ? 5 : large ? 2 : 3;
        expect(find.widgetWithText(TextField, 'Eni (mm)'), findsNWidgets(count));
        Finder metric(int i, String name) => find.byKey(ValueKey('rezka-frame-$i-$name'));
        Future<void> measure({required bool partial}) async {
          for (var i = 0; i < count; i++) {
            if (partial) {
              await tester.enterText(metric(i, 'meter'), '1000');
            } else {
              expect(tester.widget<TextFormField>(metric(i, 'meter')).controller!.text, '3750');
            }
            await tester.enterText(metric(i, 'bobina'), '1');
            await tester.enterText(metric(i, 'kg'),
                partial ? (direct ? '7' : large ? '16' : '11') : (direct ? '14.8' : large ? '35.5' : '24'));
            if (large) {
              await tester.enterText(metric(i, 'diameter'), '225');
            } else {
              expect(metric(i, 'diameter'), findsNothing);
            }
          }
          await tester.pumpAndSettle();
        }
        await measure(partial: true);
        expect(find.widgetWithText(TextField, 'Atxot (kg) *'), findsNothing);
        expect(find.textContaining('Qoldiq: 3750 m · 70 kg'), findsOneWidget);
        await tester.ensureVisible(find.byType(CheckboxListTile));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(CheckboxListTile));
        await tester.pumpAndSettle();
        await tester.ensureVisible(save);
        await tester.pumpAndSettle();
        await tester.tap(save);
        await tester.pumpAndSettle();
        tester.widget<ServerPickerPage>(find.byType(ServerPickerPage))
            .onSelectBluetooth(const BluetoothPrinterProfile(
                name: 'XP-P323B', address: '00:11:22:33:44:55'));
        await tester.pumpAndSettle();
        if (!large) {
          expect(saves, 1);
          expect(printed, 1);
          await tester.tap(find.text('Chop etishni davom ettirish'));
          await tester.pumpAndSettle();
        }
        expect(saves, 1);
        expect(printed, count);
        expect(find.text('Davom ettirish'), findsOneWidget);
        expect(scanner, findsNothing);
        await tester.tap(find.byType(WorkerOrderDetailCloseButton));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(ProductionSequenceRow));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Davom ettirish'));
        await tester.pumpAndSettle();
        expect(starts, 2);
        await tester.scrollUntilVisible(complete, 100, scrollable: sheetScroll);
        await tester.pumpAndSettle();
        await tester.tap(complete);
        await tester.pumpAndSettle();
        await measure(partial: false);
        await tester.enterText(find.widgetWithText(TextField, 'Atxot (kg) *'), '1');
        await tester.pumpAndSettle();
        expect(find.textContaining('Hisob teng ✓'), findsOneWidget);
        await tester.ensureVisible(find.byType(CheckboxListTile));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(CheckboxListTile));
        await tester.pumpAndSettle();
        await tester.ensureVisible(save);
        await tester.pumpAndSettle();
        await tester.tap(save);
        await tester.pumpAndSettle();
        expect(saves, 2);
        expect(printed, count * 2);
        expect(find.byType(WorkerOrderDetailViewport), findsNothing);
        lookups.clear();
        expect(find.byType(AparatchiDock), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('app-primary-navigation-button')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('QR scan qilish'));
        await tester.pumpAndSettle();
        final manual = find.descendant(
          of: find.byType(RawMaterialScanDialog),
          matching: find.byType(TextField),
        );
        await tester.enterText(manual, 'second');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        expect(lookups, ['second']);
        expect(find.text('Apparat biriktirilmagan'), findsOneWidget);
        expect(find.byType(RawSplitCutPlan), findsNothing);
        await tester.tap(find.byType(WorkerOrderDetailCloseButton));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Tugallangan'));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(ProductionSequenceRow));
        await tester.pumpAndSettle();
        expect(find.text('Kesim natijasi'), findsOneWidget);
        expect(find.text('Rulonlarning QR kodlari'), findsNothing);
        expect(find.text('3 daq 5 son'), findsOneWidget);
        expect(find.text('Kesish usuli'), findsOneWidget);
        final report = find.byType(RawSplitDetailsSheet);
        expect(find.descendant(
          of: report,
          matching: find.text(direct ? 'Birdan kadrlarga bo‘lish' :
              large ? 'Ikkiga bo‘lish' : 'Kichik Rezka'),
        ), findsOneWidget);
        expect(find.descendant(
          of: report,
          matching: find.text(direct ? '400 · 800 · 1200 · 1600 mm' :
              large ? '800 mm' : '400 · 800 mm'),
        ), findsOneWidget);
        expect(lookups, ['second']);
        final lastCard = find.byType(WorkerOrderDetailCard).last;
        await tester.ensureVisible(lastCard);
        await tester.tap(lastCard);
        await tester.pumpAndSettle();
        final repeat = find.text('Qayta chop etish');
        await tester.ensureVisible(repeat);
        final printCount = printed;
        await tester.tap(repeat);
        await tester.pumpAndSettle();
        expect(printed, printCount + 1);
        expect(saves, 2);
      }, () => MockClient((request) async {
        if (request.method == 'POST') {
          final body = jsonDecode(request.body) as Map;
          expect(body['source_barcode'], 'parent');
          expect(body['expected_revision'], roll['revision']);
          expect(body['guided_apparatus_id'], stage);
          if (request.url.path.endsWith('/start')) {
            expect(body['resume'] == true, starts > 0);
            expect(body['cut_mode'], direct ? 'direct' : large ? 'halves' : 'small');
            starts++;
            expect(body['stock_id'], 'parent');
            return _json({'stock_id': 'parent', 'started_at': startedAt});
          }
          expect(request.url.path, '/v1/mobile/raw-material-split/split');
          saves++;
          final outputs = body['outputs'] as List;
          expect(outputs, hasLength(direct ? 5 : large ? 2 : 3));
          if (direct) {
            expect(outputs.every((o) => o['order_id'] == '0126' && o['width_mm'] == '400.000000'), isTrue);
          }
          final partial = saves == 1;
          expect(body['detach'] == true, partial);
          expect(body['expected_kg'], roll['kg']);
          for (final output in outputs) {
            expect(output['diameter_mm'], large ? '225.000000' : null);
          }
          expect(body['waste_kg'], partial ? '0.000000' : '1.000000');
          completed = {
            ..._result,
            'duration_seconds': 185,
            'cut_mode': direct ? 'direct' : large ? 'halves' : 'small',
            'cut_positions_mm': direct ? ['400', '800', '1200', '1600'] :
                large ? ['800'] : ['400', '800'],
            'source': {...roll},
            'source_kg': partial ? '30' : '70',
            if (partial) 'remaining_kg': '70',
            if (partial) 'remaining_length_m': '3750',
            'waste_kg': partial ? '0' : '1',
            'output_kg': partial ? '30' : '69',
            'outputs': [
              for (final (i, output) in outputs.indexed)
                {..._source, ...output as Map, 'stock_id': 'child$i',
                  'barcode': '30000000000000000000000$i'},
            ],
          };
          if (partial) {
            roll.addAll({'kg': '70', 'length_m': '3750', 'revision': '2.000000'});
          }
          return _json(completed!);
        }
        expect(request.method, 'GET');
        switch (request.url.path) {
          case '/v1/mobile/preparation/worker-apparatus':
            return _json({'apparatus': stage});
          case '/v1/mobile/raw-material-split/snapshot':
            return _json({
              'warehouses': ['Raw W', 'Other W'],
              'queue': [
                if (saves < 2) {...roll, 'paused': saves == 1 && starts == 1, if (starts > 0) 'started_at': startedAt},
                {..._source, 'stock_id': 'second', 'barcode': 'second', 'warehouse': 'Other W'},
              ],
              'history': [if (completed != null) completed],
            });
          case '/v1/mobile/raw-material-split/source':
            lookups.add(request.url.queryParameters['barcode']!);
            if (lookups.last == 'parent' && !blocked) {
              final directCut = {
                'apparatus_id': stage, 'stage': stage, 'mode': 'direct',
                'trim_mm': '0', 'cut_positions_mm': ['400', '800', '1200', '1600'],
                'outputs': List.filled(5, {'width_mm': '400', 'order_id': '0126', 'lanes': [lane]}),
              };
              return _json({
                ...roll,
                'paused': saves == 1 && starts == 1,
                'diameter_enabled': large,
                if (starts > 0) 'started_at': startedAt,
                'guidance': {
                  'status': 'ready',
                  'master_planned': planned,
                  if (large && !planned && starts == 0) 'alternative_cut': directCut,
                  'cut': direct && (planned || starts > 0) ? directCut : {
                    'mode': large ? 'halves' : 'small',
                    'apparatus_id': stage,
                    'stage': stage,
                    'trim_mm': '0',
                    'cut_positions_mm': large ? ['800'] : ['400', '800'],
                    'outputs': large
                        ? [
                            {'width_mm': '800', 'lanes': [lane, lane]},
                            {'width_mm': '1200', 'lanes': [lane, lane, lane]},
                          ]
                        : List.filled(3, {
                            'width_mm': '400',
                            'order_id': '0126',
                            'lanes': [lane],
                          }),
                  },
                },
              });
            }
            return _json({...roll, 'barcode': lookups.last, 'guidance': {
              'status': 'blocked', 'message': 'Apparat biriktirilmagan',
            }});
          case '/v1/mobile/preparation/production/notes/scan':
            return _json({'notes': []});
          default:
            throw StateError(request.url.toString());
        }
      }));
    });
  }

  testWidgets('Master-assigned Metalayzer opens the same worker page and scans from FAB',
      (tester) async {
    AppSession.instance.profile = _preparationWorker;
    var scanned = false;
    await http.runWithClient(() async {
      await tester.pumpWidget(const MaterialApp(
        locale: Locale('uz'),
        localizationsDelegates: [
          AppLocalizations.delegate, GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate, GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: PreparationWorkerWorkspace(),
      ));
      await tester.pumpAndSettle();
      expect(find.byType(RawMaterialSplitScreen), findsOneWidget);
      expect(find.text('Metalayzer №2'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('app-primary-navigation-button')));
      await tester.pumpAndSettle();
      expect(find.text('Ombor tanlash'), findsOneWidget);
      expect(find.text('Rezka tarixi'), findsNothing);
      await tester.tap(find.text('QR scan qilish'));
      await tester.pumpAndSettle();
      await tester.enterText(find.descendant(
        of: find.byType(RawMaterialScanDialog), matching: find.byType(TextField),
      ), 'marked');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(scanned, isTrue);
      expect(find.text('Metalayzer bo‘ldi'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Metalayzer bo‘ldi'), findsNothing);
      expect(find.text('17.5 m'), findsOneWidget);
    }, () => MockClient((request) async {
      expect(request.method, 'GET');
      switch (request.url.path) {
        case '/v1/mobile/preparation/worker-apparatus':
          return _json({'apparatus':'metalayzer'});
        case '/v1/mobile/raw-material-split/snapshot':
          return _json({
            'apparatus':'metalayzer','apparatus_name':'Metalayzer №2',
            'warehouses':['Raw W'],'queue':[],'history':[],
          });
        case '/v1/mobile/metalayzer/material':
          scanned = true;
          expect(request.url.queryParameters['barcode'], 'marked');
          return _json({'stock_id':'m2','barcode':'marked','item_code':'PET',
            'warehouse':'Raw W','qty':17.5,'uom':'m','is_metalayzer':true});
        default:
          fail('Unexpected request ${request.url}');
      }
    }));
  });

  testWidgets('Metalayzer reuses the worker queue, scan sheet and completion delta',
      (tester) async {
    AppSession.instance.profile = _preparationWorker;
    final events = StreamController<RawSplitSnapshot>.broadcast();
    late RawSplitSnapshot baseline;
    var reads = 0, writes = 0, starts = 0;
    const row = {
      'revision':'v1', 'apparatus_id':'metal-1', 'stock_id': 'm1', 'barcode': 'metal-qr', 'item_code': 'PET',
      'item_name': 'PET roll', 'warehouse': 'Raw W', 'qty': 17.5,
      'uom': 'kg', 'is_metalayzer': false,
    };
    final marked = {...row, 'id': 'm1', 'is_metalayzer': true};
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(
        locale: const Locale('uz'),
        localizationsDelegates: const [
          AppLocalizations.delegate, GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate, GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: RawMaterialSplitScreen(apparatusLabel: 'Metalayzer',
          liveEventsLoader: (snapshot) {
            baseline = snapshot;
            return events.stream;
          },
        ),
      ));
      await tester.pumpAndSettle();
      expect(events.hasListener, isTrue);
      expect(find.byType(ProductionSequenceRow), findsOneWidget);
      expect(find.byTooltip('Printer tanlash'), findsNothing);
      await tester.tap(find.byType(ProductionSequenceRow));
      await tester.pumpAndSettle();
      expect(find.byType(ProductionQuickScannerPanel), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('production-quick-scanner-manual-toggle')));
      await tester.pumpAndSettle();
      final manual = find.byKey(const ValueKey('production-quick-scanner-manual'));
      for (final code in ['other', 'metal-qr']) {
        await tester.enterText(manual, code);
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        if (code == 'other') {
          expect(find.text('QR kod tanlangan rulonga mos emas.'), findsOneWidget);
        }
      }
      expect(find.text('Boshlash'), findsOneWidget);
      expect(find.text('Tugatish'), findsNothing);
      for (final blocked in [true, false]) {
        baseline = baseline.applyLiveEvent({
          'type':'state_delta','protocol':'state_delta_v2','epoch':'test',
          'scope':'metal','base_rev':baseline.revision,'rev':baseline.revision + 1,
          'patch':{'queue':{'remove':[], 'upsert':{
            'm1':{...row, 'queue_blocked':blocked},
          }}},
        });
        events.add(baseline);
        await tester.pumpAndSettle();
        expect(find.text('Avval navbat boshidagi rulonni tugating.'),
            blocked ? findsOneWidget : findsNothing);
        expect(find.text('Boshlash').hitTestable(),
            blocked ? findsNothing : findsOneWidget);
        expect(writes, 0);
      }
      await tester.tap(find.text('Boshlash'));
      await tester.pumpAndSettle();
      expect(starts,1);
      expect(writes,0);
      expect(find.text('Boshlashni bekor qilish'),findsOneWidget);
      await tester.tap(find.text('Tugatish'));
      await tester.pumpAndSettle();
      expect(writes, 1);
      events.add(baseline.applyLiveEvent({
        'type':'state_delta','protocol':'state_delta_v2','epoch':'test',
        'scope':'metal','base_rev':3,'rev':4,
        'patch':{
          'queue':{'remove':['m1'],'upsert':{}},
          'history':{'remove':[],'upsert':{'m1':marked}},
          'sequences':{'remove':[],'upsert':{'queue':[],'history':['m1']}},
        },
      }));
      await tester.pumpAndSettle();
      expect(reads, 1);
      expect(find.text('Metalayzer bo‘ldi'), findsOneWidget);
      expect(find.byType(ProductionQuickScannerPanel), findsNothing);
      Navigator.of(tester.element(find.byType(WorkerOrderDetailList))).pop();
      await tester.pumpAndSettle();
      expect(find.byType(ProductionSequenceRow), findsNothing);
      await tester.tap(find.byType(Tab).last);
      await tester.pumpAndSettle();
      expect(find.byType(ProductionSequenceRow), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      unawaited(events.close());
    }, () => MockClient((request) async {
      switch (request.url.path) {
        case '/v1/mobile/raw-material-split/snapshot':
          reads++;
          return http.Response(jsonEncode({
            'epoch':'test','rev':1,'scope':'metal','apparatus':'metalayzer',
            'warehouses':['Raw W'],'queue':[row],'history':[],
          }), 200);
        case '/v1/mobile/metalayzer/material':
          expect(request.url.queryParameters['barcode'], 'metal-qr');
          return http.Response(jsonEncode({...(writes == 0 ? row : marked),'work':{'revision':'v1','apparatus_id':'metal-1'}}), 200);
        case '/v1/mobile/raw-material-split/start':
          starts++;
          expect(jsonDecode(request.body), {'stock_id':'m1','source_barcode':'metal-qr',
            'expected_revision':'v1','guided_apparatus_id':'metal-1'});
          return http.Response(jsonEncode({'stock_id':'m1','started_at':'2026-12-10T10:00:00Z'}),200);
        case '/v1/mobile/metalayzer/complete':
          expect(request.method, 'POST');
          expect(jsonDecode(request.body), {'barcode':'metal-qr','expected_revision':'v1'});
          writes++;
          return http.Response(jsonEncode(marked), 200);
        default:
          fail('Unexpected request ${request.url}');
      }
    }));
  });

  testWidgets('FAB watches a scanned roll beyond the first ten until the sheet closes',
      (tester) async {
    AppSession.instance.profile = _preparationWorker;
    final list = StreamController<RawSplitSnapshot>.broadcast();
    final scan = StreamController<RawSplitSnapshot>.broadcast();
    late RawSplitSnapshot focused;
    var listReads = 0, scanReads = 0, sourceReads = 0;
    String? mode;
    var paused = false;
    var resumes = 0;
    var blocked = false;
    const lane = {'code': '0126', 'width_mm': '400'};
    Map<String, Object?> row() => {
      ..._source, 'width_mm': '2000', 'length_m': '4750',
      'revision': mode ?? 'auto', 'rezka_plan': mode,
      'queue_blocked': blocked,
      if (paused) ...{
        'paused': true, 'started_at': '2026-12-16T05:00:00Z',
        'length_m': '3750', 'kg': '70',
      },
      'lanes': List.filled(5, lane),
    };
    Map<String, Object> cut(bool direct) => {
      'apparatus_id': 'large', 'stage': 'large',
      'mode': direct ? 'direct' : 'halves', 'trim_mm': '0',
      'cut_positions_mm': direct ? ['400','800','1200','1600'] : ['800'],
      'outputs': [
        for (final n in direct ? [1,1,1,1,1] : [2,3])
          {'width_mm': '${n * 400}', 'lanes': List.filled(n, lane)},
      ],
    };
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(
        locale: const Locale('uz'),
        localizationsDelegates: const [
          AppLocalizations.delegate, GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate, GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: RawMaterialSplitScreen(apparatusLabel: 'Katta Rezka',
          liveEventsLoader: (snapshot) {
            if (snapshot.scope == 'list') return list.stream;
            focused = snapshot;
            return scan.stream;
          },
        ),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('app-primary-navigation-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('QR scan qilish'));
      await tester.pumpAndSettle();
      await tester.enterText(find.descendant(
        of: find.byType(RawMaterialScanDialog), matching: find.byType(TextField),
      ), 'parent');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      SwitchListTile toggle() => tester.widget(find.byKey(const ValueKey('rezka-direct-switch')));
      expect(toggle().onChanged, isNotNull);
      expect(list.hasListener, isTrue);
      expect(scan.hasListener, isTrue);
      expect(sourceReads, 1);
      Future<void> plan(String? next, {bool other = false}) async {
        if (!other) mode = next;
        focused = focused.applyLiveEvent({
          'type': 'state_delta', 'protocol': 'state_delta_v2',
          'epoch': 'test', 'scope': 'scan',
          'base_rev': focused.revision, 'rev': focused.revision + 1,
          'patch': {
            'queue': {
              'remove': [],
              'upsert': {
                if (other)
                  'parent-2': {...row(), 'barcode': 'parent-2', 'stock_id': 'parent-2',
                    'revision': 'changed', 'rezka_plan': next}
                else
                  'parent': row(),
              },
            },
          },
        });
        scan.add(focused);
        await tester.pumpAndSettle();
      }
      await plan('direct', other: true);
      expect(sourceReads, 1);
      expect(toggle().onChanged, isNotNull);
      await plan('direct');
      expect(toggle().value, isTrue);
      expect(toggle().onChanged, isNull);
      expect(find.text('5 ta kadr · 5 ta rulon'), findsOneWidget);
      await plan('halves');
      expect(toggle().value, isFalse);
      expect(toggle().onChanged, isNull);
      expect(find.text('5 ta kadr · 2 ta rulon'), findsOneWidget);
      await plan(null);
      expect(toggle().onChanged, isNotNull);
      expect(find.text('Boshlash'), findsOneWidget);
      expect(sourceReads, 4);
      blocked = true;
      await plan(null);
      expect(find.text('Boshlash'), findsNothing);
      expect(find.text('Avval navbat boshidagi rulonni tugating.'), findsOneWidget);
      blocked = false;
      await plan(null);
      expect(find.text('Boshlash'), findsOneWidget);
      expect(sourceReads, 4);
      paused = true;
      await plan('halves');
      expect(find.text('Davom ettirish'), findsOneWidget);
      expect(toggle().value, isFalse);
      await plan('direct');
      expect(toggle().value, isTrue);
      expect(toggle().onChanged, isNull);
      expect(find.text('5 ta kadr · 5 ta rulon'), findsOneWidget);
      expect(find.textContaining('Qoldiq'), findsWidgets);
      await tester.tap(find.text('Davom ettirish'));
      await tester.pumpAndSettle();
      expect(resumes, 1);
      await tester.tap(find.byType(WorkerOrderDetailCloseButton));
      await tester.pumpAndSettle();
      expect(scan.hasListener, isFalse);
      expect(list.hasListener, isTrue);
      expect(listReads, 1);
      expect(scanReads, 1);
      await tester.pumpWidget(const SizedBox.shrink());
      unawaited(list.close());
      unawaited(scan.close());
      await tester.pump();
    }, () => MockClient((request) async {
      final query = request.url.queryParameters;
      if (request.url.path.endsWith('/start')) {
        final body = jsonDecode(request.body) as Map;
        expect(body['resume'], true);
        expect(body['expected_revision'], 'direct');
        expect(body['cut_mode'], 'direct');
        resumes++;
        return _json({'stock_id':'parent', 'started_at':'2026-12-16T05:05:00Z'});
      }
      if (request.url.path.endsWith('/source')) {
        sourceReads++;
        expect(query['barcode'], 'parent');
        return _json({...row(), 'guidance': {
          'status': 'ready', 'master_planned': mode != null,
          'cut': cut(mode == 'direct'),
          if (mode == null) 'alternative_cut': cut(true),
        }});
      }
      if (request.url.path.endsWith('/notes/scan')) return _json({'notes': []});
      expect(request.url.path, '/v1/mobile/raw-material-split/snapshot');
      final filtered = query.containsKey('queue_search');
      if (filtered) {
        scanReads++;
        expect(query, {'queue_limit': '0', 'queue_search': 'parent'});
      } else {
        listReads++;
        expect(query['queue_limit'], '10');
      }
      return _json({
        'epoch': 'test', 'scope': filtered ? 'scan' : 'list', 'rev': 1,
        'warehouses': ['Raw W'], 'history': [],
        'queue': filtered ? [
          {...row(), 'stock_id': 'parent-2', 'barcode': 'parent-2'},
          row(),
        ] : [
          for (var i = 0; i < 10; i++)
            {..._source, 'stock_id': 'other-$i', 'barcode': 'other-$i'},
        ],
      });
    }));
  });

  testWidgets('split live retries a cold outage and stops after access is denied',
      (tester) async {
    AppSession.instance.profile = _preparationWorker;
    var reads = 0;
    await http.runWithClient(() async {
      await tester.pumpWidget(const MaterialApp(
        locale: Locale('uz'),
        localizationsDelegates: [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: RawMaterialSplitScreen(apparatusLabel: 'Katta Rezka'),
      ));
      await tester.pump();
      expect(reads, 1);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(reads, 2);
      expect(find.text('Rezka omborlarini ko‘rishga ruxsat yo‘q.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 35));
      expect(reads, 2);
    }, () => MockClient((request) async {
      reads++;
      return _json({'error': 'unavailable'}, reads == 1 ? 503 : 403);
    }));
  });

  for (final (stage, label) in [
    ('large', 'Katta Rezka'),
    ('small', 'Kichik Rezka'),
  ]) {
    testWidgets('$label applies deltas without reloading and resumes its cursor',
        (tester) async {
      AppSession.instance.profile = _preparationWorker;
      final paths = <String>[];
      var details = 0;
      final limits = <String?>[];
      final cursors = <int>[];
      final sockets = <StreamController<RawSplitSnapshot>>[];
      late RawSplitSnapshot current;
      await http.runWithClient(() async {
        await tester.pumpWidget(MaterialApp(
          locale: const Locale('uz'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: RawMaterialSplitScreen(
            apparatusLabel: label,
            liveEventsLoader: (snapshot) {
              current = snapshot;
              cursors.add(snapshot.revision);
              final socket = StreamController<RawSplitSnapshot>();
              sockets.add(socket);
              return socket.stream;
            },
          ),
        ));
        await tester.pumpAndSettle();
        expect(cursors, [1]);
        expect(find.text(label), findsOneWidget);
        expect(find.byType(ProductionSequenceRow), findsOneWidget);
        final event = {
          'type': 'state_delta', 'protocol': 'state_delta_v2',
          'epoch': 'test', 'scope': stage, 'base_rev': 1, 'rev': 2,
          'patch': {
            'queue': {
              'remove': ['parent'],
              'upsert': {for (final row in _result['outputs'] as List) row['stock_id'] as String: row},
            },
            'history': {'remove': [], 'upsert': {'split-result': _result}},
            'sequences': {
              'remove': [],
              'upsert': {'queue': ['child2', 'child1'], 'history': ['split-result']},
            },
          },
        };
        for (final bad in [
          {...event, 'epoch': 'old'},
          {...event, 'scope': 'someone-else'},
          {...event, 'base_rev': 0},
          {...event, 'patch': {'queue': {'remove': ['parent'], 'upsert': {}}}},
        ]) {
          expect(() => current.applyLiveEvent(bad), throwsA(isA<RawSplitResync>()));
        }
        expect(current.queue!.single.stockId, 'parent');
        final next = current.applyLiveEvent(event);
        expect(next.history.single.id, 'split-result');
        expect(next.queue!.map((row) => row.stockId), ['child2', 'child1']);
        sockets.single.add(next);
        await tester.pumpAndSettle();
        expect(find.byType(ProductionSequenceRow), findsNWidgets(2));
        final reordered = next.applyLiveEvent({
          ...event, 'base_rev': 2, 'rev': 3,
          'patch': {
            'sequences': {
              'remove': [],
              'upsert': {'queue': ['child1','child2']},
            },
          },
        });
        expect(reordered.queue!.first, same(next.queue!.last));
        sockets.single.add(reordered);
        await tester.pumpAndSettle();
        expect(tester.widget<ProductionSequenceRow>(find.byType(ProductionSequenceRow).first).identity,
            'split-child1');
        expect(paths.length, 1);
        await sockets.single.close();
        await tester.pump(const Duration(seconds: 2));
        await tester.pumpAndSettle();
        expect(cursors, [1, 3]);
        expect(current.applyLiveEvent({
          'type': 'state_ready', 'protocol': 'state_delta_v2',
          'epoch': 'test', 'scope': stage, 'recovered': true, 'rev': 3,
        }), same(current));
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump();
        expect(sockets.last.hasListener, isFalse);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pumpAndSettle();
        expect(cursors, [1, 3, 3]);
        expect(paths.length, 1);
        sockets.last.addError(const RawSplitResync());
        await tester.pump();
        await tester.pumpAndSettle();
        expect(paths, List.filled(2, '/v1/mobile/raw-material-split/snapshot'));
        expect(cursors, [1, 3, 3, 3]);
        expect(limits, ['10', '10']);
        await tester.tap(find.byType(ProductionSequenceRow));
        await tester.pumpAndSettle();
        expect(details, 1);
        expect(find.byType(WorkerOrderDetailViewport), findsOneWidget);
        sockets.last.add(current.applyLiveEvent({
          'type': 'state_delta', 'protocol': 'state_delta_v2',
          'epoch': 'test', 'scope': stage, 'base_rev': 3, 'rev': 4,
          'patch': {
            'queue': {
              'remove': [],
              'upsert': {
                'parent': {..._source, 'revision': '2', 'kg': '84'}
              },
            },
          },
        }));
        await tester.pumpAndSettle();
        expect(details, 2);
        expect(find.text('84 kg'), findsWidgets);
        expect(paths.length, 2);
        await tester.tap(find.byType(WorkerOrderDetailCloseButton));
        await tester.pumpAndSettle();
        expect(paths.length, 2);
        await tester.pumpWidget(const SizedBox.shrink());
        expect(sockets.last.hasListener, isFalse);
        for (final socket in sockets) {
          unawaited(socket.close());
        }
        await tester.pump();
      }, () => MockClient((request) async {
        if (request.url.path.endsWith('/source')) {
          details++;
          return _json({
            ..._source,
            if (details == 2) ...{'revision': '2', 'kg': '84'},
            'guidance': {'status': 'blocked', 'message': 'Tekshiruv'},
          });
        }
        limits.add(request.url.queryParameters['queue_limit']);
        paths.add(request.url.path);
        return _json({
          'epoch': 'test', 'scope': stage, 'rev': paths.length == 1 ? 1 : 3,
          'apparatus': stage, 'warehouses': ['Raw W'], 'history': [],
          'queue': [_source],
        });
      }));
    });

    testWidgets('$label opens daily work in the assigned workspace',
        (tester) async {
      AppSession.instance.profile = _preparationWorker;
      final today = productionToday();
      final previous = DateTime(today.year, today.month, today.day - 1);
      String day(DateTime value) => value.toIso8601String().split('T').first;
      final dates = <String>[];
      await http.runWithClient(() async {
        await tester.pumpWidget(const MaterialApp(
          locale: Locale('uz'),
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          onGenerateRoute: AppRouter.onGenerateRoute,
          home: PreparationWorkerWorkspace(),
        ));
        await tester.pumpAndSettle();
        expect(find.text(label), findsOneWidget);
        await tester.tap(find.byIcon(Icons.menu_rounded));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Kunlik ish'));
        await tester.pumpAndSettle();
        expect(find.byType(WorkerDailyWorkScreen), findsOneWidget);
        expect(dates, [day(today)]);
        expect(find.textContaining(label), findsWidgets);
        final rows = find.byType(GroupedInfoRow);
        expect(
          tester
              .widgetList<GroupedInfoRow>(rows)
              .map((r) => (r.label, r.value)),
          [
            ('Bo‘lingan rulonlar', '1'),
            ('Chiqqan rulonlar', '2'),
            ('Metraj', '2500 m'),
            ('Jami netto', '98 kg'),
            ('Jami chiqindi', '2 kg'),
          ],
        );
        final row = find.byKey(const ValueKey('daily-split-split-result'));
        await tester.ensureVisible(row);
        await tester.tap(row);
        await tester.pumpAndSettle();
        expect(find.text('Kesim natijasi'), findsOneWidget);
        expect(find.text('Rulonlarning QR kodlari'), findsOneWidget);
        expect(find.text('Barchasini qayta chop etish'), findsNothing);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();

        final calendar =
            find.widgetWithIcon(ListTile, Icons.calendar_month_rounded);
        await tester.ensureVisible(calendar);
        await tester.pumpAndSettle();
        await tester.tap(calendar);
        await tester.pumpAndSettle();
        expect(find.byType(CalendarDatePicker), findsOneWidget);
        tester
            .widget<CalendarDatePicker>(find.byType(CalendarDatePicker))
            .onDateChanged(previous);
        await tester.pumpAndSettle();
        final select = tester
            .element(find.byType(Dialog))
            .l10n
            .productionText('worker.action.select');
        await tester.tap(find.descendant(
            of: find.byType(Dialog), matching: find.text(select)));
        await tester.pumpAndSettle();
        expect(dates, [day(today), day(previous)]);
        expect(row, findsNothing);
        expect(
          tester
              .widget<GroupedInfoRow>(find.widgetWithText(
                GroupedInfoRow,
                'Chiqqan rulonlar',
              ))
              .value,
          '0',
        );
        expect(find.text('Tanlangan kunda rulon bo‘linmagan.'), findsOneWidget);
        await tester.tap(find.byIcon(Icons.menu));
        await tester.pumpAndSettle();
        expect(find.text('Rezka tarixi'), findsOneWidget);
        await tester.tap(find.descendant(
            of: find.byType(NavigationDrawer), matching: find.text('Profil')));
        await tester.pumpAndSettle();
        expect(find.byType(WorkerDailyWorkScreen), findsNothing);
      },
          () => MockClient((request) async {
                expect(request.method, 'GET');
                switch (request.url.path) {
                  case '/v1/mobile/preparation/worker-apparatus':
                    return _json({'apparatus': stage});
                  case '/v1/mobile/raw-material-split/snapshot':
                    return _json({
                      'warehouses': ['Raw W'],
                      'history': []
                    });
                  case '/v1/mobile/preparation/cutting/daily':
                    final date = request.url.queryParameters['date']!;
                    dates.add(date);
                    return _json({
                      'date': date,
                      'apparatus': stage,
                      'jobs': [],
                      'splits': [
                        if (date == day(today))
                          {..._result, 'created_at': '${date}T09:30:00+05:00'},
                      ],
                    });
                  default:
                    throw StateError('Unexpected request: ${request.url.path}');
                }
              }));
    });

    testWidgets('$label retries a rejected warehouse load', (tester) async {
      AppSession.instance.profile = _preparationWorker;
      var warehouseRequests = 0;
      await http.runWithClient(() async {
        await tester.pumpWidget(const MaterialApp(
          locale: Locale('uz'),
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: PreparationWorkerWorkspace(),
        ));
        await tester.pumpAndSettle();
        expect(find.text(label), findsOneWidget);
        expect(find.text('Rezka omborlarini ko‘rishga ruxsat yo‘q.'),
            findsOneWidget);
        expect(find.text('Omborlar yuklanmoqda'), findsNothing);

        await tester.tap(find.text('Qayta urinish'));
        await tester.pumpAndSettle();
        expect(warehouseRequests, 2);
        expect(find.text('$label №2'), findsOneWidget);
        expect(find.text('Ombor: Raw W'), findsNothing);
        expect(find.text('Qayta urinish'), findsNothing);
        await tester.tap(find.byKey(const ValueKey('app-primary-navigation-button')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Ombor tanlash'));
        await tester.pumpAndSettle();
        expect(find.text('Tayyor rulonlar ombori'), findsOneWidget);
        expect(find.text('Raw W'), findsOneWidget);
      }, () => MockClient((request) async {
        if (request.url.path == '/v1/mobile/preparation/worker-apparatus') {
          return _json({'apparatus': stage});
        }
        expect(request.url.path, '/v1/mobile/raw-material-split/snapshot');
        warehouseRequests++;
        return warehouseRequests == 1
            ? _json({'error': 'forbidden'}, 403)
            : _json({'warehouses': ['Raw W'], 'history': [], 'apparatus_name': '$label №2'});
      }));
    });
  }

  testWidgets('guided QR sets widths and prefills editable lengths',
      (tester) async {
    AppSession.instance.profile = _preparationWorker;
    tester.view.physicalSize = const Size(800, 1500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Map<String, Object> lane(String code, String width) =>
        {'code': code, 'width_mm': width};
    final a = <String, Object>{
      ...lane('0126', '505'),
      'order_id': 'zakaz-126',
      'astatka': {'after_m': '3000', 'metres': '1749.5'},
    };
    final b = lane('0183', '750');
    await http.runWithClient(() async {
      await tester.pumpWidget(const MaterialApp(
        locale: Locale('uz'),
        localizationsDelegates: [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: RawMaterialSplitScreen(),
      ));
      await tester.pumpAndSettle();
      Future<void> lookup(String code) async {
        final barcode = find.widgetWithText(TextField, 'Rulon QR / shtrix-kodi');
        await tester.ensureVisible(barcode);
        await tester.enterText(barcode, code);
        await tester.tap(find.byTooltip('Rulonni topish'));
        await tester.pumpAndSettle();
      }
      final widths = find.widgetWithText(TextField, 'Eni (mm)');
      final lengths = find.widgetWithText(TextField, 'Metraj (m)');
      final weights = find.widgetWithText(TextField, 'Og‘irlik (kg)');
      final bobinas = find.widgetWithText(TextField, 'Babina (kg)');
      Iterable<String> fieldValues(Finder fields) =>
          tester.widgetList<TextField>(fields).map((f) => f.controller!.text);
      final card = find.byType(RawSplitCutPlanCard);
      Finder inCard(String value) =>
          find.descendant(of: card, matching: find.text(value));
      await lookup('parent');
      expect(find.text('Katta Rezka · Keng apparat'), findsOneWidget);
      expect(find.text('Film · 2520 mm'), findsOneWidget);
      expect(inCard('Chapdan 1\u202f010 mm masofada kesing'), findsOneWidget);
      expect(inCard('0126 · 3000 m dan keyin'), findsOneWidget);
      expect(inCard('2 × 1749.5 m astatka'), findsOneWidget);
      expect(inCard('O‘lchovni birinchi kadrning chap chetidan boshlang.'),
          findsNothing);
      expect(inCard('Chet qirqimi jami · 10 mm'), findsOneWidget);
      expect(tester.getCenter(inCard('1010 mm')).dx,
          lessThan(tester.getCenter(inCard('1500 mm')).dx));
      expect(find.text('0126 · 2 × 505 mm'), findsOneWidget);
      expect(find.text('0183 · 2 × 750 mm'), findsOneWidget);
      expect(tester.widgetList<TextField>(widths).map((f) => f.controller!.text),
          ['1010', '1500']);
      expect(tester.widgetList<TextField>(widths).every((f) => f.readOnly), isTrue);
      expect(fieldValues(lengths), ['4750', '4750']);
      expect(tester.getTopLeft(lengths.first).dy,
          tester.getTopLeft(widths.first).dy);
      expect(tester.getTopLeft(weights.first).dy,
          tester.getTopLeft(bobinas.first).dy);
      expect(tester.getTopLeft(weights.first).dy,
          greaterThan(tester.getTopLeft(lengths.first).dy));
      expect(find.byTooltip('Rulonni olib tashlash'), findsNothing);
      final confirm = find.widgetWithText(CheckboxListTile,
          'Apparat va kadrlar mos. Kesim va o‘lchovlarni tasdiqlayman.');
      expect(tester.widget<CheckboxListTile>(confirm).value, isFalse);

      await lookup('left');
      expect(find.text('Kichik Rezka · Tor apparat'), findsOneWidget);
      expect(inCard('Chapdan 505 mm masofada kesing'), findsOneWidget);
      expect(inCard('O‘lchovni birinchi kadrning chap chetidan boshlang.'),
          findsNothing);
      expect(inCard('2 × 1749.5 m astatka'), findsOneWidget);
      expect(inCard('505 mm'), findsNWidgets(2));
      expect(find.text('0126 · 505 mm'), findsNWidgets(2));
      expect(find.textContaining('0183'), findsNothing);
      expect(inCard('Chet qirqimi jami · 10 mm'), findsNothing);
      expect(tester.widgetList<TextField>(widths).map((f) => f.controller!.text),
          ['505', '505']);
      expect(fieldValues(lengths), ['4749.5', '4749.5']);
      await tester.enterText(lengths.first, '4700');
      for (var i = 0; i < 2; i++) {
        await tester.enterText(weights.at(i), '50');
        await tester.enterText(bobinas.at(i), '0');
      }
      await tester.enterText(
          find.widgetWithText(TextField, 'Atxot (kg) *'), '0');
      await tester.pump();
      expect(find.textContaining('Chiqish: 100 kg · Chiqindi: 0 kg'),
          findsOneWidget);
      expect(find.textContaining('Hisob teng ✓'), findsOneWidget);
      expect(fieldValues(lengths), ['4700', '4749.5']);

      await lookup('without-length');
      expect(fieldValues(lengths), ['', '']);
      await lookup('blocked');
      expect(find.text('Apparat biriktirilmagan'), findsOneWidget);
      expect(card, findsNothing);
      expect(widths, findsNothing);
      expect(confirm, findsNothing);
    }, () => MockClient((request) async {
      if (request.url.path.endsWith('/snapshot')) {
        return _json({'warehouses': ['Raw W'], 'history': []});
      }
      if (request.url.path.endsWith('/notes/scan')) {
        return _json({'notes': []});
      }
      expect(request.url.path, '/v1/mobile/raw-material-split/source');
      final code = request.url.queryParameters['barcode'];
      final parent = code == 'parent';
      return _json({
        ..._source,
        'barcode': code,
        'width_mm': parent ? '2520' : '1010',
        if (code != 'without-length')
          'length_m': parent ? '4750.000000' : '4749.500000',
        'guidance': code == 'blocked'
            ? {'status': 'blocked', 'message': 'Apparat biriktirilmagan'}
            : {
                'status': 'ready',
                'apparatus_name': parent ? 'Keng apparat' : 'Tor apparat',
                'cut': {
                  'apparatus_id': parent ? 'large' : 'small',
                  'stage': parent ? 'large' : 'small',
                  'trim_mm': parent ? '10' : '0',
                  'cut_positions_mm': [parent ? '1010' : '505'],
                  'outputs': parent
                      ? [
                          {'width_mm': '1010', 'lanes': [a, a]},
                          {'width_mm': '1500', 'lanes': [b, b]},
                        ]
                      : [
                          {'width_mm': '505', 'order_id': '0126', 'lanes': [a]},
                          {'width_mm': '505', 'order_id': '0126', 'lanes': [a]},
                        ],
                },
              },
      });
    }));
  });

  test('Hadavoy tails need no order and reprints keep one stock label', () {
    const lane = {
      'code': 'Hadavoy',
      'width_mm': '550',
      'astatka': {'after_m': '3000', 'metres': '2000'},
    };
    final roll = RawSplitRoll.fromJson({
      ..._source,
      'width_mm': '550',
      'barcode': '300000000000000000000055',
      'lanes': [lane],
      'guidance': {
        'status': 'ready',
        'cut': {
          'apparatus_id': 'small',
          'stage': 'small',
          'trim_mm': '0',
          'cut_positions_mm': ['550'],
          'outputs': [
            {'width_mm': '550', 'lanes': [lane]},
            {'width_mm': '550', 'lanes': [{...lane, 'order_id': null}]},
          ],
        },
      },
    });
    expect(roll.overruns.keys.single.orderId, isNull);
    expect(roll.overruns.keys.single.metres, '2000');
    expect(roll.guide!.cut!.overruns.values.single, 2);
    final label = rawMaterialSplitPrintRequest(roll);
    expect(label.itemName, 'Hadavoy · Film 550/20');
    final zpl = utf8.decode(ZebraRpsRenderer.render(label));
    expect(zpl, contains('Hadavoy'));
    expect(zpl, contains('Film 550/20'));
    final saved = RawSplitRoll.fromJson({...roll.wire, 'item_name': roll.labelName});
    expect(rawMaterialSplitPrintRequest(saved).itemName, roll.labelName);
    final order = {...lane, 'order_id': 'real-order'};
    for (final lanes in [[order], [lane, order], [{'code': 'Variant 1', 'width_mm': '550'}]]) {
      final other = RawSplitRoll.fromJson({..._source, 'lanes': lanes});
      expect(rawMaterialSplitPrintRequest(other).itemName, 'Film 1000/20');
    }
  });

  testWidgets('Hadavoy appears in green without a customer order number',
      (tester) async {
    final rolls = _result['outputs'] as List;
    final result = RawSplitResult.fromJson({
      ..._result,
      'outputs': [
        {
          ...rolls.first as Map,
          'lanes': [
            {'code': 'Hadavoy', 'width_mm': '400'},
          ],
          'astatka': {'code': 'Hadavoy', 'metres': '200'},
        },
        {
          ...rolls.last as Map,
          'lanes': [
            {'code': '0126', 'order_id': 'order', 'width_mm': '600'},
          ],
        },
      ],
    });
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('uz'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: RawSplitDetailsSheet.readOnly(result: result)),
    ));
    expect(find.text('Buyurtma №Hadavoy'), findsNothing);
    expect(find.text('Buyurtma №0126'), findsOneWidget);
    expect(find.text('800 m'), findsOneWidget);
    expect(find.text('200 m'), findsOneWidget);
    expect(tester.widget<Text>(find.text('Hadavoy')).style?.color,
        Colors.green.shade900);
  });

  testWidgets('cut diagram shows each lane inside its output roll', (tester) async {
    final cut = RawSplitGuidedCut.fromJson({
      'apparatus_id': 'large',
      'stage': 'large',
      'trim_mm': '10',
      'cut_positions_mm': ['1010'],
      'outputs': [
        {
          'width_mm': '1010',
          'lanes': List.filled(2, {'code': '0126', 'width_mm': '505'}),
        },
        {
          'width_mm': '1500',
          'lanes': [
            {'code': '0183', 'width_mm': '700'},
            {'code': '0199', 'width_mm': '800'},
          ],
        },
      ],
    });
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('uz'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 520,
            child: RawSplitCutPlan(
              cut: cut,
              showLaneDetails: true,
              orderTitles: const {'0183': 'Oq plyonka'},
            ),
          ),
        ),
      ),
    ));

    final first = find.text('505 mm');
    final second = find.text('700 mm');
    final third = find.text('800 mm');
    expect(first, findsNWidgets(2));
    expect(tester.getCenter(first.first).dx, lessThan(tester.getCenter(first.last).dx));
    expect(tester.getCenter(first.last).dx, lessThan(tester.getCenter(second).dx));
    expect(tester.getCenter(second).dx, lessThan(tester.getCenter(third).dx));
    expect(tester.getCenter(second).dy, tester.getCenter(third).dy);
    expect(find.text('1010 mm'), findsOneWidget);
    const firstOrder = '0126 · 2 × 505 mm';
    const otherOrders = '0183 · Oq plyonka · 700 mm + 0199 · 800 mm';
    final disclosure = find.text('Buyurtmalar tafsiloti');
    expect(tester.getTopLeft(disclosure).dx,
        tester.getTopLeft(find.text('Kesim sxemasi')).dx);
    expect(find.text('0126'), findsNothing);
    expect(find.text('0183'), findsNothing);
    expect(find.text('0199'), findsNothing);
    expect(find.text(firstOrder), findsNothing);
    expect(find.text(otherOrders), findsNothing);

    await tester.tap(disclosure);
    await tester.pumpAndSettle();
    expect(find.text('1-rulon · 1010 mm · 2 ta kadr'), findsOneWidget);
    expect(find.text(firstOrder), findsOneWidget);
    expect(find.text(otherOrders), findsOneWidget);
    expect(tester.getTopLeft(find.text(firstOrder)).dy,
        greaterThan(tester.getBottomLeft(disclosure).dy));

    await tester.tap(disclosure);
    await tester.pumpAndSettle();
    expect(find.text(firstOrder), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('multiple cut positions fit with large text on a narrow screen',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final cut = RawSplitGuidedCut.fromJson({
      'apparatus_id': 'small',
      'stage': 'small',
      'trim_mm': '0',
      'cut_positions_mm': ['400', '950'],
      'outputs': [
        for (final (i, width) in ['400', '550', '550'].indexed)
          {
            'width_mm': width,
            'lanes': [{'code': '012${i + 6}', 'width_mm': width}],
          },
      ],
    });
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('uz'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      theme: ThemeData.dark(useMaterial3: true),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.8)),
        child: child!,
      ),
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(14),
          child: RawSplitCutPlan(cut: cut, showLaneDetails: true),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Chapdan o‘lchangan kesim nuqtalari'), findsOneWidget);
    expect(find.text('400 mm'), findsNWidgets(2));
    expect(find.text('950 mm'), findsOneWidget);
    expect(find.text('1 ta kadr'), findsNWidgets(3));
    expect(find.text('0126 · 400 mm'), findsNothing);
    expect(find.text('0128 · 550 mm'), findsNothing);
    final disclosure = find.text('Buyurtmalar tafsiloti');
    await tester.ensureVisible(disclosure);
    await tester.pumpAndSettle();
    await tester.tap(disclosure);
    await tester.pumpAndSettle();
    expect(find.text('0126 · 400 mm'), findsOneWidget);
    expect(find.text('0128 · 550 mm'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('roll lookup shows preparation notes and keeps measured weights',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var saves = 0;
    final scanned = <String>[];
    await http.runWithClient(() async {
      await tester.pumpWidget(const MaterialApp(
          locale: Locale('uz'),
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: RawMaterialSplitScreen()));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'parent');
      await tester.tap(find.byTooltip('Rulonni topish'));
      await tester.pumpAndSettle();
      final notes = find.byKey(const ValueKey('scanned-preparation-roll-notes'));
      expect(notes, findsOneWidget);
      expect(find.text('Batch eslatmasi:'), findsOneWidget);
      expect(find.text('Batchni tekshiring'), findsOneWidget);
      expect(find.text('Rulon eslatmasi:'), findsOneWidget);
      expect(find.text('Rulon chetini tekshiring'), findsOneWidget);
      final card = find.descendant(
        of: notes,
        matching: find.byWidgetPredicate(
          (widget) => widget is Material && widget.type == MaterialType.card,
        ),
      );
      expect(tester.getSize(card).width, 420);
      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpAndSettle();
      expect(tester.getSize(card).width, 342);
      tester.view.physicalSize = const Size(800, 1800);
      await tester.pumpAndSettle();
      await tester.tap(
          find.descendant(of: notes, matching: find.byType(TextButton)));
      await tester.pumpAndSettle();
      final weights = find.widgetWithText(TextField, 'Og‘irlik (kg)');
      final bobinas = find.widgetWithText(TextField, 'Babina (kg)');
      await _submitWidth(tester, 0, '400');
      await _tapAddRoll(tester);
      await _submitWidth(tester, 1, '600');
      expect(find.text('En to‘liq taqsimlandi'), findsOneWidget);
      expect(find.text('Atxotga ketadi: 0 mm'), findsOneWidget);
      await tester.enterText(weights.at(0), '40');
      await tester.enterText(weights.at(1), '60');
      await tester.enterText(bobinas.at(0), '1');
      await tester.enterText(bobinas.at(1), '1');
      await tester.enterText(
          find.widgetWithText(TextField, 'Metraj (m)').at(0), '1000');
      await tester.enterText(
          find.widgetWithText(TextField, 'Metraj (m)').at(1), '1500');
      // Waste is required, and a balanced net total cannot make zero valid.
      expect(
          tester
              .widget<TextField>(find.widgetWithText(TextField, 'Atxot (kg) *'))
              .controller!
              .text,
          isEmpty);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Saqlash va chop etish'));
      await tester.tap(find.text('Saqlash va chop etish'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Atxot kg ni kiriting'), findsOneWidget);
      expect(saves, 0);
      expect(find.widgetWithText(TextField, 'Brutto (kg)'), findsNothing);
      expect(find.widgetWithText(TextField, 'Netto (kg)'), findsNothing);
      await tester.enterText(weights.at(0), '42');
      for (final zero in ['0', '0.000000', '0,0']) {
        await tester.enterText(
            find.widgetWithText(TextField, 'Atxot (kg) *'), zero);
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        expect(find.textContaining('Hisob teng ✓'), findsNothing);
        await tester.ensureVisible(find.text('Saqlash va chop etish'));
        await tester.tap(find.text('Saqlash va chop etish'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Atxot 0 dan katta bo‘lishi kerak'),
            findsOneWidget);
        expect(find.byType(ServerPickerPage), findsNothing);
        expect(saves, 0);
      }
      await tester.enterText(weights.at(0), '40');
      await tester.enterText(
          find.widgetWithText(TextField, 'Atxot (kg) *'), '2');
      await tester.pump();
      expect(find.textContaining('Chiqish: 98 kg · Chiqindi: 2 kg'),
          findsOneWidget);
      expect(find.textContaining('Hisob teng ✓'), findsOneWidget);
      expect(find.byType(Card), findsNothing);
      expect(find.text('Netto: 39 kg'), findsOneWidget);
      expect(find.text('Netto: 59 kg'), findsOneWidget);
      await tester.enterText(weights.at(0), '40.000001');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Saqlash va chop etish'));
      await tester.tap(find.text('Saqlash va chop etish'));
      await tester.pumpAndSettle();
      expect(saves, 0);
      expect(find.textContaining('Asl vazndan 0.000001 kg oshib ketdi'),
          findsOneWidget);
      final barcode = find.widgetWithText(TextField, 'Rulon QR / shtrix-kodi');
      await tester.ensureVisible(barcode);
      await tester.enterText(barcode, 'child1');
      await tester.tap(find.byTooltip('Rulonni topish'));
      await tester.pumpAndSettle();
      expect(scanned, ['parent', 'child1']);
      expect(notes, findsNothing);
      expect(find.text('Rulon chetini tekshiring'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
        () => MockClient((request) async {
              if (request.method == 'POST') {
                saves++;
                return _json(_result);
              }
              if (request.url.path.endsWith('/source')) {
                return _json(request.url.queryParameters['barcode'] == 'child1'
                    ? (_result['outputs'] as List).first
                    : _source);
              }
              if (request.url.path.endsWith('/production/notes/scan')) {
                final code = request.url.queryParameters['barcode']!;
                scanned.add(code);
                if (code == 'child1') {
                  return _json({'barcode': code, 'batch_note': null, 'roll_note': null});
                }
                return _json({
                  'barcode': 'parent',
                  'batch_note': {'text': 'Batchni tekshiring', 'revision': 1},
                  'roll_note': {'text': 'Rulon chetini tekshiring', 'revision': 1},
                });
              }
              return _json({
                'warehouses': ['Raw W'],
                'history': []
              });
            }));
  });
  testWidgets('simple Rezka header, spaced scan and shared device picker',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light(),
        locale: const Locale('uz'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        routes: {
          AppRoutes.profile: (_) =>
              const Scaffold(body: Text('Opened cutter profile')),
          AppRoutes.rawMaterialSplitHistory: (_) =>
              const RawMaterialSplitHistoryScreen(),
        },
        home: const RawMaterialSplitScreen(),
      ));
      await tester.pumpAndSettle();
      final action = find.byType(AppShellProfileAction);
      expect(action, findsOneWidget);
      expect(find.ancestor(of: action, matching: find.byType(AppBar)),
          findsOneWidget);
      expect(find.widgetWithText(AppBar, 'Rezka'), findsOneWidget);
      expect(find.text('Rezka'), findsNWidgets(2));
      expect(find.text('Homashyo rezka'), findsNothing);
      expect(find.text('Homashyo rezkachisi'), findsNothing);
      expect(find.text('Ishlab chiqarishdan oldingi rezka'), findsNothing);
      expect(find.byTooltip('Yangilash'), findsNothing);
      expect(find.byIcon(Icons.refresh), findsNothing);
      expect(find.byType(Card), findsNothing);
      expect(find.text('Bo‘lish tarixi'), findsNothing);
      expect(find.text('Printer tanlanmagan'), findsNothing);
      final fieldRect = tester.getRect(find.byType(TextField));
      final scanRect =
          tester.getRect(find.widgetWithText(OutlinedButton, 'Skanerlash'));
      expect(scanRect.top - fieldRect.bottom, greaterThanOrEqualTo(12));
      expect(scanRect.width, fieldRect.width);
      expect(scanRect.height, greaterThanOrEqualTo(48));
      final connect = find.byType(DevicePickerIcon);
      expect(find.ancestor(of: connect, matching: find.byType(AppBar)),
          findsOneWidget);
      expect(tester.widget<DevicePickerIcon>(connect).attention, isTrue);
      await tester.tap(find.byTooltip('Printer tanlash'));
      await tester.pumpAndSettle();
      expect(find.byType(ServerPickerPage), findsOneWidget);
      expect(find.text('USB'), findsOneWidget);
      expect(find.text('Bluetooth'), findsOneWidget);
      expect(find.text('Wi-Fi'), findsOneWidget);
      Navigator.of(tester.element(find.byType(ServerPickerPage))).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Rezka tarixi'));
      await tester.pumpAndSettle();
      expect(find.byType(RawMaterialSplitHistoryScreen), findsOneWidget);
      expect(find.text('Rezka tarixi'), findsOneWidget);
      await tester.tap(find.byTooltip('Orqaga'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(action);
      await tester.pumpAndSettle();
      expect(find.text('Opened cutter profile'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
        () => MockClient((_) async => _json({
              'warehouses': ['Raw W'],
              'history': [],
            })));
  });
  testWidgets('flat form and history fit a narrow screen and keep roll actions',
      (tester) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light(),
        locale: const Locale('uz'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: const RawMaterialSplitHistoryScreen(),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.text('100 → 98 kg'));
      await tester.pumpAndSettle();
      final codes = find.text('Rulonlarning QR kodlari');
      expect(find.text('child1'), findsNothing);
      await tester.ensureVisible(codes);
      await tester.pumpAndSettle();
      await tester.tap(codes);
      await tester.pumpAndSettle();
      expect(find.text('Manba QR'), findsOneWidget);
      expect(find.text('parent'), findsOneWidget);
      expect(find.text('child1'), findsOneWidget);
      expect(find.text('child2'), findsOneWidget);
      expect(find.byTooltip('Shu rulonni qayta chop etish'), findsNWidgets(2));
      expect(find.byType(Card), findsNothing);
      expect(tester.takeException(), isNull);
      Navigator.of(tester.element(find.text('child1'))).pop();
      await tester.pumpAndSettle();

      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light(),
        locale: const Locale('uz'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: const RawMaterialSplitScreen(),
      ));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'parent');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(find.text('1-rulon'), findsOneWidget);
      expect(find.text('2-rulon'), findsNothing);
      final widths = find.widgetWithText(TextField, 'Eni (mm)');
      final weights = find.widgetWithText(TextField, 'Og‘irlik (kg)');
      expect(
          tester.getRect(weights.first).left -
              tester.getRect(widths.first).right,
          greaterThanOrEqualTo(12));
      await _submitWidth(tester, 0, '400');
      await _tapAddRoll(tester);
      expect(widths, findsNWidgets(2));
      await _submitWidth(tester, 1, '600');
      expect(widths, findsNWidgets(2));
      await tester.ensureVisible(find.byTooltip('Rulonni olib tashlash').last);
      await tester.tap(find.byTooltip('Rulonni olib tashlash').last);
      await tester.pumpAndSettle();
      expect(widths, findsOneWidget);
      await tester.ensureVisible(find.text('Saqlash va chop etish'));
      await tester.pumpAndSettle();
      expect(find.text('Saqlash va chop etish').hitTestable(), findsOneWidget);
      expect(find.byType(Card), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
        () => MockClient((request) async {
              if (request.url.path.endsWith('/source')) return _json(_source);
              return _json({
                'warehouses': ['Raw W'],
                'history': [_result],
              });
            }));
  });
}
