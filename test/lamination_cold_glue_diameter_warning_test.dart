import 'package:accord_mobile_v2/src/core/api/mobile_api.dart';
import 'package:accord_mobile_v2/src/core/cache/order_image_cache.dart';
import 'package:accord_mobile_v2/src/core/cache/order_image_disk_store_stub.dart';
import 'package:accord_mobile_v2/src/core/cache/production_snapshot_store.dart';
import 'package:accord_mobile_v2/src/core/localization/app_localizations.dart';
import 'package:accord_mobile_v2/src/core/session/session.dart';
import 'package:accord_mobile_v2/src/core/test_mode/test_mode_controller.dart';
import 'package:accord_mobile_v2/src/features/production/logic/production_map_chain.dart';
import 'package:accord_mobile_v2/src/features/production/models/production_map_models.dart';
import 'package:accord_mobile_v2/src/features/production/presentation/orders/production_orders_screen.dart';
import 'package:accord_mobile_v2/src/features/production/state/order_page_cache.dart';
import 'package:accord_mobile_v2/src/features/production/state/sequence_apparatus_store.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'production_snapshot_test_backend.dart';

const _print7Id = 'apparatus:default:bosma_7';
const _extruderId = 'apparatus:default:asset-004';
const _lamination1Id = 'apparatus:default:asset-007';
const _lamination2Id = 'apparatus:default:asset-008';
const _coldGlueId = 'apparatus:default:holodniy_kley';
const _rezkaId = 'apparatus:default:asset-010';

const _catalog = <AdminApparatus>[
  AdminApparatus(
    id: _print7Id,
    name: '7 ta rangli bosma aparat',
    operation: 'print',
    technology: 'rotogravure',
  ),
  AdminApparatus(
    id: _extruderId,
    name: 'Extruder laminatsiya',
    operation: 'laminate',
    technology: 'extrusion_lamination',
  ),
  AdminApparatus(
    id: _lamination1Id,
    name: 'Laminatsiya 1',
    operation: 'laminate',
    technology: 'adhesive_lamination',
  ),
  AdminApparatus(
    id: _lamination2Id,
    name: 'Laminatsiya 2',
    operation: 'laminate',
    technology: 'adhesive_lamination',
  ),
  AdminApparatus(
    id: _coldGlueId,
    name: 'Holodniy kley aparat',
    operation: 'glue',
    technology: 'cold_glue',
  ),
  AdminApparatus(
    id: _rezkaId,
    name: 'Rezka',
    operation: 'cut',
    technology: 'slitting',
  ),
];

ProductionMapNode _node(
  String id,
  String kind,
  String title, {
  String apparatusId = '',
  String alternativeGroupId = '',
}) {
  return ProductionMapNode(
    id: id,
    kind: kind,
    title: title,
    apparatusId: apparatusId,
    alternativeGroupId: alternativeGroupId,
  );
}

