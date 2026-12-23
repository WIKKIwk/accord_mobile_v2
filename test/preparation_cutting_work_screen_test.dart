import 'dart:convert';

import 'package:accord_mobile_v2/src/app/app_router.dart';
import 'package:accord_mobile_v2/src/core/formatters/date_time_formatters.dart';
import 'package:accord_mobile_v2/src/core/localization/app_localizations.dart';
import 'package:accord_mobile_v2/src/core/printing/session_bluetooth_printer.dart';
import 'package:accord_mobile_v2/src/core/session/state/app_session.dart';
import 'package:accord_mobile_v2/src/core/test_mode/test_mode_controller.dart';
import 'package:accord_mobile_v2/src/core/widgets/display/grouped_info_row.dart';
import 'package:accord_mobile_v2/src/core/widgets/feedback/rps_qr_reprint_sheet.dart';
import 'package:accord_mobile_v2/src/core/widgets/feedback/worker_action_sheet.dart';
import 'package:accord_mobile_v2/src/core/widgets/feedback/worker_order_detail_sheet.dart';
import 'package:accord_mobile_v2/src/features/production/presentation/widgets/production_sequence_row.dart';
import 'package:accord_mobile_v2/src/features/production/presentation/widgets/worker_queue_list.dart';
import 'package:accord_mobile_v2/src/features/preparation/models/preparation_cutting_work.dart';
import 'package:accord_mobile_v2/src/features/preparation/presentation/preparation_cutting_history_sheet.dart';
import 'package:accord_mobile_v2/src/features/preparation/presentation/preparation_cutting_work_screen.dart';
import 'package:accord_mobile_v2/src/features/preparation/presentation/widgets/preparation_cut_layout.dart';
import 'package:accord_mobile_v2/src/features/raw_material_split/presentation/raw_material_split_screen.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('manual history keeps measured weights and lane tails on the original QR',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(480, 1500));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final job = PreparationCuttingJob.fromJson({
      'id': 72, 'revision': 5, 'status': 'completed', 'submitted_at': 1800000000,
      'reported_remainder_m': 0,
      'plan': {
        'manual_cut': true, 'material_name': 'Film', 'micron': 12,
        'width_mm': 2400, 'extra_width_mm': 0,
        'parent_metres': 20000, 'roll_limit_m': 5000,
        'orders': [
          {'order_id': 'zakaz-a', 'code': '01', 'title': 'A',
           'lanes': 1, 'width_mm': 1200, 'metres': 14000},
          {'order_id': 'zakaz-b', 'code': '02', 'title': 'B',
           'lanes': 1, 'width_mm': 1200, 'metres': 20000},
        ],
        'variants': [
          {'order_id': 'zakaz-a', 'lanes': 1, 'width_mm': 1200, 'metres_per_lane': 6000},
        ],
      },
      'completion': {
        'remainder_m': 0, 'note': '',
        'rolls': [
          for (var i = 1; i <= 4; i++) {
            'width_mm': 2400, 'metres': 5000, 'kg': 80 + i,
            'barcode': '30000000000000000000000$i',
            'lane_astatka': [
              if (i >= 3) {'order_id': 'zakaz-a', 'code': '01', 'lanes': 1,
                'metres': i == 3 ? '1000.000000' : '5000.000000'},
            ],
          },
        ],
      },
    });
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('uz'),
      localizationsDelegates: const [
        AppLocalizations.delegate, GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate, GlobalWidgetsLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(builder: (context) => TextButton(
        onPressed: () => showPreparationCuttingHistory(context, job, isCurrent: () => true),
        child: const Text('Tarix'),
      )),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tarix'));
    await tester.pumpAndSettle();
    expect(find.textContaining('3-rulon · Buyurtmaga 4\u202f000 m · Astatka 1\u202f000 m'), findsOneWidget);
    expect(find.textContaining('Qayd etilgan astatka'), findsNothing);
    expect(find.text('01 · 1-kadr · 5\u202f000 m'), findsOneWidget);
    final third = find.text('01 · 1-kadr · 1\u202f000 m');
    await tester.scrollUntilVisible(third, 150, scrollable: find.descendant(
      of: find.byKey(const ValueKey('worker-wip-history-sheet')),
      matching: find.byType(Scrollable),
    ).first);
    await tester.pumpAndSettle();
    expect(find.text('5\u202f000 m · 83 kg'), findsOneWidget);
    await tester.tap(third);
    await tester.pumpAndSettle();
    expect(tester.widget<RpsQrPreview>(find.byType(RpsQrPreview)).payload,
        '300000000000000000000003');
    final qr = tester.widget<RpsQrReprintSheet>(find.byType(RpsQrReprintSheet));
    expect(qr.details.any((d) => d.label == 'Astatka' &&
        d.value == '01 · 1-kadr · 1\u202f000 m'), isTrue);
  });

  testWidgets('a worker opens Rezka from their assigned workspace',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await TestModeController.instance.setEnabled(false);
    final session = AppSession.instance
      ..token = 'small-rezka-token'
      ..profile = const SessionProfile(
        role: UserRole.tayyorlovIshchisi,
        ref: 'small-rezka-worker',
        displayName: 'Ishchi',
        legalName: 'Ishchi',
        phone: '',
        avatarUrl: '',
      );
    addTearDown(() {
      session.token = null;
      session.profile = null;
    });
    final paths = <String>[];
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
        onGenerateRoute: AppRouter.onGenerateRoute,
        initialRoute: session.homeRoute,
        onGenerateInitialRoutes: (name) => [
          AppRouter.onGenerateRoute(RouteSettings(name: name)),
        ],
      ));
      await tester.pumpAndSettle();
      final screen = tester.widget<RawMaterialSplitScreen>(
        find.byType(RawMaterialSplitScreen),
      );
      expect(screen.apparatusLabel, 'Kichik Rezka');
      expect(find.byType(PreparationCuttingWorkScreen), findsNothing);
      expect(paths, [
        '/v1/mobile/preparation/worker-apparatus',
        '/v1/mobile/raw-material-split/snapshot',
      ]);
    },
        () => MockClient((request) async {
              final path = request.url.path;
              paths.add(path);
              return http.Response(
                  jsonEncode(
                    path.endsWith('/worker-apparatus')
                        ? {'apparatus': 'small'}
                        : {
                            'warehouses': ['Cutting'],
                            'history': [],
                            'issues': []
                          },
                  ),
                  200,
                  headers: {'content-type': 'application/json'});
            }));
  });

  testWidgets(
      'worker swipes tabs, keeps the warehouse action, and reprints from QR',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 980));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({});
    const bluetoothPrinter = MethodChannel('accord/bluetooth_printer');
    const discovery = EventChannel('accord/bluetooth_printer/discovery');
    const address = 'ios-preparation-printer';
    const detachedBarcode = '300000000000000000000001';
    const finalBarcode = '300000000000000000000002';
    const printerSelection = {'printer': 'xp-p323b', 'print_mode': 'label'};
    final messenger = tester.binding.defaultBinaryMessenger;
    final prints = <Map<Object?, Object?>>[];
    SessionBluetoothPrinter.forget();
    messenger.setMockStreamHandler(
      discovery,
      MockStreamHandler.inline(onListen: (_, sink) {
        sink.success(
            {'type': 'printer', 'name': 'XP-P323B', 'address': address});
        sink.success({'type': 'complete'});
      }),
    );
    messenger.setMockMethodCallHandler(bluetoothPrinter, (call) async {
      expect(call.method, 'printLabel');
      prints.add(call.arguments as Map<Object?, Object?>);
      return {'ok': true, 'status': 'done'};
    });
    final initialPlatform = debugDefaultTargetPlatformOverride;
    addTearDown(() {
      SessionBluetoothPrinter.forget();
      messenger.setMockStreamHandler(discovery, null);
      messenger.setMockMethodCallHandler(bluetoothPrinter, null);
    });

    Map<String, dynamic> preparedLabel(String barcode) {
      final detached = barcode == detachedBarcode;
      return {
        'ok': true,
        'status': 'prepared',
        'epc': barcode,
        'item_code': 'PE PR',
        'item_name': detached ? 'PE PR 2485/60' : 'PE PR 2500/60',
        'warehouse': 'Ombor B',
        'net_qty': detached ? 23.4 : 90.5,
        'gross_qty': detached ? 23.4 : 90.5,
        'width_mm': detached ? 2485 : 2500,
        'micron': 60,
        'length_m': detached ? 750 : 9150,
      };
    }

    await TestModeController.instance.setEnabled(false);
    final session = AppSession.instance
      ..token = 'cut-worker-token'
      ..profile = const SessionProfile(
        role: UserRole.tayyorlovIshchisi,
        ref: 'cut-worker',
        displayName: 'Ishchi',
        legalName: 'Ishchi',
        phone: '',
        avatarUrl: '',
      );
    addTearDown(() {
      session.token = null;
      session.profile = null;
    });
    expect(session.homeRoute, AppRoutes.preparationWorkerQueue);
    expect(AppRouter.canOpenRoute(AppRoutes.apparatusQueue), isFalse);
    expect(AppRouter.canOpenRoute(AppRoutes.preparationWorkerDaily), isTrue);

    final commands = <Map<String, dynamic>>[];
    final labelRequests = <Map<String, dynamic>>[];
    final corrections = <Map<String, dynamic>>[];
    final job = <String, dynamic>{
      'id': 25,
      'revision': 0,
      'status': 'pending',
      'submitted_at': 1700000000,
      'reported_remainder_m': 0,
      'roll_detached': false,
      'detached_rolls': <Map<String, dynamic>>[],
      'plan': {
        'material_name': 'PE PR',
        'micron': 60,
        'width_mm': 2500,
        'parent_metres': 10000,
        'roll_limit_m': 9500,
        'extra_width_mm': 10,
        'preparation_formula': {
          'variant_name': 'Asosiy',
          'variant_code': '950400000003',
          'additives': [
            {
              'item_code': 'ADD-2',
              'name': 'Stabilizator',
              'percent': '4',
              'additive': true
            },
          ],
          'formulas': [
            {
              'name': 'A',
              'share_percent': '60.000000',
              'lines': [
                {'name': 'Polietilen', 'item_code': 'PE-1', 'percent': '100'},
                {
                  'name': 'Masterbatch',
                  'item_code': 'MB-1',
                  'percent': '2',
                  'additive': true,
                },
              ],
            },
            {
              'name': 'B',
              'share_percent': '40',
              'lines': [
                {'item_code': 'PE-2', 'percent': '100'},
              ],
            },
          ],
        },
        'orders': [
          {
            'order_id': 'zakaz-55',
            'code': '055',
            'title': 'Buyurtma',
            'lanes': 2,
            'width_mm': 1000,
            'metres': 14000
          },
          {
            'order_id': 'zakaz-56',
            'code': '056',
            'title': 'Ikkinchi buyurtma',
            'lanes': 1,
            'width_mm': 490,
            'metres': 10000,
          },
        ],
        'variants': [
          {
            'order_id': 'zakaz-55',
            'lanes': 2,
            'width_mm': 1000,
            'metres_per_lane': 3000,
          },
        ],
      },
    };
    final nextJob = <String, dynamic>{
      ...job,
      'id': 26,
      'plan': {
        ...job['plan'] as Map,
        'material_name': 'PET',
        'orders': [
          {'order_id': 'a', 'code': '01', 'title': 'Asal Choy',
           'width_mm': 1000, 'lanes': 1, 'metres': 5000},
          {'order_id': 'b', 'code': '02', 'title': 'Oymomo',
           'width_mm': 1490, 'lanes': 1, 'metres': 10000},
        ],
        'variants': [
          {'order_id': 'a', 'width_mm': 1000, 'lanes': 1, 'metres_per_lane': 5000},
        ],
      },
    };

    for (final allowed in [true, false]) {
      final rows = [
        PreparationCuttingJob.fromJson(job),
        PreparationCuttingJob.fromJson({...nextJob, 'queue_allowed': allowed}),
      ];
      expect(preparationCanOpen(rows, 26), allowed);
      expect(preparationCanOpen(rows, 25), isTrue);
    }

    Future<void> press(String text) async {
      final labelled = find.text(text);
      final sheets = find.byType(BottomSheet);
      if (labelled.evaluate().isEmpty && sheets.evaluate().isNotEmpty) {
        await tester.scrollUntilVisible(
          labelled,
          140,
          scrollable: find
              .descendant(of: sheets.last, matching: find.byType(Scrollable))
              .first,
        );
      }
      final target = labelled.last;
      await tester.ensureVisible(target);
      await tester.pump();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    void expectBluetoothPicker() {
      expect(find.text('Bluetooth printer'), findsOneWidget);
      expect(find.text('Qurilma tanlash'), findsNothing);
      expect(find.text('USB printer'), findsNothing);
      expect(find.text('Wi-Fi qurilma'), findsNothing);
    }

    Finder action(String label) => find.byWidgetPredicate(
          (widget) =>
              widget is WorkerSheetActionButton && widget.label == label,
        );

    Future<void> closeSheet() async {
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }

    Future<void> openActions(Finder row) async {
      await tester.longPress(row);
      await tester.pumpAndSettle();
      expect(find.byType(WorkerActionSheetBody), findsOneWidget);
    }

    await http.runWithClient(() async {
      final app = const MaterialApp(
        locale: Locale('uz'),
        localizationsDelegates: [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        onGenerateRoute: AppRouter.onGenerateRoute,
        home: PreparationCuttingWorkScreen(),
      );
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();
      await tester
          .tap(find.byKey(const ValueKey('preparation-active-warehouse')));
      await tester.pumpAndSettle();
      expect(find.text('Tayyor rulonlar ombori'), findsOneWidget);
      expect(find.text('Ombor A'), findsOneWidget);
      await press('Ombor B');
      expect(find.byTooltip('Ombor: Ombor B'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();
      expect(find.byTooltip('Ombor: Ombor B'), findsOneWidget);
      expect(find.text('Chat'), findsNothing);
      expect(find.text('Kunlik ish'), findsNothing);
      expect(find.byIcon(Icons.menu_rounded), findsOneWidget);
      expect(find.byWidgetPredicate((widget) => widget is WorkerQueueList),
          findsOneWidget);
      expect(find.byKey(const ValueKey('worker-queue-limit')), findsOneWidget);
      final queueRow = find.byKey(const ValueKey('preparation-cut-job-25'));
      expect(
          find.descendant(
              of: queueRow, matching: find.byType(ProductionSequenceRow)),
          findsOneWidget);
      await tester.enterText(find.byType(EditableText), 'PET');
      await tester.pumpAndSettle();
      expect(queueRow, findsNothing);
      final nextRow = find.byKey(const ValueKey('preparation-cut-job-26'));
      expect(find.descendant(of: nextRow, matching: find.text('2')),
          findsOneWidget);
      await tester.tap(nextRow);
      await tester.pumpAndSettle();
      expect(find.text('01 · Asal Choy'), findsOneWidget);
      expect(find.text('5\u202f000 m dan keyin · 5\u202f000 m astatka'), findsOneWidget);
      expect(find.text('Rejadagi astatka · 5\u202f000 m'), findsOneWidget);
      expect(find.text('02 · Oymomo uchun jami 10\u202f000 m aylantiring.'), findsOneWidget);
      expect(find.text('Navbat boshidagi bichim tugagach boshlash mumkin.'),
          findsOneWidget);
      expect(action('Boshlash'), findsNothing);
      nextJob['status'] = 'paused';
      nextJob['roll_detached'] = true;
      nextJob['detached_rolls'] = [{'metres': 5000, 'width_mm': 2500}];
      await closeSheet();
      await tester.tap(nextRow);
      await tester.pumpAndSettle();
      expect(find.text('Qolgan 5\u202f000 m astatka bo‘ladi.'), findsOneWidget);
      expect(find.text('02 · Oymomo uchun yana 5\u202f000 m aylantiring.'), findsOneWidget);
      nextJob['status'] = 'pending';
      nextJob['roll_detached'] = false;
      nextJob['detached_rolls'] = [];
      await closeSheet();
      await tester.enterText(find.byType(EditableText), '');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.tap(queueRow);
      await tester.pumpAndSettle();
      final sheet = find.byType(BottomSheet);
      Finder sheetText(String text) =>
          find.descendant(of: sheet, matching: find.text(text));
      expect(tester.widget<BottomSheet>(sheet).showDragHandle, isFalse);
      expect(
          tester
              .widget<DraggableScrollableSheet>(
                  find.byType(DraggableScrollableSheet))
              .initialChildSize,
          .86);
      final setupCard =
          tester.getRect(find.byType(WorkerOrderDetailCard).first);
      final sheetBounds = tester.getRect(sheet);
      expect(setupCard.left - sheetBounds.left, closeTo(4, .01));
      expect(sheetBounds.right - setupCard.right, closeTo(4, .01));
      expect(find.byType(WorkerOrderDetailCard), findsNWidgets(2));
      expect(find.byType(WorkerOrderDetailCloseButton), findsOneWidget);
      expect(sheetText('Bichim sozlamalari'), findsOneWidget);
      expect(sheetText('Apparat og‘zini sozlash'), findsOneWidget);
      expect(sheetText('2\u202f500 mm'), findsOneWidget);
      expect(sheetText('Kadrlar eni 2\u202f490 mm + qo‘shimcha 10 mm'),
          findsOneWidget);
      expect(sheetText('2\u202f510 mm'), findsNothing);
      expect(sheetText('PE PR · 60 µm · 10\u202f000 m'), findsOneWidget);
      expect(sheetText('Buyurtmalar (2) · 3 ta kadr'), findsOneWidget);
      final strip = find.byType(PreparationCutStrip);
      expect(find.descendant(of: strip, matching: find.text('055')), findsNWidgets(2));
      expect(find.descendant(of: strip, matching: find.text('056')), findsOneWidget);
      expect(sheetText('2 × 1\u202f000 mm'), findsOneWidget);
      expect(sheetText('Har biri 7\u202f000 m'), findsOneWidget);
      expect(sheetText('1 × 490 mm'), findsOneWidget);
      expect(sheetText('14\u202f000 m'), findsOneWidget);
      expect(sheetText('10\u202f000 m'), findsOneWidget);
      final plannedExcess = sheetText('7\u202f000 m dan keyin · 2 × 3\u202f000 m astatka');
      expect(sheetText('Rejadagi astatka · 6\u202f000 m'), findsOneWidget);
      expect(find.textContaining('bobinani almashtiring'), findsNothing);
      expect(plannedExcess.hitTestable(), findsOneWidget);
      expect(tester.getTopLeft(plannedExcess).dy,
          lessThan(tester.getTopLeft(sheetText('056 · Ikkinchi buyurtma')).dy));
      expect(sheetText('Shnek formulasi'), findsOneWidget);
      expect(sheetText('Shnek A · 60%'), findsNothing);
      await press('Asosiy');
      expect(sheetText('Formula kodi: 950400000003'), findsOneWidget);
      expect(sheetText('Shnek A · 60%'), findsOneWidget);
      expect(sheetText('Polietilen · 100%'), findsOneWidget);
      expect(sheetText('Asosiy seriyo nisbati'), findsOneWidget);
      expect(sheetText('Qo‘shimcha · shnek aralashmasidan'), findsOneWidget);
      expect(sheetText('Umumiy qo‘shimchalar'), findsOneWidget);
      expect(sheetText('Stabilizator · 4%'), findsOneWidget);
      expect(sheetText('Masterbatch · 2%'), findsOneWidget);
      expect(sheetText('Shnek B · 40%'), findsOneWidget);
      expect(sheetText('PE-2 · 100%'), findsOneWidget);
      await press('Asosiy');
      expect(sheetText('Shnek A · 60%'), findsNothing);
      await press('Boshlash');
      final pause = action('Pauza');
      final detach = action('Rulonni yechish');
      final remainder = action('Astatka topshirish');
      final finish = action('Tugatish');
      final ordersCard = find.ancestor(
        of: sheetText('Buyurtmalar (2) · 3 ta kadr'),
        matching: find.byType(WorkerOrderDetailCard),
      );
      expect(find.descendant(of: ordersCard, matching: detach), findsOneWidget);
      expect(find.descendant(of: ordersCard, matching: finish), findsOneWidget);
      final detachBounds = tester.getRect(detach);
      final finishBounds = tester.getRect(finish);
      expect(
        finishBounds.top,
        greaterThan(
            tester.getBottomLeft(sheetText('056 · Ikkinchi buyurtma')).dy),
      );
      expect(detachBounds.center.dy, closeTo(finishBounds.center.dy, .01));
      expect(detachBounds.width, closeTo(finishBounds.width, .01));
      expect(finishBounds.left - detachBounds.right, closeTo(10, .01));
      expect(finishBounds.height, greaterThanOrEqualTo(58));
      expect(tester.widget<WorkerSheetActionButton>(finish).primary, isTrue);
      expect(pause, findsNothing);
      expect(remainder, findsNothing);
      expect(action('Davom ettirish'), findsNothing);

      await tester.binding.setSurfaceSize(const Size(390, 680));
      await tester.pumpAndSettle();
      final closeButton = find.byType(WorkerOrderDetailCloseButton);
      final pinnedClose = tester.getCenter(closeButton);
      await press('Asosiy');
      final body = find.descendant(of: sheet, matching: find.byType(ListView));
      final finishBeforeScroll = tester.getCenter(finish);
      await tester.drag(body, Offset(0, -tester.getSize(body).height * .85));
      await tester.pumpAndSettle();
      expect(tester.getCenter(finish).dy, lessThan(finishBeforeScroll.dy));
      expect(tester.getCenter(closeButton), pinnedClose);
      expect(detach.hitTestable(), findsOneWidget);
      expect(finish.hitTestable(), findsOneWidget);
      await tester.binding.setSurfaceSize(const Size(430, 980));
      await tester.pumpAndSettle();

      await closeSheet();
      await openActions(queueRow);
      expect(pause, findsOneWidget);
      expect(remainder, findsOneWidget);
      expect(detach, findsNothing);
      expect(finish, findsNothing);
      job['revision'] = (job['revision'] as int) + 1;
      await tester.tap(pause);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(commands, hasLength(1));
      expect(find.text('Bichim holati o‘zgardi. Amalni qayta tanlang.'),
          findsOneWidget);
      await tester.pumpAndSettle();
      await openActions(queueRow);
      await press('Pauza');
      expect(commands.last['action'], 'pause');
      expect(action('Davom ettirish'), findsOneWidget);
      expect(finish, findsOneWidget);
      expect(detach, findsNothing);
      expect(remainder, findsNothing);
      await closeSheet();
      final historyRow =
          find.byKey(const ValueKey('preparation-history-job-25'));
      final historyTab = find.widgetWithText(Tab, 'Tugallangan');
      final queueTab = find.widgetWithText(Tab, 'Navbat');
      final warehouse =
          find.byKey(const ValueKey('preparation-active-warehouse'));
      final warehousePosition = tester.getCenter(warehouse);
      final bar = tester.getRect(find.byType(TabBar));
      expect(tester.getCenter(queueTab).dx, closeTo(bar.left + bar.width / 4, 1));
      expect(tester.getCenter(historyTab).dx, closeTo(bar.right - bar.width / 4, 1));
      final pages = tester.getRect(find.byType(TabBarView));
      await tester.flingFrom(
        pages.centerRight - const Offset(30, 0),
        const Offset(-310, 0),
        900,
      );
      await tester.pumpAndSettle();
      expect(find.text('0 ta rulon · Tugallanmoqda'), findsOneWidget);
      final unfinished = find.descendant(
        of: historyRow, matching: find.byType(ProductionSequenceRow));
      expect(tester.widget<ProductionSequenceRow>(unfinished).onLongPress, isNull);
      expect(tester.getCenter(warehouse), warehousePosition);
      expect(find.byTooltip('Ombor: Ombor B'), findsOneWidget);
      await tester.tap(warehouse);
      await tester.pumpAndSettle();
      expect(find.text('Tayyor rulonlar ombori'), findsOneWidget);
      await press('Ombor A');
      expect(find.byTooltip('Ombor: Ombor A'), findsOneWidget);
      await tester.tap(warehouse);
      await tester.pumpAndSettle();
      await press('Ombor B');
      await tester.tap(historyRow);
      await tester.pumpAndSettle();
      expect(find.text('Hali rulon yozilmagan.'), findsOneWidget);
      await closeSheet();
      await tester.flingFrom(
        pages.centerLeft + const Offset(30, 0),
        const Offset(310, 0),
        900,
      );
      await tester.pumpAndSettle();
      expect(tester.getCenter(warehouse), warehousePosition);
      expect(find.byTooltip('Ombor: Ombor B'), findsOneWidget);
      await openActions(queueRow);
      expect(pause, findsNothing);
      expect(detach, findsOneWidget);
      expect(remainder, findsOneWidget);
      await press('Rulonni yechish');
      expect(find.byType(WorkerOrderDetailViewport), findsNWidgets(2));
      expect(find.widgetWithText(TextFormField, 'Astatka'), findsNothing);
      final rollWidth = find.widgetWithText(TextFormField, 'Keng rulon eni');
      expect(tester.widget<TextFormField>(rollWidth).controller!.text, '2500');
      expect(find.text('Buyurtma yoki variant'), findsNothing);
      expect(find.text('Rulon qo‘shish'), findsNothing);
      expect(find.byTooltip('Rulonni olib tashlash'), findsNothing);
      final rollMetres = find.widgetWithText(TextFormField, 'Rulon metraji');
      final rollKg = find.widgetWithText(TextFormField, 'Sof og‘irlik');
      expect(
          tester.widget<TextFormField>(rollMetres).controller!.text, '9500');
      await tester.enterText(rollMetres, '9501');
      await press('Yechishni saqlash');
      expect(find.text('Maksimal metraj 9\u202f500 m'), findsOneWidget);
      await tester.enterText(rollMetres, '9500');
      expect(find.text('PE PR · 60 µm'), findsOneWidget);
      expect(find.text('Ombor · Ombor B'), findsOneWidget);
      await press('Yechishni saqlash');
      expect(find.text('Kamida 0.1 kg kiriting'), findsOneWidget);
      expect(commands.last['action'], 'pause');
      await tester.enterText(rollWidth, '2485mm');
      await tester.enterText(rollMetres, '750m');
      await tester.enterText(rollKg, '23,4kg');
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      await press('Yechishni saqlash');
      expectBluetoothPicker();
      expect(commands.last['action'], 'pause');
      await press('XP-P323B');
      expect(commands.last['action'], 'detach_roll');
      expect(commands.last['warehouse_id'], 'warehouse-b');
      expect(commands.last['bluetooth_printer'], printerSelection);
      expect(commands.last['rolls'], [
        {'width_mm': 2485, 'metres': 750, 'kg': 23.4},
      ]);
      expect(tester.widget<WorkerSheetActionButton>(finish).onPressed, isNull);
      expect(find.text('Bluetooth printer'), findsNothing);
      expect(prints, isEmpty);
      await press('Qayta tekshirish');
      expect(find.text('Bluetooth printer'), findsNothing);
      expect(sheetText('056 · Ikkinchi buyurtma uchun yana 9\u202f250 m aylantiring.'), findsOneWidget);
      expect(sheetText('Rejadagi astatka · 6\u202f000 m'), findsOneWidget);
      expect(prints.single, containsPair('mac_address', address));
      expect(prints.single, containsPair('epc', detachedBarcode));
      expect(prints.single, containsPair('label_kind', 'material_product'));
      expect(prints.single, containsPair('item_name', 'PE PR 2485/60'));
      expect(prints.single, containsPair('warehouse', 'OMBOR B'));
      expect(prints.single, containsPair('manufacturer_name', '-'));
      expect(prints.single, containsPair('progress_qty', 750));
      expect(prints.single, containsPair('gross_qty', 23.4));
      expect(prints.single, containsPair('print_count', 1));
      expect(prints.single, containsPair('material_data_matrix', true));
      expect(find.text('Yechilgan rulonlar'), findsNothing);
      expect(sheetText('750 m · 23.4 kg'), findsNothing);
      expect(find.byIcon(Icons.print_outlined), findsNothing);
      expect(detach, findsNothing);
      await closeSheet();
      await tester.tap(historyTab);
      await tester.pumpAndSettle();
      expect(find.text('1 ta rulon · Tugallanmoqda'), findsOneWidget);
      await tester.tap(historyRow);
      await tester.pumpAndSettle();
      expect(find.text('Rulonlar tarixi'), findsOneWidget);
      expect(sheetText('750 m · 23.4 kg'), findsOneWidget);
      final reprint = find.byKey(const ValueKey('preparation-cutting-reprint'));
      expect(reprint, findsNothing);
      await press('Keng rulon · 2\u202f485 mm');
      expect(find.text('Rulon QR kodi'), findsOneWidget);
      expect(reprint, findsOneWidget);
      expect(labelRequests, isEmpty);
      expect(prints, hasLength(1));
      await closeSheet();
      await tester.ensureVisible(sheetText('750 m · 23.4 kg'));
      await tester.longPress(sheetText('750 m · 23.4 kg'));
      await tester.pumpAndSettle();
      expect(find.byType(RpsQrPreview), findsOneWidget);
      expect(corrections, isEmpty);
      await closeSheet();
      await closeSheet();
      await tester.tap(queueTab);
      await tester.pumpAndSettle();
      await openActions(queueRow);
      expect(detach, findsNothing);
      expect(pause, findsNothing);
      expect(remainder, findsOneWidget);
      await press('Astatka topshirish');
      expect(find.textContaining('Rulondagi astatka avtomatik hisoblanadi.'), findsOneWidget);
      await tester.enterText(
          find.widgetWithText(TextFormField, 'Astatka'), '120m');
      await press('Topshirish');
      expect(find.text('Astatka buyurtmasini tanlang'), findsOneWidget);
      await press('Buyurtmani tanlang');
      await press('055 · Buyurtma · 1\u202f000 mm');
      await press('Topshirish');
      expect(commands.last['remainder_order_id'], 'zakaz-55');
      await press('Tugatish');
      expect(find.text('Avval yechilgan rulonlar'), findsNothing);
      expect(find.text('Yakuniy rulon bor'), findsNothing);
      expect(rollWidth, findsNothing);
      expect(rollMetres, findsNothing);
      expect(rollKg, findsNothing);
      expect(find.widgetWithText(TextFormField, 'Yakuniy astatka'),
          findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await press('Davom ettirish');
      await press('Rulonni yechish');
      expect(tester.widget<TextFormField>(rollWidth).controller!.text, '2500');
      expect(
          tester.widget<TextFormField>(rollMetres).controller!.text, '9250');
      expect(tester.widget<TextFormField>(rollKg).controller!.text, isEmpty);
      await press('Bekor qilish');
      Future<void> confirmFinalRoll() async {
        await press('Tugatish');
        expect(find.text('Avval yechilgan rulonlar'), findsNothing);
        expect(find.text('Yakuniy rulon bor'), findsNothing);
        expect(rollWidth, findsOneWidget);
        expect(rollMetres, findsOneWidget);
        expect(rollKg, findsOneWidget);
        await press('Keng rulon');
        await press('056 · Ikkinchi buyurtma · 490 mm');
        expect(tester.widget<TextFormField>(
            find.widgetWithText(TextFormField, 'Bichilgan rulon eni')).controller!.text, '490');
        await tester.enterText(rollMetres, '9150');
        await tester.enterText(rollKg, '90.5kg');
        await tester.enterText(
            find.widgetWithText(TextFormField, 'Yakuniy astatka'), '0');
        await press('Tugatish');
        expectBluetoothPicker();
        expect(commands.last['action'], 'resume');
      }

      SessionBluetoothPrinter.forget();
      await confirmFinalRoll();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(commands.last['action'], 'resume');
      expect(prints, hasLength(1));

      await confirmFinalRoll();
      await press('XP-P323B');
      expect(prints.map((print) => print['epc']), [
        detachedBarcode,
        finalBarcode,
      ]);
      expect(find.byIcon(Icons.print_outlined), findsNothing);
      expect(prints.last, containsPair('progress_qty', 9150));
      expect(prints.last, containsPair('gross_qty', 90.5));
      expect(commands.last['bluetooth_printer'], printerSelection);

      expect(commands.map((command) => command['action']), [
        'start',
        'pause',
        'detach_roll',
        'detach_roll',
        'remainder',
        'resume',
        'complete'
      ]);
      expect(commands[2], commands[3]);
      expect(commands[2].containsKey('remainder_m'), isFalse);
      expect(commands.last['rolls'], [
        {'order_id': 'zakaz-56', 'width_mm': 490, 'metres': 9150, 'kg': 90.5}
      ]);
      expect(commands.last['remainder_m'], 0);
      expect(commands.last.containsKey('remainder_order_id'), isFalse);
      expect(find.textContaining('aylantiring.'), findsNothing);
      expect(commands.last['warehouse_id'], 'warehouse-b');
      expect(find.text('055 · Buyurtma · Astatka'), findsOneWidget);
      expect(find.text('Jami astatka: 120 m'), findsOneWidget);
      expect(sheetText('750 m · 23.4 kg'), findsOneWidget);
      (nextJob['plan'] as Map).remove('preparation_formula');
      await closeSheet();
      expect(queueRow, findsNothing);
      await tester.tap(historyTab);
      await tester.pumpAndSettle();
      expect(find.text('2 ta rulon · Tugallangan'), findsNWidgets(2));
      final other = find.byKey(const ValueKey('preparation-history-job-27'));
      await tester.tap(other);
      await tester.pumpAndSettle();
      final history = find.byKey(const ValueKey('worker-wip-history-sheet'));
      Future<void> scrollTo(Finder target, {bool up = false}) async {
        final scrollable = find.descendant(
          of: history,
          matching: find.byType(Scrollable),
        ).first;
        await tester.scrollUntilVisible(target, up ? -120 : 120,
            scrollable: scrollable);
        await tester.pumpAndSettle();
      }

      final direct = find.byKey(const ValueKey('worker-wip-item-1'));
      expect(sheetText('Qayd etilgan astatka: 5\u202f000 m'), findsOneWidget);
      expect(sheetText('01 · Asal Choy · Astatka'), findsOneWidget);
      await scrollTo(direct);
      expect(
          find.descendant(
              of: direct, matching: find.text('10\u202f000 m · 80 kg')),
          findsOneWidget);
      expect(find.descendant(of: direct, matching: find.text('5\u202f000 m')),
          findsNWidgets(2));
      final search = find.byTooltip('QR orqali rulon qidirish');
      final headingTop = tester.getTopLeft(sheetText('Rulonlar tarixi')).dy;
      final headingBottom = tester.getBottomLeft(find.textContaining('Bichim #27 ·')).dy;
      expect(tester.getCenter(search).dy, closeTo((headingTop + headingBottom) / 2, 1));
      await tester.tap(search);
      await tester.pumpAndSettle();
      await tester.enterText(
          find.widgetWithText(TextField, 'Rulon QR kodini kiriting'),
          detachedBarcode);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(direct, findsNothing);
      expect(find.byKey(const ValueKey('worker-wip-show-all')), findsOneWidget);
      await press('Keng rulon · 2\u202f485 mm');
      expect(find.byType(RpsQrPreview), findsOneWidget);
      expect(reprint, findsNothing);
      await closeSheet();
      await closeSheet();
      await tester.tap(historyRow);
      await tester.pumpAndSettle();
      expect(history, findsOneWidget);
      expect(tester.widget<ListView>(history).shrinkWrap, isTrue);
      expect(sheetText('055 · Buyurtma'), findsOneWidget);
      expect(sheetText('056 · Ikkinchi buyurtma'), findsOneWidget);
      final planCard = find.ancestor(
          of: sheetText('Bichim rejasi'), matching: find.byType(Card));
      expect(planCard, findsOneWidget);
      expect(find.descendant(of: planCard, matching: find.byType(PreparationOverrunNote)),
          findsNothing);
      final planned = sheetText('Rejadagi astatka · 6\u202f000 m');
      expect(planned, findsOneWidget);
      expect(tester.getTopLeft(planned).dy,
          lessThan(tester.getTopLeft(sheetText('056 · Ikkinchi buyurtma')).dy));
      final summary = find.byKey(const ValueKey('worker-wip-count'));
      expect(tester.getTopLeft(summary).dy - tester.getBottomLeft(planCard).dy,
          inInclusiveRange(0, 8));
      expect(sheetText(formatUnixSecondsLocalDateTime(1800000000)),
          findsOneWidget);
      expect(sheetText('Jami metraj: 9\u202f900 m'), findsOneWidget);
      expect(sheetText('Qayd etilgan astatka: 120 m'), findsOneWidget);
      expect(sheetText('055 · Buyurtma · Astatka'), findsOneWidget);
      await scrollTo(summary);
      final newest = find.byKey(const ValueKey('worker-wip-item-1'));
      expect(tester.getTopLeft(newest).dy - tester.getBottomLeft(summary).dy,
          inInclusiveRange(0, 8));
      const values = ['750 m · 23.4 kg', '9\u202f150 m · 90.5 kg'];
      for (final i in [1, 0]) {
        final card = find.byKey(ValueKey('worker-wip-item-$i'));
        await scrollTo(card);
        expect(find.descendant(of: card, matching: find.text(values[i])),
            findsOneWidget);
      }
      expect(find.byKey(const ValueKey('worker-wip-search-qr')), findsOneWidget);
      await scrollTo(sheetText('9\u202f150 m · 90.5 kg'), up: true);
      expect(find.text('Ishni qayta ochish'), findsNothing);
      await tester.longPress(sheetText('9\u202f150 m · 90.5 kg'));
      await tester.pumpAndSettle();
      expect(corrections, isEmpty);
      expect(find.text('Ishni qayta ochish'), findsNothing);
      expect(tester.widget<RpsQrPreview>(find.byType(RpsQrPreview)).payload, finalBarcode);
      expect(labelRequests, isEmpty);
      await tester.ensureVisible(reprint);
      await tester.tap(reprint);
      await tester.pumpAndSettle();
      expect(labelRequests.single, {'barcode': finalBarcode, ...printerSelection});
      expect(prints.last, containsPair('epc', finalBarcode));
      await closeSheet();
      await press('Keng rulon · 2\u202f485 mm');
      expect(tester.widget<RpsQrPreview>(find.byType(RpsQrPreview)).payload, detachedBarcode);
      expect(labelRequests, hasLength(1));
      expect(prints, hasLength(3));
      SessionBluetoothPrinter.forget();
      await tester.ensureVisible(reprint);
      await tester.tap(reprint);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expectBluetoothPicker();
      await press('XP-P323B');
      expect(labelRequests, [
        {'barcode': finalBarcode, ...printerSelection},
        {'barcode': detachedBarcode, ...printerSelection},
      ]);
      expect(prints, hasLength(4));
      expect(prints.last, containsPair('epc', detachedBarcode));
      expect(prints.last, containsPair('warehouse', 'OMBOR B'));
      // A mismatched saved label must never reach the printer.
      await tester.tap(reprint);
      await tester.pumpAndSettle();
      expect(labelRequests.last['barcode'], detachedBarcode);
      expect(find.text('Yorliq tanlangan rulonga mos kelmadi.'), findsOneWidget);
      expect(prints, hasLength(4));
      await closeSheet();
      await closeSheet();
      await tester.longPress(historyRow);
      await tester.pumpAndSettle();
      final selector = {
        'action': 'reopen',
        'apparatus': 'preparation',
        'order_id': '25',
        'batch_id': job['revision'].toString(),
      };
      expect(corrections.single, selector);
      final reopen = find.byKey(const ValueKey('worker-reactivate-completed-work'));
      expect(tester.widget<FilledButton>(reopen).onPressed, isNull);
      expect(find.textContaining('Bichim #25 ·'), findsOneWidget);
      expect(find.textContaining('Buyurtma yopilgan'), findsOneWidget);
      expect(find.byKey(const ValueKey('worker-reactivate-denial-details')), findsNothing);
      expect(find.text('Rulon tafsilotlari va QR'), findsNothing);
      expect(find.textContaining(finalBarcode), findsNothing);
      await closeSheet();
      await tester.longPress(historyRow);
      await tester.pumpAndSettle();
      expect(corrections.last, selector);
      expect(find.textContaining(detachedBarcode), findsNothing);
      expect(find.text('Rulonlar tarixi'), findsNothing);
      await tester.tap(reopen);
      await tester.pumpAndSettle();
      expect(corrections, [selector, selector]);
      await tester.tap(find.byKey(const ValueKey('worker-reactivate-confirm')));
      await tester.pumpAndSettle();
      expect(corrections, hasLength(3));
      expect(corrections.last['target']['token'], 'e' * 64);
      expect(find.text('Rulonlar tarixi'), findsNothing);
      await tester.tap(queueTab);
      await tester.pumpAndSettle();
      // The remaining pending job cannot start even at the head of the queue.
      expect(find.textContaining('Formula kerak'), findsOneWidget);
      await tester.tap(nextRow);
      await tester.pumpAndSettle();
      expect(sheetText('Shnek formulasi biriktirilmagan.'), findsOneWidget);
      expect(action('Boshlash'), findsNothing);
      nextJob['status'] = 'paused';
      nextJob['worker_id'] = 'other-worker';
      await closeSheet();
      final nextSequence = find.descendant(
          of: nextRow, matching: find.byType(ProductionSequenceRow));
      expect(tester.widget<ProductionSequenceRow>(nextSequence).onLongPress,
          isNull);
      await tester.tap(nextRow);
      await tester.pumpAndSettle();
      expect(finish, findsNothing);
      expect(find.text('Bu bichimni boshqa ishchi boshlagan.'), findsOneWidget);
      nextJob['worker_id'] = 'cut-worker';
      await closeSheet();
      await tester.tap(nextRow);
      await tester.pumpAndSettle();
      expect(action('Davom ettirish'), findsNothing);
      expect(finish, findsOneWidget);
      await press('Tugatish');
      expect(find.text('Yakuniy rulon bor'), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.menu_rounded));
      await tester.pumpAndSettle();
      await press('Kunlik ish');
      expect(
        tester
            .widgetList<GroupedInfoRow>(find.byType(GroupedInfoRow))
            .map((r) => (r.label, r.value)),
        [
          ('Bichimlar', '1'),
          ('Rulonlar', '2'),
          ('Metraj', '9\u202f900 m'),
          ('Astatka', '120 m'),
        ],
      );
      await tester.tap(find.byKey(const ValueKey('preparation-cut-job-25')));
      await tester.pumpAndSettle();
      expect(find.text('Jami astatka: 120 m'), findsOneWidget);
      expect(finish, findsNothing);
      await closeSheet();
      expect(find.text('2 ta rulon · 9\u202f900 m'), findsOneWidget);
      expect(find.byIcon(Icons.menu), findsOneWidget);
      await tester.tap(find.byIcon(Icons.menu));
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(
        of: find.byType(NavigationDrawer),
        matching: find.text('Profil'),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Tayyorlov ishchisi'), findsWidgets);
      expect(find.byIcon(Icons.menu), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
        () => MockClient((request) async {
              final path = request.url.path;
              final Object data;
              if (path.endsWith('/cutting/queue')) {
                data = {
                  'jobs': [if (job['status'] != 'completed') job, nextJob],
                  'warehouses': [
                    {'id': 'warehouse-a', 'name': 'Ombor A'},
                    {'id': 'warehouse-b', 'name': 'Ombor B'},
                  ],
                };
              } else if (path.endsWith('/cutting/history')) {
                expect(request.method, 'GET');
                expect(request.url.queryParameters['limit'], '10');
                final hasHistory = commands.any((command) =>
                    command['action'] == 'pause' ||
                    command['action'] == 'complete');
                data = {
                  'jobs': [
                    if (hasHistory) job,
                    if (job['status'] == 'completed')
                      {
                        ...job,
                        'id': 27,
                        'worker_id': 'other-worker',
                        'plan': nextJob['plan'],
                        'reported_remainder_m': 0,
                        'order_remainders': {},
                        'completion': {
                          'remainder_m': 0,
                          'note': 'Sinov bichimi',
                          'rolls': [
                            ...(job['detached_rolls'] as List),
                            {
                              'order_id': 'a',
                              'width_mm': 1000,
                              'metres': 10000,
                              'kg': 80,
                              'barcode': finalBarcode,
                              'astatka': {'metres': '5000'},
                            },
                          ],
                        },
                      },
                  ],
                };
              } else if (path.endsWith('/cutting/correction')) {
                final body = jsonDecode(request.body) as Map<String, dynamic>;
                corrections.add(body);
                data = body.containsKey('target')
                    ? {'applied': true}
                    : corrections.length == 1
                        ? {'available': false, 'denial_reason': 'order_closed'}
                        : {
                            'available': true,
                            'target': {
                              'order_id': '25',
                              'apparatus': 'preparation',
                              'batch_id': job['revision'].toString(),
                              'stage_node_id': 'reopen',
                              'session_id': 'work',
                              'token': 'e' * 64,
                            },
                          };
              } else if (path.endsWith('/cutting/queue/25/label')) {
                expect(request.method, 'POST');
                final body = jsonDecode(request.body) as Map<String, dynamic>;
                labelRequests.add(body);
                data = preparedLabel(labelRequests.length == 3
                    ? finalBarcode
                    : body['barcode'] as String);
              } else if (path.endsWith('/worker-apparatus')) {
                data = {'apparatus': 'preparation'};
              } else if (path.endsWith('/cutting/daily')) {
                data = {
                  'date': '2026-12-07',
                  'jobs': [if (job['status'] == 'completed') job]
                };
              } else if (path.endsWith('/cutting/queue/25/action')) {
                final command =
                    jsonDecode(request.body) as Map<String, dynamic>;
                final replay = commands.any(
                    (saved) => saved['request_id'] == command['request_id']);
                commands.add(command);
                if (replay) {
                  return http.Response(
                    jsonEncode({
                      'job': job,
                      'print': preparedLabel(detachedBarcode),
                    }),
                    200,
                    headers: {'content-type': 'application/json'},
                  );
                }
                expect(command['revision'], job['revision']);
                job['revision'] = (job['revision'] as int) + 1;
                switch (command['action']) {
                  case 'start' || 'resume':
                    job['worker_id'] = 'cut-worker';
                    job['status'] = 'in_progress';
                    job['roll_detached'] = false;
                  case 'pause':
                    job['status'] = 'paused';
                  case 'remainder':
                    job['reported_remainder_m'] = command['remainder_m'];
                    job['order_remainders'] = {
                      command['remainder_order_id']: command['remainder_m'],
                    };
                  case 'detach_roll':
                    job['status'] = 'paused';
                    job['roll_detached'] = true;
                    job['detached_rolls'] = [
                      ...job['detached_rolls'] as List,
                      for (final roll in command['rolls'] as List)
                        {
                          ...roll as Map,
                          'barcode': detachedBarcode,
                        },
                    ];
                    // ERP saved the command before the response failed.
                    return http.Response('{"error":"offline"}', 503);
                  case 'complete':
                    job['status'] = 'completed';
                    job['completed_at'] = 1800000000;
                    job['completion'] = {
                      ...command,
                      'rolls': [
                        ...job['detached_rolls'] as List,
                        for (final roll in command['rolls'] as List)
                          {
                            ...roll as Map,
                            'barcode': finalBarcode,
                          },
                      ],
                    };
                }
                data = {
                  'job': job,
                  if (command['action'] == 'complete')
                    'print': preparedLabel(finalBarcode),
                };
              } else {
                throw StateError('Unexpected request: $path');
              }
              return http.Response(jsonEncode(data), 200,
                  headers: {'content-type': 'application/json; charset=utf-8'});
            })).whenComplete(() {
      debugDefaultTargetPlatformOverride = initialPlatform;
    });
  });
}
