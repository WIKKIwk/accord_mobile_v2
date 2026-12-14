import 'dart:convert';

import 'package:accord_mobile_v2/src/core/api/mobile_api.dart';
import 'package:accord_mobile_v2/src/core/localization/app_localizations.dart';
import 'package:accord_mobile_v2/src/core/session/session.dart';
import 'package:accord_mobile_v2/src/core/test_mode/test_mode_controller.dart';
import 'package:accord_mobile_v2/src/features/shared/logic/worker_daily_work.dart';
import 'package:accord_mobile_v2/src/features/shared/presentation/worker_daily_work_screen.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'aparatchi_daily_work_test_helpers_part_01.dart';

const _dailyWorkApparatusCatalog = <AdminApparatus>[
  AdminApparatus(
    id: 'apparatus:default:asset-005',
    name: 'Flexo pechat',
    operation: 'print',
    technology: 'flexographic',
    sourceRevision: 1,
  ),
  AdminApparatus(
    id: 'apparatus:default:asset-007',
    name: 'Laminatsiya 1',
    operation: 'laminate',
    technology: 'adhesive_lamination',
    sourceRevision: 1,
  ),
  AdminApparatus(
    id: 'apparatus:default:asset-010',
    name: 'Rezka',
    operation: 'cut',
    technology: 'slitting',
    sourceRevision: 1,
  ),
  AdminApparatus(
    id: 'apparatus:default:bosma_7',
    name: '7 ta rangli bosma aparat',
    operation: 'print',
    technology: 'rotogravure',
    colorStations: 7,
    sourceRevision: 1,
  ),
];