ProductionMapDefinition _buildMap({
  required String id,
  required List<ProductionMapNode> nodes,
  required List<ProductionMapEdge> edges,
}) {
  return ProductionMapDefinition(
    id: id,
    productCode: 'TEST',
    title: 'Test order',
    nodes: nodes,
    edges: edges,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('productionMapLaminationColdGlueWarning', () {
    test('returns 600 mm warning when lamination directly feeds cold glue', () {
      final map = _buildMap(
        id: 'zakaz-lam-cold-glue',
        nodes: [
          _node('start', 'start', 'Start'),
          _node('print', 'apparatus', '7 ta rangli bosma aparat',
              apparatusId: _print7Id),
          _node('lam', 'apparatus', 'Laminatsiya 1',
              apparatusId: _lamination1Id),
          _node('glue', 'apparatus', 'Holodniy kley aparat',
              apparatusId: _coldGlueId),
          _node('cut', 'apparatus', 'Rezka', apparatusId: _rezkaId),
          _node('end', 'end', 'End'),
        ],
        edges: const [
          ProductionMapEdge(from: 'start', to: 'print'),
          ProductionMapEdge(from: 'print', to: 'lam'),
          ProductionMapEdge(from: 'lam', to: 'glue'),
          ProductionMapEdge(from: 'glue', to: 'cut'),
          ProductionMapEdge(from: 'cut', to: 'end'),
        ],
      );

      final warning = productionMapLaminationColdGlueWarning(
        map: map,
        station: _lamination1Id,
        stageNodeId: 'lam',
        apparatusCatalog: _catalog,
      );

      expect(warning, isNotNull);
      expect(warning!.nextApparatusId, _coldGlueId);
      expect(warning.nextApparatusName, 'Holodniy kley aparat');
      expect(warning.maxDiameterMm, 600);
    });

    test('returns null when lamination is followed by cutting instead', () {
      final map = _buildMap(
        id: 'zakaz-lam-rezka',
        nodes: [
          _node('start', 'start', 'Start'),
          _node('lam', 'apparatus', 'Laminatsiya 1',
              apparatusId: _lamination1Id),
          _node('cut', 'apparatus', 'Rezka', apparatusId: _rezkaId),
          _node('end', 'end', 'End'),
        ],
        edges: const [
          ProductionMapEdge(from: 'start', to: 'lam'),
          ProductionMapEdge(from: 'lam', to: 'cut'),
          ProductionMapEdge(from: 'cut', to: 'end'),
        ],
      );

      final warning = productionMapLaminationColdGlueWarning(
        map: map,
        station: _lamination1Id,
        stageNodeId: 'lam',
        apparatusCatalog: _catalog,
      );

      expect(warning, isNull);
    });

    test('warns only the lamination stage immediately preceding cold glue', () {
      final map = _buildMap(
        id: 'zakaz-double-lam',
        nodes: [
          _node('start', 'start', 'Start'),
          _node('lam1', 'apparatus', 'Laminatsiya 1',
              apparatusId: _lamination1Id),
          _node('lam2', 'apparatus', 'Laminatsiya 2',
              apparatusId: _lamination2Id),
          _node('glue', 'apparatus', 'Holodniy kley aparat',
              apparatusId: _coldGlueId),
          _node('end', 'end', 'End'),
        ],
        edges: const [
          ProductionMapEdge(from: 'start', to: 'lam1'),
          ProductionMapEdge(from: 'lam1', to: 'lam2'),
          ProductionMapEdge(from: 'lam2', to: 'glue'),
          ProductionMapEdge(from: 'glue', to: 'end'),
        ],
      );

      expect(
        productionMapLaminationColdGlueWarning(
          map: map,
          station: _lamination1Id,
          stageNodeId: 'lam1',
          apparatusCatalog: _catalog,
        ),
        isNull,
      );
      final secondPassWarning = productionMapLaminationColdGlueWarning(
        map: map,
        station: _lamination2Id,
        stageNodeId: 'lam2',
        apparatusCatalog: _catalog,
      );
      expect(secondPassWarning, isNotNull);
      expect(secondPassWarning!.maxDiameterMm, 600);
    });

    test('applies to extrusion lamination and alternative lamination groups',
        () {
      final map = _buildMap(
        id: 'zakaz-extruder-alt',
        nodes: [
          _node('start', 'start', 'Start'),
          _node(
            'lam-alt-1',
            'apparatus',
            'Laminatsiya 1',
            apparatusId: _lamination1Id,
            alternativeGroupId: 'lam-group',
          ),
          _node(
            'lam-alt-2',
            'apparatus',
            'Extruder laminatsiya',
            apparatusId: _extruderId,
            alternativeGroupId: 'lam-group',
          ),
          _node('glue', 'apparatus', 'Holodniy payka',
              apparatusId: _coldGlueId),
          _node('end', 'end', 'End'),
        ],
        edges: const [
          ProductionMapEdge(from: 'start', to: 'lam-alt-1'),
          ProductionMapEdge(from: 'start', to: 'lam-alt-2'),
          ProductionMapEdge(from: 'lam-alt-1', to: 'glue'),
          ProductionMapEdge(from: 'lam-alt-2', to: 'glue'),
          ProductionMapEdge(from: 'glue', to: 'end'),
        ],
      );

      final customCatalog = [
        for (final item in _catalog)
          if (item.id == _coldGlueId)
            const AdminApparatus(
              id: _coldGlueId,
              name: 'Holodniy payka',
              operation: 'glue',
              technology: 'cold_glue',
            )
          else
            item,
      ];

      final warning = productionMapLaminationColdGlueWarning(
        map: map,
        station: _extruderId,
        stageNodeId: 'lam-alt-2',
        apparatusCatalog: customCatalog,
      );

      expect(warning, isNotNull);
      expect(warning!.nextApparatusName, 'Holodniy payka');
      expect(warning.maxDiameterMm, 600);
    });

    test('does not warn non-lamination stages even when followed by cold glue',
        () {
      final map = _buildMap(
        id: 'zakaz-print-cold-glue',
        nodes: [
          _node('start', 'start', 'Start'),
          _node('print', 'apparatus', '7 ta rangli bosma aparat',
              apparatusId: _print7Id),
          _node('glue', 'apparatus', 'Holodniy kley aparat',
              apparatusId: _coldGlueId),
          _node('end', 'end', 'End'),
        ],
        edges: const [
          ProductionMapEdge(from: 'start', to: 'print'),
          ProductionMapEdge(from: 'print', to: 'glue'),
          ProductionMapEdge(from: 'glue', to: 'end'),
        ],
      );

      expect(
        productionMapLaminationColdGlueWarning(
          map: map,
          station: _print7Id,
          stageNodeId: 'print',
          apparatusCatalog: _catalog,
        ),
        isNull,
      );
    });
  });

  group('Lamination bottom sheet cold-glue diameter warning widget', () {
    setUp(() {
      ProductionOrderPageCache.instance.clear();
      ProductionOrderPageCache.debugOverride = ProductionOrderPageCache();
      ProductionSnapshotStore.debugOverride = ProductionSnapshotStore(
        backend: MemoryProductionSnapshotBackend(),
      );
      OrderImageCache.debugOverride =
          OrderImageCache(disk: createOrderImageDiskStore());
      SharedPreferences.setMockInitialValues(const <String, Object>{});
      resetMobileApiTestModeData();
      SequenceApparatusStore.instance.clearCache();
      AppSession.instance.token = 'token';
    });

    tearDown(() async {
      await TestModeController.instance.setEnabled(false);
    });

    Future<void> openWorkerOrderSheet(
      WidgetTester tester, {
      required String apparatusId,
      required String apparatusLabel,
      required ProductionMapDefinition map,
    }) async {
      await TestModeController.instance.setEnabled(true);
      AppSession.instance.profile = const SessionProfile(
        role: UserRole.admin,
        displayName: 'Admin',
        legalName: 'Admin',
        ref: 'ADMIN-001',
        phone: '',
        avatarUrl: '',
        capabilities: ['admin.access'],
      );
      await MobileApi.instance.adminCreateApparatus(
        'Holodniy kley aparat',
        id: _coldGlueId,
        family: 'kley',
        kind: 'holodniy_kley',
        capabilities: const ['glue'],
      );
      await MobileApi.instance.adminSaveProductionMap(map);
      await MobileApi.instance.adminSaveProductionMapSequence(
        apparatus: apparatusId,
        orderIds: [map.id],
      );
      AppSession.instance.profile = SessionProfile(
        role: UserRole.aparatchi,
        displayName: 'Laminator',
        legalName: '',
        ref: 'lamination-warning-worker',
        phone: '',
        avatarUrl: '',
        capabilities: const ['apparatus.queue.read', 'apparatus.queue.manage'],
        assignedApparatus: [apparatusId],
      );
      setMobileApiTestModeQueueActionControlFixture(
        apparatus: apparatusId,
        orderId: map.id,
        control: const AdminApparatusQueueOrderActionControl(
          state: 'pending',
          allowedActions: {'start'},
          hasOnlyKnownActions: true,
          interaction: AdminQueueWorkerInteraction(
            mode: AdminQueueInteractionMode.freshStart,
            startMaterialsMode: AdminQueueStartMaterialsMode.hidden,
            materialScanRequired: false,
            assignedMaterialsDisplayOnly: true,
            materialIntakeAllowed: false,
            previousWipMode: AdminQueuePreviousWipMode.notRequired,
            qolipMode: AdminQueueQolipMode.notRequired,
            blockingReasonCode: '',
          ),
        ),
      );
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const MaterialApp(
          locale: Locale('uz'),
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: ProductionOrdersScreen(
            readOnly: true,
            workerMode: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(apparatusLabel));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('worker-order-${map.id}')));
      await tester.pumpAndSettle();
    }

    testWidgets(
      'shows 600 mm diameter warning when lamination feeds cold glue',
      (tester) async {
        final map = _buildMap(
          id: 'zakaz-sheet-lam-cold-glue',
          nodes: [
            _node('start', 'start', 'Start'),
            _node('lam', 'apparatus', 'Laminatsiya 1',
                apparatusId: _lamination1Id),
            _node('glue', 'apparatus', 'Holodniy kley aparat',
                apparatusId: _coldGlueId),
            _node('end', 'end', 'End'),
          ],
          edges: const [
            ProductionMapEdge(from: 'start', to: 'lam'),
            ProductionMapEdge(from: 'lam', to: 'glue'),
            ProductionMapEdge(from: 'glue', to: 'end'),
          ],
        );

        await openWorkerOrderSheet(
          tester,
          apparatusId: _lamination1Id,
          apparatusLabel: 'Laminatsiya 1',
          map: map,
        );

        final warningFinder = find.byKey(
          const ValueKey('production-order-lamination-cold-glue-warning'),
        );
        expect(warningFinder, findsOneWidget);
        expect(
          find.text('Diqqat: Diametr cheklovi (maks. 600 mm)'),
          findsOneWidget,
        );
        expect(
          find.textContaining('600 mm dan oshib ketmasin'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'hides diameter warning when lamination is not followed by cold glue',
      (tester) async {
        final map = _buildMap(
          id: 'zakaz-sheet-lam-rezka',
          nodes: [
            _node('start', 'start', 'Start'),
            _node('lam', 'apparatus', 'Laminatsiya 1',
                apparatusId: _lamination1Id),
            _node('cut', 'apparatus', 'Rezka', apparatusId: _rezkaId),
            _node('end', 'end', 'End'),
          ],
          edges: const [
            ProductionMapEdge(from: 'start', to: 'lam'),
            ProductionMapEdge(from: 'lam', to: 'cut'),
            ProductionMapEdge(from: 'cut', to: 'end'),
          ],
        );

        await openWorkerOrderSheet(
          tester,
          apparatusId: _lamination1Id,
          apparatusLabel: 'Laminatsiya 1',
          map: map,
        );

        expect(
          find.byKey(
            const ValueKey('production-order-lamination-cold-glue-warning'),
          ),
          findsNothing,
        );
      },
    );

    testWidgets(
      'hides diameter warning on non-lamination stages even before cold glue',
      (tester) async {
        final map = _buildMap(
          id: 'zakaz-sheet-print-cold-glue',
          nodes: [
            _node('start', 'start', 'Start'),
            _node('print', 'apparatus', '7 ta rangli bosma aparat',
                apparatusId: _print7Id),
            _node('glue', 'apparatus', 'Holodniy kley aparat',
                apparatusId: _coldGlueId),
            _node('end', 'end', 'End'),
          ],
          edges: const [
            ProductionMapEdge(from: 'start', to: 'print'),
            ProductionMapEdge(from: 'print', to: 'glue'),
            ProductionMapEdge(from: 'glue', to: 'end'),
          ],
        );

        await openWorkerOrderSheet(
          tester,
          apparatusId: _print7Id,
          apparatusLabel: '7 ta rangli bosma aparat',
          map: map,
        );

        expect(
          find.byKey(
            const ValueKey('production-order-lamination-cold-glue-warning'),
          ),
          findsNothing,
        );
      },
    );
  });
}
