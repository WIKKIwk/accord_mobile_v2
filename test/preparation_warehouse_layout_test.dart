import 'dart:convert';

import 'package:accord_mobile_v2/src/app/app_router.dart';
import 'package:accord_mobile_v2/src/core/api/mobile_api.dart';
import 'package:accord_mobile_v2/src/core/inventory/inventory_view_store.dart';
import 'package:accord_mobile_v2/src/core/localization/app_localizations.dart';
import 'package:accord_mobile_v2/src/core/session/state/app_session.dart';
import 'package:accord_mobile_v2/src/core/test_mode/test_mode_controller.dart';
import 'package:accord_mobile_v2/src/core/theme/app_theme.dart';
import 'package:accord_mobile_v2/src/core/widgets/cards/summary_card.dart';
import 'package:accord_mobile_v2/src/features/preparation/presentation/preparation_screen.dart';
import 'package:accord_mobile_v2/src/features/preparation/models/preparation_models.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await TestModeController.instance.setEnabled(false);
    InventoryViewStore.debugOverride = InventoryViewStore(liveEnabled: () => false);
    AppSession.instance.token = 'token';
    AppSession.instance.profile = const SessionProfile(
      role: UserRole.tayyorlovMasteri,
      displayName: 'Master',
      legalName: '',
      ref: 'prep-1',
      phone: '',
      avatarUrl: '',
      capabilities: ['preparation.access'],
    );
  });
  tearDown(() {
    InventoryViewStore.debugOverride?.reset();
    InventoryViewStore.debugOverride = null;
    AppSession.instance.token = null;
    AppSession.instance.profile = null;
  });

  testWidgets('home cards match admin shortcuts and hide counts',
      (tester) async {
    tester.view.physicalSize = const Size(390, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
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
        home: PreparationScreen(),
      ));
      await tester.pumpAndSettle();

      expect(find.byType(SummaryCard), findsNWidgets(9));
      for (final heading in ['Ishlab chiqarish', 'Ombor', 'Ma’lumotnomalar']) {
        expect(find.text(heading), findsNothing);
      }
      const titles = [
        'Buyurtmalar va bichim',
        'Ishlab chiqarish navbati',
        'Opening WIP',
        'Ishlab chiqarish jurnali',
        'Ombor qoldiqlari',
        'Ombor harakatlari',
        'Paddonlar',
        'Xomashyo katalogi',
        'Formulalar',
      ];
      expect(tester.widgetList<SummaryCard>(find.byType(SummaryCard))
          .map((card) => card.title), titles);
      for (final title in titles) {
        final finder = find.ancestor(
          of: find.text(title),
          matching: find.byType(SummaryCard),
        );
        final card = tester.widget<SummaryCard>(finder);
        expect(card.showChevron, isTrue, reason: title);
        expect(card.leading, isNull, reason: title);
        expect(card.padding, isNull, reason: title);
        expect(card.elevation, 4, reason: title);
        expect(card.value, isEmpty, reason: title);
        expect(card.onTap, isNotNull, reason: title);
        expect(
          find.descendant(
              of: finder, matching: find.byIcon(Icons.chevron_right_rounded)),
          findsOneWidget,
          reason: title,
        );
      }
      expect(find.text('Ombor tanlang'), findsNothing);
      expect(tester.takeException(), isNull);
    }, () => MockClient((request) async {
          expect(request.url.path, '/v1/mobile/preparation/snapshot');
          return http.Response(
            jsonEncode({
              'warehouses': ['Ombor A', 'Ombor B'],
              'assigned_warehouses': ['Ombor A', 'Ombor B'],
              'material_warehouses': ['Ombor A', 'Ombor B'],
              'materials': [],
              'orders': [
                {'id': 'O1', 'code': '001', 'title': 'Test', 'order_kg': '10', 'saved': false},
                {'id': 'O2', 'code': '002', 'title': 'Test', 'order_kg': '20', 'saved': false},
              ],
              'history': [
                {'id': 'H1'},
                {'id': 'H2'},
                {'id': 'H3'},
              ],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }));
  });

  test('warehouse assignment sends and parses the preparation role', () async {
    await http.runWithClient(() async {
      final result = await MobileApi.instance.adminAssignWarehouse(
        warehouse: ' Tayyorlov ombori ',
        principalRole: UserRole.tayyorlovMasteri,
        principalRef: ' prep-1 ',
        displayName: 'Master',
      );
      expect(result.principalRole, UserRole.tayyorlovMasteri);
      expect(result.principalRef, 'prep-1');
      expect(result.warehouse, 'Tayyorlov ombori');
    },
        () => MockClient((request) async {
              expect(request.method, 'POST');
              expect(
                  request.url.path, '/v1/mobile/admin/warehouses/assignments');
              expect(request.headers['Authorization'], 'Bearer token');
              expect(jsonDecode(request.body), {
                'warehouse': 'Tayyorlov ombori',
                'principal_role': 'tayyorlov_masteri',
                'principal_ref': 'prep-1',
                'display_name': 'Master',
              });
              return http.Response(request.body, 200);
            }));
  });

  for (final rejection in [
    (
      status: 400,
      body: '{"error":"warehouse_assignee_not_allowed"}',
      code: 'warehouse_assignee_not_allowed',
      message: 'Bu rolga ombor biriktirishga server ruxsat bermadi',
    ),
    (
      status: 502,
      body: '<html>Bad gateway</html>',
      code: 'warehouse_assignment_failed',
      message: 'Ombor biriktirilmadi (HTTP 502)',
    ),
  ]) {
    test('warehouse assignment preserves error ${rejection.status}', () async {
      await http.runWithClient(() async {
        await expectLater(
          MobileApi.instance.adminAssignWarehouse(
            warehouse: 'Tayyorlov ombori',
            principalRole: UserRole.tayyorlovMasteri,
            principalRef: 'prep-1',
            displayName: 'Master',
          ),
          throwsA(isA<MobileApiException>()
              .having((e) => e.code, 'code', rejection.code)
              .having((e) => e.message, 'message', rejection.message)
              .having((e) => e.statusCode, 'status', rejection.status)),
        );
      },
          () => MockClient((_) async => http.Response(
                rejection.body,
                rejection.status,
              )));
    });
  }

  for (final width in [320.0, 375.0]) {
    for (final textScale in [1.0, 1.4]) {
      testWidgets('preparation fits phone $width at text scale $textScale',
          (tester) async {
        tester.view.physicalSize = Size(width, 812);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        var warehouses = <String>[];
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
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(textScale),
              ),
              child: child!,
            ),
            home: const PreparationScreen(),
            onGenerateRoute: AppRouter.onGenerateRoute,
            routes: {
              AppRoutes.supplySequence: (_) => Scaffold(
                    appBar: AppBar(),
                    body: const Text('Ketma-ketlik'),
                  ),
            },
          ));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.textContaining('Sizga ombor biriktirilmagan.'),
              findsOneWidget);
          expect(find.text('Ombor tanlang'), findsNothing);
          final label =
              tester.renderObject<RenderParagraph>(find.text('Buyurtmalar va bichim'));
          final boxes = label.getBoxesForSelection(
            const TextSelection(baseOffset: 0, extentOffset: 8),
          );
          expect(boxes, isNotEmpty);
          expect(boxes.map((box) => box.top).toSet().length,
              lessThanOrEqualTo(textScale == 1 ? 1 : 2));
          expect(label.didExceedMaxLines, isFalse);

          final orders = find.text('Buyurtmalar va bichim');
          await tester.ensureVisible(orders);
          await tester.pumpAndSettle();
          await tester.tap(orders);
          await tester.pumpAndSettle();
          expect(find.text('Ketma-ketlik'), findsOneWidget);
          expect(find.text('Order tanlang'), findsNothing);
          await tester.tap(find.byType(BackButton));
          await tester.pumpAndSettle();
          final transfers = find.text('Ombor harakatlari');
          await tester.ensureVisible(transfers);
          await tester.pumpAndSettle();
          await tester.tap(transfers);
          await tester.pumpAndSettle();
          expect(tester.widget<TabBar>(find.byType(TabBar)).controller!.index, 0);
          final history = find.text('Harakatlar tarixi');
          await tester.ensureVisible(history);
          await tester.pumpAndSettle();
          await tester.tap(history);
          await tester.pumpAndSettle();
          expect(find.text('Ombor harakatlari'), findsOneWidget);
          expect(find.text('Tarixda yozuv topilmadi'), findsOneWidget);
          final transferTabHeight = tester.getSize(find.byType(TabBar)).height;
          await tester.tap(find.byIcon(Icons.arrow_back_rounded));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          warehouses = ['Tayyorlov ombori'];
          expect(find.byIcon(Icons.refresh), findsNothing);
          final homeList = find.byType(ListView).first;
          tester.state<ScrollableState>(find.descendant(
            of: homeList, matching: find.byType(Scrollable),
          ).first).position.jumpTo(0);
          await tester.pumpAndSettle();
          await tester.fling(homeList, const Offset(0, 600), 1000);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final warehouseCard = find.widgetWithText(SummaryCard, 'Ombor qoldiqlari');
          expect(warehouseCard, findsOneWidget);
          expect(find.textContaining('Sizga ombor biriktirilmagan.'),
              findsNothing);
          await tester.ensureVisible(warehouseCard);
          await tester.pumpAndSettle();
          await tester.tap(warehouseCard);
          await tester.pumpAndSettle();
          expect(find.text('Ombor: Tayyorlov ombori'), findsOneWidget);
          expect(tester.takeException(), isNull);
          expect(find.text('Ombor qoldiqlari'), findsOneWidget);
          await tester.tap(find.byKey(const ValueKey('app-search-open')));
          await tester.pumpAndSettle();
          expect(find.text('Ombordan xomashyo qidirish'), findsOneWidget);
          expect(tester.widget<EditableText>(find.byType(EditableText))
              .focusNode.hasFocus, isTrue);
          await tester.tap(find.byIcon(Icons.close_rounded).first);
          await tester.pumpAndSettle();
          expect(find.text('Ombor qoldiqlari'), findsOneWidget);
          expect(find.text('Bu omborda hali kirim yo‘q.'), findsOneWidget);
          expect(tester.getSize(find.byType(TabBar)).height, transferTabHeight);
          for (final shortcut in ['Transferlar', 'Katalog', 'Tarix']) {
            expect(find.text(shortcut), findsNothing);
          }
          await tester.tap(
            find.byKey(const ValueKey('app-primary-navigation-button')),
          );
          await tester.pumpAndSettle();
          expect(find.text('Xomashyo kirimi'), findsOneWidget);
          expect(find.text('Homashyo qo‘shish'), findsNothing);
          expect(find.text('Ishlab chiqarish jurnali'), findsNothing);
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpAndSettle();
        },
            () => MockClient((request) async {
                  final path = request.url.path;
                  if (path.endsWith('/inventory/locations') ||
                      path.endsWith('/inventory/transfers')) {
                    return http.Response('[]', 200);
                  }
                  if (path.endsWith('/preparation/history')) {
                    return http.Response('{"entries":[]}', 200);
                  }
                  expect(path, '/v1/mobile/preparation/snapshot');
                  return http.Response(
                      jsonEncode({
                        'warehouses': warehouses,
                        'assigned_warehouses': warehouses,
                        'assigned_warehouse_ids': {
                          for (final warehouse in warehouses)
                            warehouse: 'warehouse:test',
                        },
                        'material_warehouses': warehouses,
                        'materials': [],
                        'orders': [],
                        'history': [],
                      }),
                      200,
                      headers: {
                        'content-type': 'application/json; charset=utf-8'
                      });
                }));
      });
    }
  }

  for (final shared in [false, true]) {
    testWidgets('shared=$shared warehouse requires scale from FAB and detail',
        (tester) async {
      var manualReceipts = 0;
      var scaleEntries = 0;
      final assigned = ['Tayyorlov ombori', if (shared) 'Omborchi ombori'];
      final materials = [
        PreparationMaterial.fromJson({
          'item_code': 'RAW-1',
          'name': 'Kley',
          'can_receive': false,
          'balances': [
            {'warehouse': 'Omborchi ombori', 'kg': '25'}
          ],
        })
      ];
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
          AppRoutes.gscaleMode: (context) {
            expect(
                ModalRoute.of(context)!.settings.arguments, 'Omborchi ombori');
            scaleEntries++;
            return Scaffold(appBar: AppBar(), body: const Text('QR kirim'));
          }
        },
        home: PreparationWarehouseScreen(
          warehouses: const ['Tayyorlov ombori', 'Omborchi ombori'],
          assignedWarehouses: assigned,
          materialWarehouses: const ['Tayyorlov ombori'],
          initialWarehouse: 'Omborchi ombori',
          materials: materials,
          history: const [],
          locked: false,
          onWarehouseSelected: (_) {},
          onReceive: (_) async {
            manualReceipts++;
          },
          onReload: () async {},
          freshMaterials: () => materials,
          freshHistory: () => const [],
          freshAssignedWarehouses: () => assigned,
          freshMaterialWarehouses: () => const ['Tayyorlov ombori'],
        ),
      ));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('app-primary-navigation-button')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Xomashyo kirimi'), findsNothing);
      expect(find.text('Homashyo qo‘shish'), findsNothing);
      expect(find.text('Rulonni tortish'), findsOneWidget);
      await tester.tap(find.text('Rulonni tortish'));
      await tester.pumpAndSettle();
      expect(find.text('QR kirim'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kley'));
      await tester.pumpAndSettle();
      expect(find.text('Kirim qilish'), findsNothing);
      await tester.tap(find.byKey(const Key('preparation-detail-kirim')));
      await tester.pumpAndSettle();
      expect(find.text('QR kirim'), findsOneWidget);
      expect(scaleEntries, 2);
      expect(manualReceipts, 0);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      Navigator.of(tester.element(find.byKey(const Key('preparation-detail-kirim')))).pop();
      await tester.pumpAndSettle();
      await tester
          .tap(find.byKey(const ValueKey('preparation-warehouse-filter-chip')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey(
          'preparation-warehouse-filter-option-Tayyorlov ombori')));
      await tester.pumpAndSettle();
      await tester
          .tap(find.byKey(const ValueKey('app-primary-navigation-button')));
      await tester.pumpAndSettle();
      expect(find.text('Xomashyo kirimi'), findsOneWidget);
      expect(find.text('Homashyo qo‘shish'), findsNothing);
      expect(find.text('Rulonni tortish'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('section coverage uses only the selected warehouse and section kg',
      (tester) async {
    final session = AppSession.instance;
    final workspace = PreparationWorkspace('section-a', session.profile!);
    session.profile = SessionProfile.fromJson({
      'role': 'director',
      'ref': 'director-1',
      'capabilities': ['director.access'],
    });
    session.enterPreparation(workspace);
    addTearDown(() => session.leavePreparation(workspace));
    final materials = [
      PreparationMaterial.fromJson({
        'item_code': 'PREP-1',
        'name': 'Seriyo',
        'balances': [
          {'warehouse': 'A', 'kg': '500'},
          {'warehouse': 'B', 'kg': '300'},
        ],
        'section_coverage': [
          {'warehouse': 'A', 'kg': 12, 'used_30': 60},
          {'warehouse': 'B', 'kg': 80, 'used_30': 20},
        ],
      }),
      PreparationMaterial.fromJson({
        'item_code': 'PREP-2',
        'name': 'Other',
        'section_coverage': [
          {'warehouse': 'A', 'kg': 20, 'used_30': null},
          {'warehouse': 'B', 'kg': 20, 'shared': true},
        ],
      }),
    ];
    const warehouses = ['A', 'B'];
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
      home: PreparationWarehouseScreen(
        warehouses: warehouses,
        assignedWarehouses: warehouses,
        materialWarehouses: warehouses,
        initialWarehouse: 'A',
        materials: materials,
        history: const [],
        locked: false,
        onWarehouseSelected: (_) {},
        onReceive: (_) async {},
        onReload: () async {},
        freshMaterials: () => materials,
        freshHistory: () => const [],
        freshAssignedWarehouses: () => warehouses,
        freshMaterialWarehouses: () => warehouses,
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('12 kg'), findsOneWidget);
    expect(find.text('500 kg'), findsNothing);
    expect(find.text('Bo‘lim · ≈ 6 kun'), findsOneWidget);
    expect(find.textContaining('30 kunlik sarf yo‘q'), findsOneWidget);
    await tester.tap(
        find.byKey(const ValueKey('preparation-warehouse-filter-chip')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(
        const ValueKey('preparation-warehouse-filter-option-B')));
    await tester.pumpAndSettle();
    expect(find.text('80 kg'), findsOneWidget);
    expect(find.text('Bo‘lim · ≈ 120 kun'), findsOneWidget);
    expect(find.textContaining('≈ 6 kun'), findsNothing);
    expect(find.textContaining('Qoldiq ajratilmagan'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('warehouse list applies each warehouse material scope',
      (tester) async {
    final materials = [
      PreparationMaterial.fromJson({
        'item_code': 'SERIYO-1',
        'name': 'Seriyo own',
        'can_receive': true,
        'visible_warehouses': ['Own ombor'],
        'balances': [
          {'warehouse': 'Own ombor', 'kg': '12'},
        ],
      }),
      PreparationMaterial.fromJson({
        'item_code': 'RULON-1',
        'name': 'Rulon other role',
        'can_receive': false,
        'visible_warehouses': ['Shared ombor'],
        'balances': [
          {'warehouse': 'Shared ombor', 'kg': '25'},
        ],
      }),
    ];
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
      home: PreparationWarehouseScreen(
        warehouses: const ['Own ombor', 'Shared ombor'],
        assignedWarehouses: const ['Own ombor', 'Shared ombor'],
        materialWarehouses: const ['Own ombor'],
        initialWarehouse: 'Own ombor',
        materials: materials,
        history: const [],
        locked: false,
        onWarehouseSelected: (_) {},
        onReceive: (_) async {},
        onReload: () async {},
        freshMaterials: () => materials,
        freshHistory: () => const [],
        freshAssignedWarehouses: () => const ['Own ombor', 'Shared ombor'],
        freshMaterialWarehouses: () => const ['Own ombor'],
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Seriyo own'), findsOneWidget);
    expect(find.text('Rulon other role'), findsNothing);

    await tester.tap(
      find.byKey(const ValueKey('preparation-warehouse-filter-chip')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(
        const ValueKey('preparation-warehouse-filter-option-Shared ombor')));
    await tester.pumpAndSettle();
    expect(find.text('Seriyo own'), findsNothing);
    expect(find.text('Rulon other role'), findsOneWidget);
  });
}