void main() {
  testWidgets('Rezka master loads and pages team output for the selected day',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues(const <String, Object>{});
    await TestModeController.instance.setEnabled(false);
    AppSession.instance.token = 'token';
    AppSession.instance.profile = const SessionProfile(
      role: UserRole.rezkaMaster,
      displayName: 'Master',
      legalName: '',
      ref: 'rezka-master',
      phone: '',
      avatarUrl: '',
      capabilities: ['apparatus.queue.read'],
      assignedApparatus: ['apparatus:default:asset-010'],
    );
    addTearDown(() {
      AppSession.instance.token = null;
      AppSession.instance.profile = null;
    });
    final selected = DateTime(2026, 10, 30);
    final prior = DateTime(2026, 10, 29);
    int unix(DateTime value) =>
        DateTime.utc(value.year, value.month, value.day, -5).millisecondsSinceEpoch ~/ 1000;
    final requests = <Map<String, String>>[];
    final select = AppLocalizations(const Locale('uz'))
        .productionText('worker.action.select');
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(
        locale: const Locale('uz'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: WorkerDailyWorkScreen(
          initialDate: selected,
          apparatusLoader: () async => _dailyWorkApparatusCatalog,
        ),
      ));
      await tester.pumpAndSettle();
      expect(requests, hasLength(2));
      expect(requests.first['rezka_team'], 'true');
      expect(requests.first['from_unix'], '${unix(selected)}');
      expect(requests.first['until_unix'], '${unix(DateTime(2026, 10, 31))}');
      expect(requests.last['before_batch_id'], 'rezka-anis');
      expect(find.byKey(const ValueKey('daily-work-order-group-second')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('daily-work-order-header-anis')));
      await tester.pumpAndSettle();
      expect(find.text('Anis'), findsOneWidget);
      final wip = find.byKey(const ValueKey('daily-work-wip-card-rezka-anis'));
      await tester.ensureVisible(wip);
      await tester.tap(wip);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('daily-work-wip-edit-rezka-anis')), findsNothing);
      final dateButton =
          find.widgetWithIcon(ListTile, Icons.calendar_month_rounded);
      await tester.ensureVisible(dateButton);
      await tester.tap(dateButton);
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(
          of: find.byType(CalendarDatePicker), matching: find.text('29')));
      await tester.tap(find.descendant(
          of: find.byType(Dialog), matching: find.text(select)));
      await tester.pumpAndSettle();
      expect(requests, hasLength(3));
      expect(requests.last['from_unix'], '${unix(prior)}');
      expect(find.byKey(const ValueKey('daily-work-order-group-prior')), findsOneWidget);
      expect(find.byKey(const ValueKey('daily-work-order-group-anis')), findsNothing);
    }, () => MockClient((request) async {
      expect(request.url.path, endsWith('/progress-qr/history'));
      final query = request.url.queryParameters;
      requests.add(query);
      final first = query['from_unix'] == '${unix(selected)}' &&
          !query.containsKey('before_batch_id');
      final order = first ? 'anis' : query.containsKey('before_batch_id') ? 'second' : 'prior';
      return http.Response(jsonEncode({
        'batches': [
          {
            'batch_id': 'rezka-$order',
            'order_id': order,
            'apparatus': 'apparatus:default:asset-010',
            'started_at_unix': int.parse(query['from_unix']!) + 3600,
            'completed_at_unix': int.parse(query['from_unix']!) + 7200,
            'worker_display_name': first ? 'Anis' : 'Abdusamad',
            'worker_ref': order,
            'wip_status': 'waiting',
          },
        ],
        'next_before_batch_id': first ? 'rezka-anis' : null,
      }), 200);
    }));
  });

  test('personal daily history reads every page within the Tashkent day', () async {
    SharedPreferences.setMockInitialValues(const <String, Object>{});
    await TestModeController.instance.setEnabled(false);
    AppSession.instance
      ..token = 'token'
      ..profile = const SessionProfile(
        role: UserRole.aparatchi,
        displayName: 'Operator',
        legalName: '',
        ref: 'operator',
        phone: '',
        avatarUrl: '',
        capabilities: ['apparatus.queue.read'],
      );
    addTearDown(() {
      AppSession.instance.token = null;
      AppSession.instance.profile = null;
    });
    final day = DateTime(2026, 8, 1);
    final midnight = DateTime.utc(2026, 7, 31, 19).millisecondsSinceEpoch ~/ 1000;
    final pages = <String?>[];
    final result = await http.runWithClient(
      () => MobileApi.instance.adminProgressQrHistory(productionDay: day),
      () => MockClient((request) async {
        final query = request.url.queryParameters;
        expect(query['from_unix'], '$midnight');
        expect(query['until_unix'], '${midnight + 86400}');
        expect(query.containsKey('rezka_team'), isFalse);
        expect(query.containsKey('worker_ref'), isFalse);
        pages.add(query['before_batch_id']);
        final ids = pages.length == 1
            ? List.generate(200, (index) => 200 - index)
            : [0];
        return http.Response(jsonEncode({
          'batches': [
            for (final i in ids)
              {
                'apparatus': 'apparatus:default:asset-010',
                'batch_id': 'batch-$i',
                'order_id': 'order',
                'completed_at_unix': midnight + i,
              },
          ],
          'next_before_batch_id': pages.length == 1 ? 'batch-1' : null,
        }), 200);
      }),
    );
    expect(pages, [null, 'batch-1']);
    expect(dailyWorkBatches(result, day), hasLength(201));
  });

  test('overnight WIPs include midnight in Tashkent, excluding next day', () {
    final day = DateTime(2026, 8, 1);
    final boundary = DateTime.utc(2026, 7, 31, 19);
    expect(dailyWorkBatches([
      _batch(batchId: 'before', orderId: 'a', startedAt: boundary.subtract(const Duration(seconds: 1))),
      _batch(batchId: 'overnight', orderId: 'b', startedAt: boundary.subtract(const Duration(hours: 1)), completedAt: boundary),
      _batch(batchId: 'next', orderId: 'c', startedAt: boundary.add(const Duration(days: 1))),
    ], day).map((batch) => batch.batchId), ['overnight']);
  });

  test('daily WIP history is date sorted and counts unique orders', () {
    final day = DateTime(2026, 8, 1);
    final batches = [
      _batch(
        batchId: 'wip-1',
        orderId: 'order-1',
        startedAt: day.add(const Duration(hours: 8)),
        completedAt: day.add(const Duration(hours: 9)),
      ),
      _batch(
        batchId: 'wip-2',
        orderId: 'order-1',
        startedAt: day.add(const Duration(hours: 10)),
        completedAt: day.add(const Duration(hours: 11)),
      ),
      _batch(
        batchId: 'wip-other-day',
        orderId: 'order-2',
        startedAt: day.add(const Duration(days: 1, hours: 8)),
      ),
    ];

    final daily = dailyWorkBatches(batches, day);

    expect(daily.map((batch) => batch.batchId), ['wip-2', 'wip-1']);
    expect(dailyWorkOrderCount(daily), 1);
  });

  testWidgets('daily work groups WIPs under their order', (tester) async {
    SharedPreferences.setMockInitialValues(const <String, Object>{});
    AppSession.instance.token = 'token';
    AppSession.instance.profile = const SessionProfile(
      role: UserRole.aparatchi,
      displayName: 'Rezka operatori',
      legalName: '',
      ref: 'rezka-group-test',
      phone: '',
      avatarUrl: '',
      capabilities: ['apparatus.queue.read'],
      assignedApparatus: ['apparatus:default:asset-010'],
    );
    final day = DateTime(2026, 8, 1);
    final batches = [
      _batch(
        batchId: 'order-group-wip-1',
        orderId: 'order-group',
        apparatus: 'apparatus:default:asset-010',
        startedAt: day.add(const Duration(hours: 8)),
      ),
      _batch(
        batchId: 'order-group-wip-2',
        orderId: 'order-group',
        apparatus: 'apparatus:default:asset-010',
        startedAt: day.add(const Duration(hours: 10)),
      ),
      _batch(
        batchId: 'other-order-wip-1',
        orderId: 'other-order',
        apparatus: 'apparatus:default:asset-010',
        startedAt: day.add(const Duration(hours: 11)),
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(useMaterial3: true),
        locale: const Locale('uz'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: WorkerDailyWorkScreen(
          initialDate: day,
          historyLoader: () async => batches,
          apparatusLoader: () async => _dailyWorkApparatusCatalog,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('daily-work-order-group-order-group')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('daily-work-order-group-other-order')),
      findsOneWidget,
    );
    expect(find.text('order-group'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('daily-work-wip-card-order-group-wip-1')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('daily-work-wip-card-order-group-wip-2')),
      findsNothing,
    );

    await tester.tap(
      find.byKey(const ValueKey('daily-work-order-header-order-group')),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('daily-work-wip-card-order-group-wip-1')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('daily-work-wip-card-order-group-wip-2')),
      findsOneWidget,
    );

    AppSession.instance.token = null;
    AppSession.instance.profile = null;
  });

  testWidgets('daily work shows both order title and order number on group card', (tester) async {
    SharedPreferences.setMockInitialValues(const <String, Object>{});
    AppSession.instance.token = 'token';
    AppSession.instance.profile = const SessionProfile(
      role: UserRole.aparatchi,
      displayName: 'Operator',
      legalName: '',
      ref: 'op-1',
      phone: '',
      avatarUrl: '',
      capabilities: ['apparatus.queue.read'],
      assignedApparatus: ['apparatus:default:asset-010'],
    );
    final day = DateTime(2026, 8, 1);
    final batches = [
      _batch(
        batchId: 'wip-title-1',
        orderId: 'zakaz-0003',
        apparatus: 'apparatus:default:asset-010',
        startedAt: day.add(const Duration(hours: 9)),
        labelItemName: 'Avella rose 72 sht yarim tayyor mahsulot, apparat: Rezka',
      ),
      _batch(
        batchId: 'wip-title-2',
        orderId: 'zakaz-0004',
        apparatus: 'apparatus:default:asset-010',
        startedAt: day.add(const Duration(hours: 10)),
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(useMaterial3: true),
        locale: const Locale('uz'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: WorkerDailyWorkScreen(
          initialDate: day,
          historyLoader: () async => batches,
          apparatusLoader: () async => _dailyWorkApparatusCatalog,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Order with title should show both order ID and clean order title
    expect(find.text('zakaz-0003'), findsOneWidget);
    expect(find.text('Avella rose 72 sht'), findsOneWidget);

    // Order without title should show order ID
    expect(find.text('zakaz-0004'), findsOneWidget);

    AppSession.instance.token = null;
    AppSession.instance.profile = null;
  });

  test('daily WIP history is not restricted by apparatus name', () {
    final day = DateTime(2026, 8, 1);
    final daily = dailyWorkBatches(
      [
        _batch(
          batchId: 'pechat-wip',
          orderId: 'order-pechat',
          apparatus: 'apparatus:default:bosma_7',
          startedAt: day.add(const Duration(hours: 9)),
        ),
        _batch(
          batchId: 'lamination-wip',
          orderId: 'order-lamination',
          apparatus: 'apparatus:default:asset-007',
          startedAt: day.add(const Duration(hours: 10)),
        ),
      ],
      day,
    );

    expect(
      daily.map((batch) => batch.batchId),
      ['lamination-wip', 'pechat-wip'],
    );
  });

  test('Rezka worker daily history keeps the worker-scoped WIP', () {
    final day = DateTime(2026, 8, 1);
    final daily = dailyWorkBatches(
      [
        _batch(
          batchId: 'rezka-wip',
          orderId: 'order-rezka',
          apparatus: 'apparatus:default:asset-010',
          startedAt: day.add(const Duration(hours: 9)),
        ),
      ],
      day,
    );

    expect(daily.map((batch) => batch.batchId), ['rezka-wip']);
  });

  testWidgets('WIP tap expands details and long press opens the QR sheet', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(const <String, Object>{});
    AppSession.instance.token = 'token';
    AppSession.instance.profile = const SessionProfile(
      role: UserRole.aparatchi,
      displayName: 'Pechatchi operatori',
      legalName: '',
      ref: 'lamination-gesture-test',
      phone: '',
      avatarUrl: '',
      capabilities: ['apparatus.queue.read'],
      assignedApparatus: ['apparatus:default:bosma_7'],
    );
    final day = DateTime(2026, 8, 1);
    final batch = AdminProgressBatch.fromJson({
      'batch_id': 'gesture-wip',
      'order_id': 'gesture-order',
      'apparatus': 'apparatus:default:bosma_7',
      'produced_qty': 454,
      'uom': 'm',
      'qr_payload': 'GESTURE-QR',
      'label_item_name': 'Gesture mahsulot',
      'started_at_unix':
          day.add(const Duration(hours: 8)).millisecondsSinceEpoch ~/ 1000,
      'completed_at_unix':
          day.add(const Duration(hours: 9)).millisecondsSinceEpoch ~/ 1000,
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(useMaterial3: true),
        locale: const Locale('uz'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: WorkerDailyWorkScreen(
          initialDate: day,
          historyLoader: () async => [batch],
          apparatusLoader: () async => _dailyWorkApparatusCatalog,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Pechatchi tomonidan chiqarilgan WIP va orderlar'),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const ValueKey('daily-work-order-header-gesture-order')),
    );
    await tester.pumpAndSettle();
    final card = find.byKey(const ValueKey('daily-work-wip-card-gesture-wip'));
    expect(card, findsOneWidget);
    expect(find.text('WIP ID'), findsNothing);

    await tester.tap(card);
    await tester.pumpAndSettle();
    expect(find.text('WIP ID'), findsNothing);
    expect(find.text('QR:'), findsWidgets);
    expect(find.text('Metraj'), findsOneWidget);
    expect(find.text('GESTURE-QR'), findsWidgets);
    expect(find.text('Boshlangan'), findsOneWidget);

    await tester.longPress(card);
    await tester.pumpAndSettle();
    expect(find.text('WIP QR'), findsOneWidget);
    expect(find.text('Qayta chop etish'), findsOneWidget);

    AppSession.instance.token = null;
    AppSession.instance.profile = null;
  });

  testWidgets(
      'waiting WIP pencils open one prefilled editor and require a reason', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(const <String, Object>{});
    AppSession.instance.token = 'token';
    AppSession.instance.profile = const SessionProfile(
      role: UserRole.aparatchi,
      displayName: 'Rezka operatori',
      legalName: '',
      ref: 'daily-correction-worker',
      phone: '',
      avatarUrl: '',
      capabilities: ['apparatus.queue.read'],
      assignedApparatus: ['apparatus:default:asset-010'],
    );
    final day = DateTime(2026, 8, 1);
    final batch = AdminProgressBatch.fromJson({
      'batch_id': 'correction-wip',
      'revision': 3,
      'order_id': 'correction-order',
      'apparatus': 'apparatus:default:asset-010',
      'produced_qty': 100,
      'uom': 'm',
      'qr_payload': 'CORRECTION-QR',
      'label_item_name': 'Correction mahsulot',
      'wip_status': 'waiting',
      'worker_ref': 'daily-correction-worker',
      'finished_goods_meter': 100,
      'finished_goods_kg': 50,
      'bobina_kg': 5,
      'diameter': 200,
      'started_at_unix':
          day.add(const Duration(hours: 8)).millisecondsSinceEpoch ~/ 1000,
      'completed_at_unix':
          day.add(const Duration(hours: 9)).millisecondsSinceEpoch ~/ 1000,
    });
    AdminProgressBatchCorrectionInput? submitted;

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(useMaterial3: true),
        locale: const Locale('uz'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: WorkerDailyWorkScreen(
          initialDate: day,
          historyLoader: () async => [batch],
          apparatusLoader: () async => _dailyWorkApparatusCatalog,
          correctionSaver: (input) async {
            submitted = input;
            return AdminProgressBatch.fromJson({
              'batch_id': input.batchId,
              'revision': input.expectedRevision + 1,
              'order_id': batch.orderId,
              'apparatus': batch.apparatus,
              'produced_qty': input.producedQty,
              'uom': input.uom,
              'qr_payload': batch.qrPayload,
              'label_item_name': batch.labelItemName,
              'wip_status': 'waiting',
              'worker_ref': batch.workerRef,
              'finished_goods_meter': input.finishedGoodsMeter,
              'finished_goods_kg': input.finishedGoodsKg,
              'bobina_kg': input.bobinaKg,
              'diameter': input.diameter,
              'description': input.description,
              'started_at_unix': batch.startedAtUnix,
              'completed_at_unix': batch.completedAtUnix,
            });
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey('daily-work-order-header-correction-order')),
    );
    await tester.pumpAndSettle();
    final card =
        find.byKey(const ValueKey('daily-work-wip-card-correction-wip'));
    expect(card, findsOneWidget);
    expect(
      find.byKey(const ValueKey('daily-work-wip-edit-correction-wip')),
      findsNothing,
    );

    await tester.tap(card);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('daily-work-wip-edit-correction-wip')),
      findsOneWidget,
    );

    await tester.longPress(card);
    await tester.pumpAndSettle();
    final sheetEdit =
        find.byKey(const ValueKey('daily-work-wip-sheet-edit-correction-wip'));
    expect(sheetEdit, findsOneWidget);
    await tester.tap(sheetEdit);
    await tester.pumpAndSettle();
    expect(find.text('WIPni o‘zgartirish'), findsOneWidget);
    expect(find.text('100'), findsWidgets);
    expect(find.text('50'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    expect(find.text('200'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, '120');
    await tester.enterText(find.byType(TextFormField).at(2), '808');
    await tester.tap(find.byKey(const ValueKey('daily-work-wip-edit-save')));
    await tester.pumpAndSettle();
    expect(find.text('Bobina vazni umumiy vazndan katta bo‘lmasligi kerak'),
        findsOneWidget);
    expect(submitted, isNull);
    await tester.enterText(find.byType(TextFormField).at(2), '5');
    await tester.tap(
      find.byKey(const ValueKey('daily-work-wip-edit-save')),
    );
    await tester.pumpAndSettle();
    expect(find.text('O‘zgartirish sababi'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey('daily-work-wip-correction-confirm')),
    );
    await tester.pump();
    expect(find.text('Izohsiz o‘zgartirib bo‘lmaydi'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('daily-work-wip-correction-reason')),
      'Metraj noto‘g‘ri yozilgan',
    );
    await tester.tap(
      find.byKey(const ValueKey('daily-work-wip-correction-confirm')),
    );
    await tester.pumpAndSettle();

    expect(submitted, isNotNull);
    expect(submitted!.expectedRevision, 3);
    expect(submitted!.producedQty, 120);
    expect(submitted!.reason, 'Metraj noto‘g‘ri yozilgan');
    expect(find.text('120 m'), findsOneWidget);

    AppSession.instance.token = null;
    AppSession.instance.profile = null;
  });

  testWidgets('in-use WIP does not show an edit pencil', (tester) async {
    SharedPreferences.setMockInitialValues(const <String, Object>{});
    AppSession.instance.token = 'token';
    AppSession.instance.profile = const SessionProfile(
      role: UserRole.aparatchi,
      displayName: 'Laminatsiya operatori',
      legalName: '',
      ref: 'locked-wip-worker',
      phone: '',
      avatarUrl: '',
      capabilities: ['apparatus.queue.read'],
      assignedApparatus: ['apparatus:default:asset-007'],
    );
    final day = DateTime(2026, 8, 1);
    final batch = AdminProgressBatch.fromJson({
      'batch_id': 'locked-wip',
      'order_id': 'locked-order',
      'apparatus': 'apparatus:default:asset-007',
      'wip_status': 'in_use',
      'qr_payload': 'LOCKED-QR',
      'started_at_unix':
          day.add(const Duration(hours: 8)).millisecondsSinceEpoch ~/ 1000,
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(useMaterial3: true),
        locale: const Locale('uz'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: WorkerDailyWorkScreen(
          initialDate: day,
          historyLoader: () async => [batch],
          apparatusLoader: () async => _dailyWorkApparatusCatalog,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('daily-work-order-header-locked-order')),
    );
    await tester.pumpAndSettle();
    final card = find.byKey(const ValueKey('daily-work-wip-card-locked-wip'));
    await tester.tap(card);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('daily-work-wip-edit-locked-wip')),
      findsNothing,
    );
    await tester.longPress(card);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('daily-work-wip-sheet-edit-locked-wip')),
      findsNothing,
    );

    AppSession.instance.token = null;
    AppSession.instance.profile = null;
  });
}
