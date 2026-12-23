import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:accord_mobile_v2/src/app/app_router.dart';
import 'package:accord_mobile_v2/src/core/cache/order_image_cache.dart';
import 'package:accord_mobile_v2/src/core/cache/order_image_disk_store_stub.dart';
import 'package:accord_mobile_v2/src/core/cache/production_snapshot_store.dart';
import 'package:accord_mobile_v2/src/core/api/mobile_api.dart';
import 'package:accord_mobile_v2/src/core/production/preparation_orders_warm_store.dart';
import 'package:accord_mobile_v2/src/core/localization/app_localizations.dart';
import 'package:accord_mobile_v2/src/core/session/session.dart';
import 'package:accord_mobile_v2/src/core/test_mode/test_mode_controller.dart';
import 'package:accord_mobile_v2/src/core/widgets/shell/app_retry_state.dart';
import 'package:accord_mobile_v2/src/core/widgets/feedback/worker_order_detail_sheet.dart';
import 'package:accord_mobile_v2/src/features/preparation/presentation/widgets/preparation_cut_layout.dart';
import 'package:accord_mobile_v2/src/features/production/presentation/orders/production_orders_screen.dart';
import 'package:accord_mobile_v2/src/features/production/presentation/widgets/sequence_apparatus_filter.dart';
import 'package:accord_mobile_v2/src/features/production/state/sequence_apparatus_store.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:accord_mobile_v2/src/core/widgets/pickers/m3_picker_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _apparatus = 'apparatus:default:bosma_7';
const _ordersPath = '/v1/mobile/preparation/orders';

http.Response _response(Object value, [int status = 200]) =>
    http.Response(jsonEncode(value), status,
        headers: {'content-type': 'application/json; charset=utf-8'});

class _OrdersApi {
  final requests = <http.Request>[];
  final listQueries = <Map<String, String>>[];
  final detailReads = <String>[];
  final imageReads = <String>[];
  int liveListens = 0;
  late final events =
      StreamController<Object>.broadcast(onListen: () => liveListens++);
  Completer<http.Response>? pendingList;
  Completer<http.Response>? pendingDetail;
  Future<http.Response> Function(http.Request)? listResponse;
  http.Response? legacyMaterialResponse;
  int legacyMaterialReads = 0;
  void Function()? onImageRead;
  int failLists = 0;
  int rowCount = 2;
  int revision = 7;
  String titlePrefix = 'Master product';
  String? documentOrderNumber;
  Map<String, dynamic>? detailCombo;
  List<Map<String, dynamic>>? detailProducts;
  List<Map<String, dynamic>>? detailMaterialLayers;

  Map<String, dynamic> row(int number) => {
        'id': 'zakaz-$number',
        'code': '0$number',
        'order_number': 'ORDER-$number',
        if (number == 1 && documentOrderNumber != null)
          'document_order_number': documentOrderNumber,
        'title': '$titlePrefix $number',
        'customer_name': 'Master customer $number',
        'image_id': 'master-image-$number',
        'position': 10 + number,
      };

  Map<String, dynamic> window({String search = ''}) => {
        'ok': true,
        'projection': 'preparation_order_list_v1',
        'scope': 'master|all|$search',
        'epoch': 'preparation-orders-test',
        'rev': revision,
        'version': revision.toRadixString(16).padLeft(64, '0'),
        'all_apparatus': true,
        'apparatus_id': '',
        'apparatus': [],
        'limit': 30,
        'search': search,
        'total': search.isEmpty ? rowCount : 1,
        'next_cursor': null,
        'rows': [
          for (var i = 1; i <= rowCount; i++)
            if (search.isEmpty || 'master product $i'.contains(search)) row(i),
        ],
      };

  Map<String, dynamic> detail(String id, {DateTime? opened}) => {
        'ok': true,
        'epoch': 'preparation-orders-test',
        'rev': 7,
        'scope': 'master-detail|$id',
        if (detailMaterialLayers != null)
          'preparation_material_layers': detailMaterialLayers,
        'maps': [
          {
            if (opened != null)
              'created_at_unix': opened.millisecondsSinceEpoch ~/ 1000,
            'map': {
              'id': id,
              'code': '01',
              'order_number': 'ORDER-1',
              'title': 'Full master product 1',
              'product_code': 'MASTER-ITEM',
              'customer_name': 'Master customer 1',
              'image_id': 'master-image-1',
              'width_mm': 384,
              'base_length': 900,
              'order_kg': 120,
              if (detailCombo != null) 'combo': detailCombo,
              if (detailProducts != null) 'products': detailProducts,
              'nodes': [
                {'id': 'start', 'kind': 'start', 'title': 'Start'},
                {
                  'id': 'print',
                  'kind': 'apparatus',
                  'apparatus_id': _apparatus,
                  'title': 'Master machine',
                },
                {'id': 'end', 'kind': 'end', 'title': 'Finished product'},
              ],
              'edges': [
                {'from': 'start', 'to': 'print'},
                {'from': 'print', 'to': 'end'},
              ],
            },
            'program': <String, dynamic>{},
          }
        ],
        'sequences': {
          _apparatus: [id]
        },
        'visible_order_ids': {
          _apparatus: [id]
        },
        'queue_states': {
          _apparatus: {id: 'pending'}
        },
        'queue_policies': [],
        'queue_action_controls': {},
        'stage_states': {id: <String, dynamic>{}},
        'order_controls': {},
        'order_statuses': {},
        'order_customers': {id: 'Master customer 1'},
        'frozen_orders_by_apparatus': {},
      };

  Future<http.Response> respond(http.Request request) async {
    requests.add(request);
    final path = request.url.path;
    if (path == _ordersPath) {
      final query = request.url.queryParameters;
      if (query['material_id'] == '' && query['limit'] == '1') {
        legacyMaterialReads++;
        return legacyMaterialResponse ?? _response({}, 404);
      }
      listQueries.add(query);
      expectSync(query['all_apparatus'], 'true');
      expectSync(query.containsKey('apparatus'), isFalse);
      if (failLists > 0) {
        failLists--;
        return _response({'code': 'store_failed', 'message': 'Offline'}, 503);
      }
      final custom = listResponse;
      if (custom != null) return custom(request);
      return pendingList?.future ??
          _response(
              window(search: request.url.queryParameters['search'] ?? ''));
    }
    if (path.startsWith('$_ordersPath/')) {
      final id = Uri.decodeComponent(path.substring(_ordersPath.length + 1));
      detailReads.add(id);
      return pendingDetail?.future ?? _response(detail(id));
    }
    if (path.contains('order-image')) {
      imageReads.add(request.url.queryParameters['order_id'] ?? '');
      onImageRead?.call();
      return _response({}, 404);
    }
    if (path.endsWith('/raw-material-assignments')) return _response([]);
    if (path.endsWith('/qolip/shared-sets')) return _response({'products': []});
    if (path.endsWith('/admin/apparatus')) {
      return _response([
        {
          'apparatus_id': _apparatus,
          'source_revision': 1,
          'source_aasx_sha256': '1' * 64,
          'display': {'display_name': 'Master machine'},
          'execution_profile': {
            'operation': 'print',
            'technology': 'flexographic',
          },
        },
      ]);
    }
    return _response({});
  }

  Future<void> mount(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(600, 1000);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('uz'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: ProductionOrdersScreen(
        readOnly: true,
        supplyViewerMode: true,
        liveEventsLoader: () => events.stream,
      ),
    ));
    await tester.pump();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await events.close();
    await tester.pump(const Duration(seconds: 35));
    expect(tester.takeException(), isNull);
  }
}

class _ListSnapshotBackend implements ProductionSnapshotBackend {
  final values = <String, Uint8List>{};
  final dates = <String, int>{};

  @override
  Future<Uint8List?> read(String id, {required int maxBytes}) async =>
      values[id];

  @override
  Future<void> write(String id, Uint8List bytes,
      {required int savedAtMs}) async {
    values[id] = bytes;
    dates[id] = savedAtMs;
  }

  @override
  Future<List<ProductionSnapshotStoredEntry>> entries() async => [
        for (final entry in values.entries)
          ProductionSnapshotStoredEntry(
              id: entry.key,
              bytes: entry.value.length,
              savedAtMs: dates[entry.key]!),
      ];

  @override
  Future<void> remove(String id) async {
    values.remove(id);
    dates.remove(id);
  }

  @override
  Future<void> clear() async {
    values.clear();
    dates.clear();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  void resume(WidgetTester tester, {bool fromBackground = false}) {
    final change = tester.binding.handleAppLifecycleStateChanged;
    change(AppLifecycleState.inactive);
    if (fromBackground) {
      change(AppLifecycleState.hidden);
      change(AppLifecycleState.paused);
      change(AppLifecycleState.hidden);
      change(AppLifecycleState.inactive);
    }
    change(AppLifecycleState.resumed);
  }

  var serial = 0;
  late ProductionSnapshotStore snapshots;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await TestModeController.instance.setEnabled(false);
    SequenceApparatusStore.instance.clearCache();
    OrderImageCache.debugOverride =
        OrderImageCache(disk: createOrderImageDiskStore());
    AppSession.instance.token = 'master-list-token';
    AppSession.instance.profile = SessionProfile(
      role: UserRole.tayyorlovMasteri,
      ref: 'master-orders-${++serial}',
      displayName: 'Master',
      legalName: '',
      phone: '',
      avatarUrl: '',
      capabilities: const ['preparation.access'],
    );
    snapshots = ProductionSnapshotStore(backend: _ListSnapshotBackend());
    PreparationOrdersWarmStore.debugOverride =
        PreparationOrdersWarmStore(snapshots: snapshots);
  });

  tearDown(() async {
    PreparationOrdersWarmStore.instance.reset();
    PreparationOrdersWarmStore.debugOverride = null;
    await OrderImageCache.instance.clear();
    OrderImageCache.debugOverride = null;
    SequenceApparatusStore.instance.clearCache();
    AppSession.instance.token = null;
    AppSession.instance.profile = null;
  });

  testWidgets('Bichilgan confirms only selected free orders and Yo‘q keeps selection',
      (tester) async {
    final api = _OrdersApi()..rowCount = 3;
    final writes = <Map<String, dynamic>>[];
    api.listResponse = (request) async {
      final phase = request.url.queryParameters['phase'];
      return _response({
        ...api.window(),
        'phase': phase,
        'total': writes.isEmpty ? 3 : 1,
        'rows': [
          for (var i = writes.isEmpty ? 1 : 3; i <= 3; i++)
            {...api.row(i), 'cut_key': '$i' * 64},
        ],
      });
    };
    await http.runWithClient(() async {
      await api.mount(tester);
      await tester.pumpAndSettle();
      final first = find.text('Master product 1');
      final second = find.text('Master product 2');
      final fab = find.byKey(const ValueKey('app-primary-navigation-button'));
      Future<void> confirm() async {
        await tester.tap(fab);
        await tester.pumpAndSettle();
        expect(find.text('Tanlanganlardan bichish'), findsWidgets);
        await tester.tap(find.text('Bichilgan').last);
        await tester.pumpAndSettle();
        expect(find.text('Rostdan ham bichilgan deb tasdiqlaysizmi?'), findsOneWidget);
      }
      await tester.longPress(first);
      await tester.pumpAndSettle();
      await tester.tap(second);
      await tester.pumpAndSettle();
      await confirm();
      await tester.tap(find.text('Yo‘q'));
      await tester.pumpAndSettle();
      expect(writes, isEmpty);
      expect(first, findsOneWidget);
      await confirm();
      await tester.tap(find.text('Ha'));
      await tester.pumpAndSettle();
      expect(writes.single['orders'], {'zakaz-1': '1' * 64, 'zakaz-2': '2' * 64});
      expect(writes.single['material_id'], isNull);
      expect(first, findsNothing);
      expect(second, findsNothing);
      expect(api.listQueries.last['refresh'], 'true');
      expect(find.text('Master product 3'), findsOneWidget);
      expect(api.detailReads, isEmpty);
      await tester.tap(find.text('Jarayonda'));
      await tester.pumpAndSettle();
      await tester.tap(fab);
      await tester.pumpAndSettle();
      expect(find.text('Avtomatik bichish'), findsWidgets);
      expect(find.text('Bichilgan'), findsNothing);
      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();
      await api.close(tester);
    }, () => MockClient((request) async {
      if (request.url.path != '$_ordersPath/mark-cut') return api.respond(request);
      expect(request.method, 'POST');
      writes.add(jsonDecode(request.body) as Map<String, dynamic>);
      return _response({'ok': true, 'confirmed_order_ids': ['zakaz-1','zakaz-2']});
    }));
  });

  testWidgets('Bichilgan uses the active material and drops a stale confirmation',
      (tester) async {
    final api = _OrdersApi();
    final writes = <Map<String, dynamic>>[];
    Map<String, dynamic> list(String? material, String key) => {
      ...api.window(),
      'phase': 'free',
      'materials': [{'material_id': 'film', 'material_name': 'Film'}],
      if (material != null) ...{'material_id': material, 'selected_material_id': material},
      'rows': [
        for (final i in [1, 2])
          if (i == 2 || writes.isEmpty) {...api.row(i), 'cut_key': key},
      ],
      'total': writes.isEmpty ? 2 : 1,
    };
    api.listResponse = (request) async =>
        _response(list(request.url.queryParameters['material_id'], 'a' * 64));
    await http.runWithClient(() async {
      await api.mount(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Film'));
      await tester.pumpAndSettle();
      Future<void> select() async {
        await tester.longPress(find.text('Master product 1'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('app-primary-navigation-button')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Bichilgan').last);
        await tester.pumpAndSettle();
      }
      await select();
      api.events.add({...list('film', 'b' * 64), 'type': 'list_snapshot', 'version': 'e' * 64});
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ha'));
      await tester.pumpAndSettle();
      expect(writes, isEmpty);
      await select();
      await tester.tap(find.text('Ha'));
      await tester.pumpAndSettle();
      expect(writes.single['material_id'], 'film');
      expect(writes.single['orders'], {'zakaz-1': 'b' * 64});
      expect(find.text('Master product 2'), findsOneWidget);
      await api.close(tester);
    }, () => MockClient((request) async {
      if (request.url.path != '$_ordersPath/mark-cut') return api.respond(request);
      writes.add(jsonDecode(request.body) as Map<String, dynamic>);
      return _response({'ok': true, 'confirmed_order_ids': ['zakaz-1']});
    }));
  });

  testWidgets('Tayyor restores only selected marked materials after confirmation',
      (tester) async {
    final api = _OrdersApi();
    final writes = <Map<String, dynamic>>[];
    api.listResponse = (request) async {
      final query = request.url.queryParameters;
      final phase = query['phase'];
      final material = query['material_id'];
      final rows = [
        if (phase == 'ready') api.row(3),
        if ((phase == 'marked' && writes.isEmpty) ||
            (phase == 'free' && writes.isNotEmpty))
          for (final i in [1, 2]) {...api.row(i), 'cut_key': '$i' * 64},
      ];
      return _response({
        ...api.window(),
        'phase': phase,
        'materials': [{'material_id': 'film', 'material_name': 'Film'}],
        if (material != null) ...{'material_id': material, 'selected_material_id': material},
        'total': rows.length,
        'rows': rows,
      });
    };
    await http.runWithClient(() async {
      await api.mount(tester);
      await tester.pumpAndSettle();
      Future<void> tap(String label) async {
        await tester.tap(find.text(label).last);
        await tester.pumpAndSettle();
      }
      await tap('Tayyor');
      await tap('Film');
      expect(find.text('Holat: Bichilgan'), findsOneWidget);
      expect(find.text('Master product 3'), findsOneWidget);
      await tap('Holat: Bichilgan');
      await tap('Belgilangan');
      expect(api.listQueries.last['phase'], 'marked');
      expect(find.text('Master product 3'), findsNothing);
      final reads = api.listQueries.length;
      api.events.add({
        ...api.window(),
        'type': 'list_delta',
        'phase': 'marked',
        'material_id': 'film',
        'selected_material_id': 'film',
        'materials': [{'material_id': 'film', 'material_name': 'Film'}],
        'rev': 8,
        'version': 'f' * 64,
        'base_version': api.window()['version'],
        'same_order': true,
        'removed_ids': [],
        'upserts': [],
        'patches': [
          {'id': 'zakaz-1', 'ops': [
            {'op': 'set', 'path': ['cut_key'], 'value': 'a' * 64},
          ]},
        ],
      }..remove('rows'));
      await tester.pumpAndSettle();
      expect(api.listQueries, hasLength(reads));
      await tester.longPress(find.text('Master product 1'));
      await tester.pumpAndSettle();
      await tap('Master product 2');
      Future<void> confirm() async {
        await tester.tap(find.byKey(const ValueKey('app-primary-navigation-button')));
        await tester.pumpAndSettle();
        expect(find.text('Avtomatik bichish'), findsNothing);
        await tap('Rejasizga qaytarish');
        expect(find.text('Rostdan ham rejasizga qaytarasizmi?'), findsOneWidget);
      }
      await confirm();
      await tap('Yo‘q');
      expect(writes, isEmpty);
      await confirm();
      await tap('Ha');
      expect(writes.single['material_id'], 'film');
      expect(writes.single['orders'], {'zakaz-1': 'a' * 64, 'zakaz-2': '2' * 64});
      expect(api.listQueries.last['phase'], 'marked');
      expect(find.text('Master product 1'), findsNothing);
      expect(find.text('Holat: Belgilangan'), findsOneWidget);
      await tap('Rejasiz');
      expect(find.text('Master product 1'), findsOneWidget);
      expect(find.text('Master product 2'), findsOneWidget);
      await tap('Tayyor');
      expect(find.text('Holat: Bichilgan'), findsOneWidget);
      expect(api.detailReads, isEmpty);
      await tester.longPress(find.text('Master product 3'));
      await tester.pumpAndSettle();
      expect(find.byType(Checkbox), findsNothing);
      expect(api.detailReads, ['zakaz-3']);
      await api.close(tester);
    }, () => MockClient((request) async {
      if (request.url.path != '$_ordersPath/unmark-cut') return api.respond(request);
      expect(request.method, 'POST');
      writes.add(jsonDecode(request.body) as Map<String, dynamic>);
      return _response({'ok': true, 'restored_order_ids': ['zakaz-1', 'zakaz-2']});
    }));
  });

  testWidgets('order list keeps the standard space below the top bar',
      (tester) async {
    final api = _OrdersApi();
    await http.runWithClient(() async {
      await api.mount(tester);
      await tester.pumpAndSettle();
      final list = find.byKey(const ValueKey('preparation-orders-list'));
      final firstRow =
          find.byKey(const ValueKey('preparation-order-zakaz-1'));
      expect(
        tester.getTopLeft(firstRow).dy - tester.getTopLeft(list).dy,
        4,
      );
      await api.close(tester);
    }, () => MockClient(api.respond));
  });

  testWidgets('back returns to the previous page or preparation home',
      (tester) async {
    final api = _OrdersApi();
    final navigator = GlobalKey<NavigatorState>();
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(
        navigatorKey: navigator,
        locale: const Locale('uz'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const Scaffold(body: Text('Previous page')),
        routes: {
          '/orders': (_) => ProductionOrdersScreen(
                readOnly: true,
                supplyViewerMode: true,
                liveEventsLoader: () => api.events.stream,
              ),
          AppRoutes.preparation: (_) =>
              const Scaffold(body: Text('Preparation home')),
        },
      ));
      navigator.currentState!.pushNamed('/orders');
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Previous page'), findsOneWidget);

      navigator.currentState!.pushReplacementNamed('/orders');
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Preparation home'), findsOneWidget);
      await api.close(tester);
    }, () => MockClient(api.respond));
  });

  testWidgets('cached master labels paint while HTTP validation is pending',
      (tester) async {
    final api = _OrdersApi()..pendingList = Completer<http.Response>();
    PreparationOrdersWarmStore.instance
        .remember(PreparationOrderListWindow.fromJson(api.window()));
    await http.runWithClient(() async {
      await api.mount(tester);
      await tester.pump();
      expect(api.listQueries, hasLength(1));
      expect(find.text('Master product 1'), findsOneWidget);
      expect(find.text('Master customer 1'), findsOneWidget);
      expect(api.detailReads, isEmpty);
      expect(api.listQueries.single['if_version'], api.window()['version']);
      api.pendingList!.complete(_response(api.window()));
      api.pendingList = null;
      await tester.pumpAndSettle();
      await api.close(tester);
    }, () => MockClient(api.respond));
  });

  testWidgets('304 preserves an entire restored multi-page master prefix',
      (tester) async {
    final api = _OrdersApi()..rowCount = 3;
    PreparationOrdersWarmStore.instance
        .remember(PreparationOrderListWindow.fromJson(api.window()));
    api.listResponse = (_) async => http.Response('', 304, headers: {
          'x-production-epoch': 'preparation-orders-test',
          'x-production-revision': '8',
          'x-preparation-scope': api.window()['scope'] as String,
          'x-preparation-version': api.window()['version'] as String,
        });
    await http.runWithClient(() async {
      await api.mount(tester);
      await tester.pumpAndSettle();
      expect(api.listQueries, hasLength(1));
      for (final id in [1, 2, 3]) {
        expect(find.text('Master product $id'), findsOneWidget);
        expect(find.text('${10 + id}'), findsOneWidget);
      }
      expect(PreparationOrdersWarmStore.instance.peek()?.revision, 8);
      expect(api.detailReads, isEmpty);
      await api.close(tester);
    }, () => MockClient(api.respond));
  });

  testWidgets('master restores disk labels without waiting for HTTP',
      (tester) async {
    final api = _OrdersApi()..pendingList = Completer<http.Response>();
    await tester.runAsync(() async {
      PreparationOrdersWarmStore.instance
          .remember(PreparationOrderListWindow.fromJson(api.window()));
      await snapshots.flush();
    });
    PreparationOrdersWarmStore.instance.reset();
    expect(PreparationOrdersWarmStore.instance.peek(), isNull);
    await http.runWithClient(() async {
      await api.mount(tester);
      // The disk fixture was seeded in the real async zone. Let its completed
      // storage queue hand the new read back to the widget's fake clock.
      await tester.runAsync(() async {
        await Future<void>.delayed(Duration.zero);
      });
      await tester.pump();
      // The storage completion can schedule the frame during that pump.
      await tester.pump();
      expect(api.listQueries, hasLength(1));
      expect(find.text('Master product 1'), findsOneWidget);
      expect(api.detailReads, isEmpty);
      api.titlePrefix = 'Fresh master product';
      api.revision = 8;
      api.pendingList!.complete(_response(api.window()));
      api.pendingList = null;
      await tester.pumpAndSettle();
      expect(find.text('Fresh master product 1'), findsOneWidget);
      expect(find.text('Master product 1'), findsNothing);
      await api.close(tester);
    }, () => MockClient(api.respond));
  });

  testWidgets('master checkpoint retains rows, thumbnails and socket',
      (tester) async {
    final api = _OrdersApi();
    await http.runWithClient(() async {
      await api.mount(tester);
      await tester.pumpAndSettle();
      final images = List.of(api.imageReads);
      final listeners = api.liveListens;
      api.events.add({...api.window(), 'type': 'checkpoint', 'rev': 8});
      await tester.pumpAndSettle();
      expect(api.listQueries, hasLength(1));
      expect(api.imageReads, images);
      expect(api.liveListens, listeners);
      expect(find.text('Master product 1'), findsOneWidget);
      expect(api.detailReads, isEmpty);
      await api.close(tester);
    }, () => MockClient(api.respond));
  });

  testWidgets('master field patch reuses the live connection and loaded page',
      (tester) async {
    final api = _OrdersApi();
    await http.runWithClient(() async {
      await api.mount(tester);
      await tester.pumpAndSettle();
      final listeners = api.liveListens;
      api.events.add({
        ...api.window(),
        'type': 'list_delta',
        'rev': 8,
        'version': 'f' * 64,
        'base_version': api.window()['version'],
        'same_order': true,
        'removed_ids': [],
        'upserts': [],
        'patches': [
          {'id': 'zakaz-1', 'ops': [
            {'op': 'set', 'path': ['title'], 'value': 'Changed title'},
          ]},
        ],
      }..remove('rows'));
      await tester.pumpAndSettle();
      expect(find.text('Changed title'), findsOneWidget);
      expect(find.text('Master product 2'), findsOneWidget);
      expect(api.listQueries, hasLength(1));
      expect(api.liveListens, listeners);
      await api.close(tester);
    }, () => MockClient(api.respond));
  });

  testWidgets(
      'master delta adds, removes and reorders without another HTTP read',
      (tester) async {
    final api = _OrdersApi();
    await http.runWithClient(() async {
      await api.mount(tester);
      await tester.pumpAndSettle();
      final listeners = api.liveListens;
      final delta = {
        ...api.window(),
        'type': 'list_delta',
        'rev': 8,
        'version': 'f' * 64,
        'base_version': api.window()['version'],
        'order_ids': ['zakaz-3', 'zakaz-1'],
        'removed_ids': ['zakaz-2'],
        'upserts': [
          api.row(3),
          {...api.row(1), 'title': 'Renamed master product', 'position': 42},
        ],
      }..remove('rows');
      api.events.add(delta);
      await tester.pumpAndSettle();
      expect(api.listQueries, hasLength(1));
      expect(api.liveListens, listeners);
      expect(find.text('Master product 2'), findsNothing);
      expect(find.text('Master product 3'), findsOneWidget);
      expect(find.text('Renamed master product'), findsOneWidget);
      expect(find.text('42'), findsOneWidget);
      expect(tester.getTopLeft(find.text('Master product 3')).dy,
          lessThan(tester.getTopLeft(find.text('Renamed master product')).dy));
      expect(api.detailReads, isEmpty);
      await api.close(tester);
    }, () => MockClient(api.respond));
  });

  testWidgets('missing master delta baseline starts only one HTTP repair',
      (tester) async {
    final api = _OrdersApi();
    await http.runWithClient(() async {
      await api.mount(tester);
      await tester.pumpAndSettle();
      api.pendingList = Completer<http.Response>();
      final delta = {
        ...api.window(),
        'type': 'list_delta',
        'base_version': 'missing',
        'rev': 8,
        'version': 'f' * 64,
        'order_ids': ['zakaz-1', 'zakaz-2'],
        'upserts': [],
        'removed_ids': [],
      }..remove('rows');
      api.events
        ..add(delta)
        ..add(delta);
      await tester.pump();
      expect(api.listQueries, hasLength(2));
      expect(api.events.hasListener, isFalse);
      api.pendingList!.complete(_response(api.window()));
      api.pendingList = null;
      await tester.pumpAndSettle();
      expect(api.listQueries, hasLength(2));
      expect(find.text('Master product 1'), findsOneWidget);
      await api.close(tester);
    }, () => MockClient(api.respond));
  });

  testWidgets('master loads only list data before deferring visible thumbnails',
      (tester) async {
    final api = _OrdersApi()
      ..pendingList = Completer<http.Response>()
      ..documentOrderNumber = 'PREP-DOC-123'
      ..rowCount = 30;
    var imagesStartedAfterRows = true;
    api.onImageRead = () {
      imagesStartedAfterRows &=
          find.text('Master product 1').evaluate().isNotEmpty;
    };
    await http.runWithClient(() async {
      await api.mount(tester);
      expect(api.listQueries, hasLength(1));
      expect(api.requests.map((request) => request.url.path), [_ordersPath]);
      expect(api.imageReads, isEmpty);
      expect(api.detailReads, isEmpty);
      api.pendingList!.complete(_response(api.window()));
      api.pendingList = null;
      await tester.pumpAndSettle();
      expect(find.text('Master product 1'), findsOneWidget);
      expect(find.text('Master customer 1'), findsOneWidget);
      expect(find.text('PREP-DOC-123'), findsOneWidget);
      expect(find.text('11'), findsOneWidget,
          reason: 'The canonical position must not become the visible index');
      expect(api.imageReads, isNotEmpty);
      expect(imagesStartedAfterRows, isTrue);
      expect(api.imageReads, isNot(contains('zakaz-30')),
          reason: 'Offscreen rows must not start image downloads');
      expect(api.detailReads, isEmpty);
      expect(
          api.requests.every((request) =>
              request.url.path == _ordersPath ||
              request.url.path.contains('order-image')),
          isTrue,
          reason: 'No full queue, preparation, inventory or mold bootstrap');
      await api.close(tester);
    }, () => MockClient(api.respond));
  });

  testWidgets('master opens sheet before fetching only the tapped order detail',
      (tester) async {
    final api = _OrdersApi()
      ..pendingDetail = Completer<http.Response>()
      ..detailMaterialLayers = [
        {'material_name': 'CPP', 'micron': 12},
        {'material_name': 'MPC', 'micron': 14},
      ];
    AppSession.instance.profile = AppSession.instance.profile!.copyWith(
      capabilities: const ['preparation.access', 'gscale.print'],
    );
    await http.runWithClient(() async {
      await api.mount(tester);
      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpAndSettle();
      expect(api.detailReads, isEmpty);
      await tester.tap(find.text('Master product 1'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(api.detailReads, ['zakaz-1']);
      expect(find.textContaining('Full master product 1'), findsNothing);
      api.pendingDetail!.complete(_response(
          api.detail('zakaz-1', opened: DateTime(2026, 12, 3, 9, 5))));
      api.pendingDetail = null;
      await tester.pumpAndSettle();
      expect(find.textContaining('Full master product 1'), findsOneWidget);
      expect(find.byType(WorkerOrderDetailCard), findsNothing);
      expect(tester.getSize(find.byType(BottomSheet)).height, lessThan(600));
      expect(find.text('Ochilgan'), findsOneWidget);
      expect(find.text('03.12.2026 09:05'), findsOneWidget);
      final width = find.text('384 mm');
      final materials = find.text('1. CPP — 12 mikron\n2. MPC — 14 mikron');
      expect(width, findsOneWidget);
      expect(materials, findsOneWidget);
      expect(find.text('Bichilmagan metraj'), findsOneWidget);
      expect(find.text('1\u202f000 m'), findsNothing);
      expect(
          tester.getTopLeft(width).dy, lessThan(tester.getTopLeft(materials).dy));
      expect(find.text('120 kg'), findsNothing);
      expect(find.text('Val'), findsNothing);
      expect(find.text('Taraf'), findsNothing);
      expect(find.text('Shnek formulalar'), findsOneWidget);
      final formulaCard = find.byKey(const ValueKey('tayyorlov-formula-button'));
      final receiptButton = find.widgetWithText(FilledButton, 'Homashyo kirimi');
      expect(receiptButton, findsOneWidget);
      expect(
        tester.widget<FilledButton>(receiptButton).style?.shape?.resolve({}),
        isA<StadiumBorder>(),
      );
      expect(tester.getSize(receiptButton).height, greaterThanOrEqualTo(64));
      expect(tester.getSize(formulaCard), tester.getSize(receiptButton));
      expect(
        tester.widget<OutlinedButton>(formulaCard).style?.shape?.resolve({}),
        isA<StadiumBorder>(),
      );
      expect(
        tester.getTopLeft(receiptButton).dy - tester.getBottomLeft(formulaCard).dy,
        6,
      );
      expect(tester.getRect(receiptButton).left, tester.getRect(formulaCard).left);
      expect(tester.getRect(receiptButton).right, tester.getRect(formulaCard).right);
      expect(find.text('Sarf yozish'), findsNothing);
      expect(api.detailReads, ['zakaz-1']);
      expect(
          api.requests.where((request) =>
              request.url.path.endsWith('/sequence') ||
              request.url.path.endsWith('/preparation/snapshot') ||
              request.url.path.endsWith('/preparation/order-materials') ||
              request.url.path.endsWith('/admin/apparatus') ||
              request.url.path.contains('/qolip/') ||
              request.url.path.contains('/raw-material-') ||
              request.url.path.contains('/progress-batches')),
          isEmpty);
      await api.close(tester);
    }, () => MockClient(api.respond));
  });

  for (final (tab, label, value) in const [
    ('Rejasiz', 'Bichilmagan metraj', '8\u202f400 m'),
    ('Jarayonda', 'Jarayondagi metraj', '8\u202f000 m'),
    ('Tayyor', 'Tayyor metraj', '26\u202f100 m'),
  ]) {
    testWidgets('0313 shows only $tab metres in the list and sheet', (tester) async {
      final api = _OrdersApi()
        ..detailMaterialLayers = [
          {
            'material_name': 'PE PR', 'micron': 50, 'status': 'partial',
            'ready_m': 26100, 'queued_m': 8000, 'remaining_m': 8400,
          },
        ];
      api.listResponse = (request) async {
        final phase = request.url.queryParameters['phase'];
        return _response({
          ...api.window(),
          'phase': phase, 'scope': 'phase|$phase', 'total': 1,
          'rows': [
            {...api.row(1), 'code': '0313', 'material_layers': api.detailMaterialLayers},
          ],
        });
      };
      await http.runWithClient(() async {
        await api.mount(tester);
        tester.view.physicalSize = const Size(390, 844);
        await tester.pumpAndSettle();
        if (tab != 'Rejasiz') {
          await tester.tap(find.text(tab));
          await tester.pumpAndSettle();
        }
        expect(find.textContaining(value), findsOneWidget);
        await tester.tap(find.text('Master product 1'));
        await tester.pumpAndSettle();
        expect(find.text(label), findsOneWidget);
        expect(find.text(value), findsOneWidget);
        final material = find.textContaining('PE PR — 50 mikron');
        expect(material, findsOneWidget);
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        expect(material, findsOneWidget);
        for (final icon in [Icons.expand_more_rounded, Icons.expand_less_rounded]) {
          expect(
            find.descendant(of: find.byType(BottomSheet), matching: find.byIcon(icon)),
            findsNothing,
          );
        }
        for (final other in ['8\u202f400 m', '8\u202f000 m', '26\u202f100 m']) {
          if (other != value) expect(find.textContaining(other), findsNothing);
        }
        expect(find.text('Jami metraj'), findsNothing);
        expect(find.text('1\u202f000 m'), findsNothing);
        expect(find.text('Qisman tayyor'), findsNothing);
        await api.close(tester);
      }, () => MockClient(api.respond));
    });
  }

  testWidgets('open layer metres follow the existing feed across tab changes',
      (tester) async {
    Map<String, dynamic> layer(String name, String status, int ready, int queued) => {
      'material_name': name, 'micron': 20, 'status': status,
      'ready_m': ready, 'queued_m': queued, 'remaining_m': 1000 - ready - queued,
    };
    final api = _OrdersApi()
      ..detailMaterialLayers = [
        layer('CPP', 'partial', 400, 300),
        layer('PE', 'free', 0, 0),
      ];
    await http.runWithClient(() async {
      await api.mount(tester);
      tester.view.physicalSize = const Size(360, 820);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Master product 1'));
      await tester.pumpAndSettle();
      expect(find.text('Sana mavjud emas'), findsNothing);
      expect(find.text('Ochilgan'), findsNothing);
      expect(find.text('Qisman tayyor'), findsNothing);
      expect(find.text('Ishda yoki navbatda'), findsNothing);
      expect(find.text('400 m'), findsNothing);
      expect(find.text('Bichilmagan metraj'), findsOneWidget);
      Finder metric(String label, String value) => find.descendant(
            of: find.widgetWithText(Row, label),
            matching: find.text(value),
          );
      final cpp = metric('1. CPP — 20 mikron', '300 m');
      final pe = metric('2. PE — 20 mikron', '1\u202f000 m');
      expect(cpp, findsOneWidget);
      expect(pe, findsOneWidget);
      expect(tester.getRect(cpp).right, tester.getRect(pe).right);
      final reads = api.listQueries.length;
      api.events.add({
        ...api.window(), 'type': 'checkpoint',
        'watch_order_id': 'zakaz-1', 'watched_layers': [
          layer('CPP', 'ready', 1000, 0),
          layer('PE', 'cutting', 0, 1000),
        ],
      });
      await tester.pumpAndSettle();
      expect(find.text('Rezkada'), findsNothing);
      expect(find.text('1\u202f000 m'), findsNothing);
      expect(find.text('0 m'), findsOneWidget);
      api.events.add({
        ...api.window(), 'type':'list_delta', 'base_version':api.window()['version'],
        'version':'e' * 64, 'order_ids':['zakaz-2'], 'total':1,
        'removed_ids':['zakaz-1'], 'upserts':[],
        'watch_order_id':'zakaz-1', 'watched_layers': [
          layer('CPP', 'ready', 1000, 0), layer('PE', 'ready', 1000, 0),
        ],
      }..remove('rows'));
      await tester.pumpAndSettle();
      expect(find.text('1\u202f000 m'), findsNothing);
      expect(find.text('0 m'), findsOneWidget);
      expect(api.detailReads, ['zakaz-1']);
      expect(api.listQueries, hasLength(reads));
      api.events.add({
        ...api.window(), 'version':'e' * 64, 'type':'checkpoint',
        'watch_order_id':'zakaz-1', 'watched_layers': null,
      });
      await tester.pumpAndSettle();
      expect(find.text('0 m'), findsNothing);
      await api.close(tester);
    }, () => MockClient(api.respond));
  });

  testWidgets('master does not see the combo details card', (tester) async {
    final api = _OrdersApi()
      ..detailCombo = {
        'id': 'combo-1',
        'item_code': 'COMBO-1',
        'name': 'Master combo',
        'revision': 1,
      }
      ..detailProducts = [
        {
          'id': 'p1',
          'item_code': 'SKU-A',
          'product': 'Yashil',
          'frame_product_size_mm': 120,
          'frame_count': 2,
        },
      ];
    await http.runWithClient(() async {
      await api.mount(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Master product 1'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Full master product 1'), findsOneWidget);
      expect(find.text('1\u202f000 m'), findsNothing);
      expect(find.byKey(const ValueKey('production-order-combo:zakaz-1')),
          findsNothing);
      expect(find.byKey(const ValueKey('production-order-combo-toggle')),
          findsNothing);
      expect(find.text('Kombo ma’lumotlari'), findsNothing);
      expect(find.text('Kombo tarkibi'), findsNothing);
      expect(find.text('Master combo'), findsNothing);
      expect(find.textContaining('SKU-A'), findsNothing);
      expect(api.requests.where((r) => r.url.path.endsWith('/admin/combos')),
          isEmpty);
      expect(tester.takeException(), isNull);
      await api.close(tester);
    }, () => MockClient(api.respond));
  });

  testWidgets('master ignores saved machine and searches all orders on server',
      (tester) async {
    final api = _OrdersApi();
    await SequenceApparatusStore.instance
        .saveApparatus(const AdminApparatus(id: _apparatus, name: 'Bosma'));
    await http.runWithClient(() async {
      await api.mount(tester);
      await tester.pumpAndSettle();
      expect(find.byType(SequenceApparatusFilter), findsNothing);
      expect(find.text('Master product 1'), findsOneWidget);
      expect(find.text('Master product 2'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('app-search-open')));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.byType(EditableText).first, 'master product 2');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(api.listQueries.last['search'], 'master product 2');
      expect(find.text('Master product 2'), findsOneWidget);
      expect(find.text('Master product 1'), findsNothing);
      expect(find.text('12'), findsOneWidget);
      expect(api.detailReads, isEmpty);
      await api.close(tester);
    }, () => MockClient(api.respond));
  });

  testWidgets('master list failure retries without loading unrelated data',
      (tester) async {
    final api = _OrdersApi()..failLists = 1;
    await http.runWithClient(() async {
      await api.mount(tester);
      await tester.pumpAndSettle();
      expect(find.byType(AppRetryState), findsOneWidget);
      expect(api.detailReads, isEmpty);
      expect(api.imageReads, isEmpty);
      await tester.tap(find.descendant(
          of: find.byType(AppRetryState), matching: find.byType(TextButton)));
      await tester.pumpAndSettle();
      expect(api.listQueries, hasLength(2));
      expect(find.text('Master product 1'), findsOneWidget);
      expect(api.detailReads, isEmpty);
      await api.close(tester);
    }, () => MockClient(api.respond));
  });

  testWidgets('material tabs scope the visible rows, pagination and search',
      (tester) async {
    final api = _OrdersApi();
    api.listResponse = (request) async {
      final query = request.url.queryParameters;
      final material = query['material_id'];
      final search = query['search'] ?? '';
      final cursor = query['cursor'];
      final hasNext = material == 'mcp' && search.isEmpty && cursor == null;
      final ids = switch ((material, search, cursor)) {
        (null, '', null) => [1, 2, 3],
        (null, 'master product 3', null) => [3],
        ('cpp', '', null) => [1, 2],
        ('mcp', '', null) => [2],
        ('mcp', '', 'next-mcp') => [3],
        ('mcp', 'master product 3', null) => [3],
        _ => throw StateError('Unexpected query: $query'),
      };
      return _response({
        ...api.window(search: search),
        'scope': 'master|$material|$search',
        if (material != null) ...{
          'material_id': material,
          'selected_material_id': material,
        },
        'materials': [
          {'material_id': 'cpp', 'material_name': 'CPP'},
          {'material_id': 'mcp', 'material_name': 'MCP'},
          {'material_id': 'pe-pr', 'material_name': 'PE PR'},
        ],
        'rows': ids.map(api.row).toList(),
        'total': hasNext || cursor != null ? 2 : ids.length,
        'next_cursor': hasNext ? 'next-mcp' : null,
      });
    };
    await http.runWithClient(() async {
      await api.mount(tester);
      await tester.pumpAndSettle();
      final phaseTabs = find.byType(TabBar).first;
      expect(tester.widget<TabBar>(phaseTabs).isScrollable, isFalse);
      final phaseBarWidth = tester.getSize(phaseTabs).width;
      final phaseCenters = [
        for (final label in ['Rejasiz', 'Jarayonda', 'Tayyor'])
          tester.getCenter(find.ancestor(of: find.text(label), matching: find.byType(Tab)).first).dx,
      ];
      expect(phaseCenters[1] - phaseCenters[0], closeTo(phaseBarWidth / 3, 1));
      expect(phaseCenters[2] - phaseCenters[1], closeTo(phaseBarWidth / 3, 1));
      final tabs = tester.widget<TabBar>(find.byType(TabBar).last);
      expect(tabs.controller!.index, 0);
      expect(tabs.controller!.length, 4);
      expect(tabs.isScrollable, isFalse);
      expect(find.descendant(of: find.byType(TabBar), matching: find.text('Barchasi')),
          findsOneWidget);
      expect(tester.getCenter(find.text('Barchasi')).dx,
          lessThan(tester.getCenter(find.text('CPP')).dx));
      expect(api.listQueries.single, isNot(contains('material_id')));
      expect(api.legacyMaterialReads, 0);
      expect(find.text('Master product 1'), findsOneWidget);
      expect(find.text('Master product 2'), findsOneWidget);
      expect(find.text('Master product 3'), findsOneWidget);

      await tester.tap(find.text('MCP'));
      await tester.pumpAndSettle();
      expect(api.listQueries.last['material_id'], 'mcp');
      expect(find.text('Master product 1'), findsNothing);
      expect(find.text('Master product 2'), findsOneWidget);
      await tester.tap(find.text('Yana yuklash'));
      await tester.pumpAndSettle();
      expect(api.listQueries.last['cursor'], 'next-mcp');
      expect(api.listQueries.last['material_id'], 'mcp');
      expect(find.text('Master product 3'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('app-search-open')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText).first, 'master product 3');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(api.listQueries.last['material_id'], 'mcp');
      expect(api.listQueries.last['search'], 'master product 3');
      expect(find.text('Master product 2'), findsNothing);
      expect(find.text('Master product 3'), findsOneWidget);
      await tester.tap(find.text('Barchasi'));
      await tester.pumpAndSettle();
      expect(api.listQueries.last, isNot(contains('material_id')));
      expect(api.listQueries.last['search'], 'master product 3');
      expect(find.text('Master product 3'), findsOneWidget);
      await api.close(tester);
    }, () => MockClient(api.respond));
  });

  testWidgets('old ERP restores the material tabs without filtering all rows',
      (tester) async {
    final api = _OrdersApi();
    const materials = [
      {'material_id': 'cpp', 'material_name': 'CPP'},
      {'material_id': 'mcp', 'material_name': 'MCP'},
    ];
    api.legacyMaterialResponse = _response({
      ...api.window(),
      'material_id': '',
      'selected_material_id': 'cpp',
      'materials': materials,
      'total': 1,
      'rows': [api.row(1)],
    });
    api.listResponse = (request) async {
      final material = request.url.queryParameters['material_id'];
      if (material == null) return _response(api.window());
      expect(material, 'mcp');
      return _response({
        ...api.window(),
        'scope': 'master|mcp',
        'material_id': material,
        'selected_material_id': material,
        'materials': materials,
        'total': 1,
        'rows': [api.row(2)],
      });
    };

    await http.runWithClient(() async {
      await api.mount(tester);
      await tester.pumpAndSettle();
      expect(api.legacyMaterialReads, 1);
      expect(tester.widget<TabBar>(find.byType(TabBar).last).controller!.index, 0);
      expect(find.text('Barchasi'), findsOneWidget);
      expect(find.text('CPP'), findsOneWidget);
      expect(find.text('MCP'), findsOneWidget);
      expect(find.text('Master product 1'), findsOneWidget);
      expect(find.text('Master product 2'), findsOneWidget);

      final baseVersion = api.window()['version'];
      api.revision++;
      api.events.add({
        ...api.window(),
        'type': 'list_delta',
        'base_version': baseVersion,
        'order_ids': ['zakaz-1', 'zakaz-3'],
        'removed_ids': ['zakaz-2'],
        'upserts': [api.row(3)],
      }..remove('rows'));
      await tester.pumpAndSettle();
      expect(api.legacyMaterialReads, 1);
      expect(find.text('CPP'), findsOneWidget);
      expect(find.text('Master product 3'), findsOneWidget);

      await tester.tap(find.text('MCP'));
      await tester.pumpAndSettle();
      expect(api.listQueries.last['material_id'], 'mcp');
      expect(find.text('Master product 1'), findsNothing);
      expect(find.text('Master product 2'), findsOneWidget);
      await api.close(tester);
    }, () => MockClient(api.respond));
  });

  testWidgets('preparation phases keep the material and replan only uncovered metres on a delta',
      (tester) async {
    final api = _OrdersApi();
    Map<String, Object?> roll(int id, int metres) => {
      ...api.row(id),
      'material_layers': [
        {'material_name': 'CPP', 'micron': 12, 'status': 'partial',
          'ready_m': 100, 'queued_m': 200, 'remaining_m': metres},
      ],
      'cutting': {
        'width_mm': id == 1 ? 795 : 900,
        'length_m': 10000,
        'microns': [12],
        'remaining_m': {'12': metres},
        'last_job': 12,
      },
    };
    Map<String, dynamic> page(String phase, String? material) => {
      ...api.window(),
      'scope': 'phase|$phase|$material',
      'phase': phase,
      'materials': [{'material_id': 'cpp', 'material_name': 'CPP'}],
      if (material != null) ...{
        'material_id': material,
        'selected_material_id': material,
        'micron_counts': {'12': 2},
      },
      'rows': switch (phase) {
        'active' => [roll(1, 6000), roll(2, 3000)],
        'ready' => [roll(3, 0)],
        _ => [api.row(4)],
      },
      'total': phase == 'active' ? 2 : 1,
    };
    api.listResponse = (request) async {
      final query = request.url.queryParameters;
      return _response(page(query['phase']!, query['material_id']));
    };
    await http.runWithClient(() async {
      await api.mount(tester);
      await tester.pumpAndSettle();
      expect(find.text('Master product 4'), findsOneWidget);
      await tester.tap(find.text('CPP'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Jarayonda'));
      await tester.pumpAndSettle();
      expect(api.listQueries.last['material_id'], 'cpp');
      expect(find.text('Master product 4'), findsNothing);
      expect(find.textContaining('Navbatda 200 m'), findsNothing);
      expect(find.text('Master product 1'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('app-primary-navigation-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Avtomatik bichish').last);
      await tester.pumpAndSettle();
      expect(find.textContaining('3\u202f000\u00a0m'), findsOneWidget);
      final reads = api.listQueries.length;
      final baseline = page('active','cpp');
      api.events.add({
        ...baseline,
        'type': 'list_delta', 'base_version': baseline['version'],
        'version': 'e' * 64,
        'order_ids': ['zakaz-1','zakaz-2'], 'removed_ids': [],
        'upserts': [roll(1, 2000), roll(2, 1000)],
      }..remove('rows'));
      await tester.pumpAndSettle();
      expect(find.textContaining('1\u202f000\u00a0m'), findsOneWidget);
      expect(api.listQueries, hasLength(reads));
      api.events.add({
        ...baseline,
        'type': 'list_delta', 'base_version': 'e' * 64,
        'version': 'f' * 64,
        'order_ids': ['zakaz-1','zakaz-2'], 'removed_ids': [],
        'upserts': [roll(1, 0), roll(2, 0)],
      }..remove('rows'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Keng rulon yurishi:'), findsNothing);
      expect(find.text('Bichish uchun qoldiq metraj yo‘q.'), findsOneWidget);
      await tester.tap(find.text('Tayyor'));
      await tester.pumpAndSettle();
      expect(find.text('Master product 3'), findsOneWidget);
      expect(find.byKey(const ValueKey('preparation-cut-summary')), findsNothing);
      final unplanned = find.text('Rejasiz');
      await tester.ensureVisible(unplanned);
      await tester.pumpAndSettle();
      await tester.tap(unplanned);
      await tester.pumpAndSettle();
      expect(find.text('Master product 4'), findsOneWidget);
      expect(api.listQueries.last['phase'], 'free');
      await api.close(tester);
    }, () => MockClient((request) async {
      if (request.url.path.endsWith('/apparatus-settings')) {
        return _response({'ok': true, 'settings': {
          'mouth_width_min_m': 2.4, 'mouth_width_max_m': 2.52, 'width_rules': [],
        }});
      }
      return api.respond(request);
    }));
  });

  testWidgets('FAB plans all pages inline, selects orders and assists manual lanes',
      (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final api = _OrdersApi();
    Map<String, dynamic>? submitted;
    var submissions = 0;
    api.listResponse = (request) async {
      final query = request.url.queryParameters;
      final more = query.containsKey('cursor');
      final material = query['material_id'];
      final micron = int.tryParse(query['micron'] ?? '');
      final ids = more ? [2, if (micron == null) 3] : [1];
      return _response({
        ...api.window(), 'scope': 'cuts|$material|$micron',
        if (material != null) ...{
          'material_id': material,
          'selected_material_id': material,
          'micron': micron,
          'micron_counts': {'12': 2, '14': 1},
        },
        'materials': [{'material_id': 'cpp', 'material_name': 'CPP'}],
        'total': micron == null ? 3 : 2, 'next_cursor': more ? null : 'next',
        'rows': [for (final i in ids) {
          ...api.row(i), if (material != null) 'cutting': {
            'width_mm': i == 1 ? 795 : 900,
            'length_m': i == 1 ? 66000 : 33000,
            'microns': [i == 3 ? 14 : 12],
          },
        }],
      });
    };
    await http.runWithClient(() async {
      await api.mount(tester);
      tester.view.physicalSize = const Size(360, 800);
      await tester.pumpAndSettle();
      await tester.tap(find.text('CPP'));
      await tester.pumpAndSettle();
      const auto = 'Avtomatik bichish';
      const selected = 'Tanlanganlardan bichish';
      const manual = 'Qo‘lda bichish';
      final firstRow = find.byKey(const ValueKey('preparation-order-zakaz-1'));
      final secondRow = find.byKey(const ValueKey('preparation-order-zakaz-2'));
      final thirdRow = find.byKey(const ValueKey('preparation-order-zakaz-3'));
      final rowHeight = tester.getSize(firstRow).height;
      final list = find.byKey(const ValueKey('preparation-orders-list'));
      final fab = find.byKey(const ValueKey('app-primary-navigation-button'));
      final summary = find.byKey(const ValueKey('preparation-cut-summary'));
      Finder inRow(Finder row, Finder child) =>
          find.descendant(of: row, matching: child);
      Future<void> mode(String name) async {
        await tester.tap(find.byKey(const ValueKey('app-primary-navigation-button')));
        await tester.pumpAndSettle();
        expect(find.text(auto), findsWidgets);
        expect(find.text(selected), findsWidgets);
        expect(find.text(manual), findsWidgets);
        await tester.tap(find.text(name).last);
        await tester.pumpAndSettle();
        expect(find.byType(BottomSheet), findsNothing);
        expect(find.text('CPP'), findsOneWidget);
      }

      await mode(auto);
      expect(api.listQueries.any((q) => q['cursor'] == 'next'), isTrue);
      expect(tester.getSize(firstRow).height, rowHeight);
      expect(inRow(firstRow, find.text('2 kadr')), findsOneWidget);
      expect(find.text('2\u202f490 mm'), findsOneWidget);
      expect(find.textContaining('33\u202f000\u00a0m'), findsOneWidget);
      expect(fab, findsNothing);
      expect(tester.getRect(list).overlaps(tester.getRect(summary)), isFalse);
      await tester.tap(find.byTooltip('Bichim tafsilotlari'));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.text('12 µm · 2 ta buyurtma · 3 ta kadr'), findsOneWidget);
      expect(find.text('3 ta rulon · 2 × 12\u202f000 m + 9\u202f000 m'), findsOneWidget);
      expect(find.text('2 × 795 mm'), findsOneWidget);
      expect(find.text('66\u202f000 m'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byTooltip('Keyingi bichim'), findsNothing);
      final submit = find.byKey(const ValueKey('preparation-cut-submit'));
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(find.text('Kadrlarning chapdan o‘ngga tartibi'), findsNothing);
      expect(find.text('Bichimni topshirish'), findsOneWidget);
      expect(find.text('Tayyor rulon ombori'), findsOneWidget);
      expect(find.text('2 ta buyurtma · 3 ta kadr'), findsOneWidget);
      expect(find.text('Jami 33\u202f000 m'), findsOneWidget);
      expect(find.text('3 ta rulon · 2 × 12\u202f000 m + 9\u202f000 m'), findsOneWidget);
      final confirm = find.widgetWithText(FilledButton, 'Navbatga topshirish');
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      await tester.tap(find.text('Formula tanlang'));
      await tester.pumpAndSettle();
      expect(find.text('Shnek formulasini tanlang'), findsOneWidget);
      expect(find.text('Boshqa xomashyo'), findsNothing);
      expect(find.text('Chala formula'), findsNothing);
      await tester.tap(find.text('Asosiy'));
      await tester.pumpAndSettle();
      expect(find.text('Asosiy'), findsOneWidget);
      expect(submitted, isNull);
      await tester.tap(find.text('Bekor qilish'));
      await tester.pumpAndSettle();
      expect(find.text('Bichimni topshirish'), findsNothing);
      expect(submissions, 0);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Formula tanlang'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Aralashma'));
      await tester.pumpAndSettle();
      expect(find.text('Aralashma'), findsOneWidget);
      expect(submissions, 0);
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(submissions, 1);
      expect(submitted, containsPair('material_id', 'cpp'));
      expect(submitted, containsPair('formula_variant_id', 'fv-mix'));
      expect(submitted, containsPair('warehouse', 'Tayyor rulon ombori'));
      expect(submitted, containsPair('micron', 12));
      expect(submitted, containsPair('parent_metres', 33000));
      expect(submitted, containsPair('roll_limit_m', 12000));
      expect(submitted!.containsKey('lane_order'), isFalse);
      expect(submitted?['orders'], [
        {'order_id': 'zakaz-1', 'width_mm': 795, 'lanes': 2, 'metres': 66000},
        {'order_id': 'zakaz-2', 'width_mm': 900, 'lanes': 1, 'metres': 33000},
      ]);
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byTooltip('Bichim panelini yig‘ish'));
      await tester.tap(find.byTooltip('Bichim panelini yig‘ish'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('manual-cut-strip')), findsOneWidget);
      await tester.tap(find.byTooltip('Bichim panelini kengaytirish'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byTooltip('Bichishni yopish'));
      await tester.tap(find.byTooltip('Bichishni yopish'));
      await tester.pumpAndSettle();
      await mode(selected);
      final firstCheck = inRow(firstRow, find.byType(Checkbox));
      final thirdCheck = inRow(thirdRow, find.byType(Checkbox));
      await tester.tap(firstCheck);
      await tester.pumpAndSettle();
      expect(tester.getSize(firstRow).height, rowHeight);
      expect(inRow(firstRow, find.text('3 kadr')), findsNothing);
      expect(find.textContaining('en oralig‘iga mos bichim topilmadi'), findsOneWidget);
      expect(find.textContaining('Keng rulon yurishi:'), findsNothing);
      final secondCheck = inRow(secondRow, find.byType(Checkbox));
      await tester.tap(secondCheck);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('manual-cut-strip')), findsOneWidget);
      await tester.tap(find.byTooltip('Bichim tafsilotlari'));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.text('12 µm · 2 ta buyurtma · 3 ta kadr'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(secondCheck);
      await tester.pumpAndSettle();
      await tester.tap(thirdCheck);
      await tester.pumpAndSettle();
      expect(tester.widget<Checkbox>(thirdCheck).value, isTrue);
      expect(inRow(thirdRow, find.text('2 kadr')), findsNothing);
      expect(inRow(secondRow, find.text('1 kadr')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('preparation-micron-filter')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('preparation-micron-12')));
      await tester.pumpAndSettle();
      expect(tester.widget<Checkbox>(firstCheck).value, isTrue);
      expect(thirdCheck, findsNothing);
      expect(find.textContaining('1 ta buyurtma yangi shartlarga'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('preparation-micron-filter')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Barchasi').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Bichishni yopish'));
      await tester.pumpAndSettle();
      await mode(manual);
      expect(find.textContaining('qalinlik filtrini tanlang'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('preparation-micron-filter')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('preparation-micron-12')));
      await tester.pumpAndSettle();
      final plus = find.byTooltip('ORDER-1 kadrini oshirish');
      final strip = find.byKey(const ValueKey('manual-cut-strip'));
      expect(fab, findsNothing);
      expect(find.textContaining('795 mm'), findsWidgets);
      expect(tester.getRect(list).overlaps(tester.getRect(summary)), isFalse);
      await tester.tap(inRow(firstRow, find.text('Kadr')));
      await tester.pumpAndSettle();
      expect(tester.getSize(firstRow).height, rowHeight);
      expect(plus, findsOneWidget);
      expect(find.text('Minimumga 1\u202f605 mm kerak'), findsOneWidget);
      await tester.tap(plus);
      await tester.pumpAndSettle();
      expect(find.text('1\u202f590 mm'), findsOneWidget);
      expect(find.text('Minimumga 810 mm kerak'), findsOneWidget);
      expect(inRow(strip, find.text('795 mm')), findsNWidgets(2));
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      final fill = find.text('Enni to‘ldirish');
      await tester.tap(fill);
      await tester.pumpAndSettle();
      expect(find.text('2\u202f490 mm'), findsOneWidget);
      expect(find.text('30 mm bo‘sh'), findsOneWidget);
      expect(find.textContaining('3 kadr'), findsOneWidget);
      expect(find.textContaining('33\u202f000\u00a0m'), findsOneWidget);
      // The same layout was already submitted in automatic mode.
      expect(find.text('Topshirildi'), findsOneWidget);
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      expect(inRow(strip, find.text('01')), findsNWidgets(2));
      expect(tester.getRect(list).overlaps(tester.getRect(summary)), isFalse);
      expect(inRow(strip, find.text('900 mm')), findsOneWidget);
      await tester.tap(find.byTooltip('Bichim tafsilotlari'));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsOneWidget);
      final sheet = find.byType(BottomSheet);
      expect(inRow(sheet, find.text('12 µm · 2 ta buyurtma · 3 ta kadr')), findsOneWidget);
      expect(inRow(sheet, strip), findsOneWidget);
      expect(inRow(sheet, find.text('Bo‘sh en')), findsOneWidget);
      expect(inRow(sheet, find.text('30 mm')), findsOneWidget);
      expect(inRow(sheet, find.text('2 × 795 mm')), findsOneWidget);
      expect(inRow(sheet, find.text('66\u202f000 m')), findsOneWidget);
      expect(inRow(sheet, find.textContaining('Astatka')), findsNothing);
      expect(find.textContaining('3 ta rulon · 2 ×'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(plus);
      await tester.pumpAndSettle();
      expect(find.text('3\u202f285 mm'), findsOneWidget);
      tester.view.physicalSize = const Size(320, 640);
      await tester.pumpAndSettle();
      expect(tester.getRect(list).overlaps(tester.getRect(summary)), isFalse);
      expect(tester.getRect(summary).contains(tester.getCenter(submit)), isTrue);
      expect(find.text('765 mm ortiq'), findsOneWidget);
      expect(find.textContaining('4 kadr'), findsOneWidget);
      expect(inRow(strip, find.text('01')), findsNWidgets(3));
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      await tester.tap(find.byTooltip('Bichim tafsilotlari'));
      await tester.pumpAndSettle();
      expect(inRow(sheet, find.text('Ortiqcha en')), findsOneWidget);
      expect(inRow(sheet, find.text('765 mm')), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('ORDER-1 kadrini kamaytirish'));
      await tester.pumpAndSettle();
      expect(find.text('2\u202f490 mm'), findsOneWidget);
      final firstMinus = find.byTooltip('ORDER-1 kadrini kamaytirish');
      final secondMinus = find.byTooltip('ORDER-2 kadrini kamaytirish');
      final collapse = find.byTooltip('Bichim panelini yig‘ish');
      final expand = find.byTooltip('Bichim panelini kengaytirish');
      final expandedHeight = tester.getSize(summary).height;
      await tester.tap(collapse);
      await tester.pumpAndSettle();
      expect(tester.getSize(summary).height, lessThan(expandedHeight));
      expect(fab, findsNothing);
      expect(submit, findsNothing);
      expect(find.text('2\u202f490 mm'), findsOneWidget);
      expect(inRow(strip, find.text('01')), findsNWidgets(2));
      await tester.tap(expand);
      await tester.pumpAndSettle();
      expect(submit, findsOneWidget);
      expect(find.text('2\u202f490 mm'), findsOneWidget);
      await tester.tap(collapse);
      await tester.pumpAndSettle();
      await tester.tap(secondMinus);
      await tester.pumpAndSettle();
      expect(expand, findsOneWidget);
      expect(fab, findsNothing);
      await tester.tap(firstMinus);
      await tester.pumpAndSettle();
      expect(fab, findsNothing);
      await tester.tap(firstMinus);
      await tester.pumpAndSettle();
      expect(summary, findsNothing);
      expect(find.byKey(const ValueKey('preparation-orders-list')), findsOneWidget);
      expect(find.text('Master customer 1'), findsOneWidget);
      expect(fab, findsOneWidget);
      expect(api.detailReads, isEmpty);
      await api.close(tester);
    }, () => MockClient((request) {
      if (request.url.path.endsWith('/preparation/snapshot')) {
        return Future.value(_response({
          'assigned_warehouses': ['Tayyor rulon ombori'],
          'materials': [],
          'orders': [],
          'history': [],
        }));
      }
      if (request.url.path.endsWith('/formula-catalog')) {
        final recipe = {
          'id': 'fv-cutting',
          'name': 'Asosiy',
          'formula_code': '950400000003',
          'product_code': 'product-1',
          'product_title': 'Master product 1',
          'material_id': 'cpp',
          'material_name': 'CPP',
          'order_codes': ['ORDER-1'],
          'shares_complete': true,
        };
        return Future.value(_response({'formulas': [
          recipe,
          {...recipe, 'id': 'fv-mix', 'name': 'Aralashma',
            'material_id': 'pe', 'material_name': 'PE',
            'additional_materials': [
              {'material_id': 'cpp', 'material_name': 'CPP'},
            ]},
          {...recipe, 'id': 'fv-other', 'name': 'Boshqa xomashyo',
            'material_id': 'pe', 'material_name': 'PE'},
          {...recipe, 'id': 'fv-draft', 'name': 'Chala formula',
            'shares_complete': false},
        ]}));
      }
      if (request.url.path.endsWith('/cutting/submit')) {
        submissions++;
        submitted = jsonDecode(request.body) as Map<String, dynamic>;
        return Future.value(_response({'job': {
          'id': 42, 'revision': 0, 'status': 'pending', 'submitted_at': 1700000000,
          'reported_remainder_m': 0,
          'plan': {
            ...submitted!, 'material_name': 'CPP', 'extra_width_mm': 0,
            'orders': [for (final order in submitted!['orders'] as List)
              {...order as Map, 'code': '', 'title': 'Master product'}],
          },
        }}));
      }
      if (request.url.path.endsWith('/apparatus-settings')) {
        return Future.value(_response({'ok': true, 'settings': {
          'mouth_width_min_m': 2.4, 'mouth_width_max_m': 2.52, 'width_rules': [],
          'roll_limits': [{'micron': 12, 'max_metres': 12000}],
          'rezka_apparatus_enabled': true,
          'rezka_setup': {
            'large': {'max_width_mm': 2500},
            'small': {'max_width_mm': 1600},
          },
        }}));
      }
      return api.respond(request);
    }));
  });

  testWidgets('CPP apparatus mixes orders and formulas only in Barchasi',
      (tester) async {
    final api = _OrdersApi();
    Map<String, dynamic>? submitted;
    var offerMultipleWarehouses = true;
    const materials = [
      {'material_id': 'cpp', 'material_name': 'CPP'},
      {'material_id': 'mcp', 'material_name': 'MCP'},
      {'material_id': 'pe', 'material_name': 'PE'},
    ];
    api.listResponse = (request) async {
      final query = request.url.queryParameters;
      final material = query['material_id'];
      final mixed = material == null;
      expect(query['cpp_cutting'], mixed ? 'true' : null);
      return _response({
        ...api.window(),
        'scope': 'cut|$material',
        if (mixed) 'mixed_cutting': true,
        if (!mixed) ...{
          'material_id': material,
          'selected_material_id': material,
        },
        'materials': materials,
        'micron_counts': {'12': mixed ? 2 : 1},
        'total': mixed ? 2 : 1,
        'rows': [
          for (final i in [1, if (mixed) 2])
            {
              ...api.row(i),
              'cutting': {
                'width_mm': i == 1 ? 1100 : 1300,
                'length_m': 3000,
                'microns': [12],
              },
            },
        ],
      });
    };
    Future<void> startCutSubmission() async {
      if (find.byTooltip('Bichishni yopish').evaluate().isNotEmpty) {
        await tester.ensureVisible(find.byTooltip('Bichishni yopish'));
        await tester.tap(find.byTooltip('Bichishni yopish'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byKey(const ValueKey('app-primary-navigation-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Avtomatik bichish'));
      await tester.pumpAndSettle();
      final submit = find.byKey(const ValueKey('preparation-cut-submit'));
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
    }

    await http.runWithClient(() async {
      await api.mount(tester);
      await tester.pumpAndSettle();
      await startCutSubmission();
      expect(find.byType(SimpleDialog), findsNothing);
      await tester.tap(find.text('Ombor tanlang'));
      await tester.pumpAndSettle();
      final warehousePicker = find.byType(M3PickerSheet<String>);
      expect(warehousePicker, findsOneWidget);
      final warehouseSearch = find.descendant(
          of: warehousePicker, matching: find.byType(EditableText));
      await tester.enterText(warehouseSearch, 'tayyor');
      await tester.pumpAndSettle();
      expect(find.text('Zaxira ombori'), findsNothing);
      await tester.tap(find.text('Tayyor rulon ombori'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Formula tanlang'));
      await tester.pumpAndSettle();
      for (final name in ['CPP formulasi', 'MCP formulasi', 'PE formulasi']) {
        expect(find.text(name), findsOneWidget);
      }
      expect(find.text('Boshqa xomashyo formulasi'), findsNothing);
      expect(find.text('Umumiy'), findsOneWidget);
      await tester.tap(find.text('Umumiy'));
      await tester.pumpAndSettle();
      expect(find.text('PE · 12 µm'), findsWidgets);
      expect(find.textContaining('Rulon soni belgilanmagan'), findsOneWidget);
      expect(submitted, isNull);
      await tester.tap(find.text('Navbatga topshirish'));
      await tester.pumpAndSettle();
      expect(submitted, containsPair('mixed_materials', true));
      expect(submitted, containsPair('material_id', 'pe'));
      expect(submitted, containsPair('formula_variant_id', 'fv-shared'));
      expect(submitted, containsPair('warehouse', 'Tayyor rulon ombori'));
      expect((submitted!['orders'] as List).map((row) => row['order_id']),
          ['zakaz-1', 'zakaz-2']);

      await tester.tap(find.text('CPP').first);
      await tester.pumpAndSettle();
      expect(find.text('Master product 2'), findsNothing);
      offerMultipleWarehouses = false;
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await startCutSubmission();
      expect(warehouseSearch, findsNothing);
      await tester.tap(find.text('Formula tanlang'));
      await tester.pumpAndSettle();
      expect(find.text('CPP formulasi'), findsOneWidget);
      expect(find.text('MCP formulasi'), findsNothing);
      expect(find.text('PE formulasi'), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await api.close(tester);
    }, () => MockClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/apparatus-settings')) {
        return _response({'settings': {
          'mouth_width_min_m': 2.1, 'mouth_width_max_m': 2.5,
          'cpp_apparatus_enabled': true,
        }});
      }
      if (path.endsWith('/snapshot')) {
        return _response({
          'assigned_warehouses': [
            'Tayyor rulon ombori',
            if (offerMultipleWarehouses) 'Zaxira ombori',
          ],
          'materials': [],
          'orders': [],
          'history': [],
        });
      }
      if (path.endsWith('/formula-catalog')) {
        return _response({'formulas': [
          {
            'id': 'fv-shared', 'name': 'Umumiy',
            'product_code': '', 'product_title': '', 'order_codes': [],
            'material_id': 'other', 'material_name': 'Boshqa xomashyo',
            'additional_materials': [materials.last],
            'shares_complete': true,
          },
          for (final material in [
            ...materials,
            {'material_id': 'other', 'material_name': 'Boshqa xomashyo'}
          ])
            {
              ...material,
              'id': 'fv-${material['material_id']}',
              'name': '${material['material_name']} formulasi',
              'product_code': '',
              'product_title': '',
              'order_codes': [],
              'shares_complete': true,
            },
        ]});
      }
      if (path.endsWith('/cutting/submit')) {
        submitted = jsonDecode(request.body) as Map<String, dynamic>;
        return _response({'job': {
          'id': 42, 'revision': 0, 'status': 'pending', 'submitted_at': 1700000000,
          'reported_remainder_m': 0,
          'plan': {
            ...submitted!, 'material_name': 'PE', 'extra_width_mm': 0,
            'orders': [for (final order in submitted!['orders'] as List)
              {...order as Map, 'code': '', 'title': ''}],
          },
        }});
      }
      return api.respond(request);
    }));
  });

  testWidgets('narrow Hadavoy fits beside all four lanes and the free width',
      (tester) async {
    const groups = <PreparationCutGroup>[
      (orderId: 'a', hadavoyIndex: null, label: '0126', title: 'Shakar',
          width: 505, count: 4, metres: 156000),
      (orderId: null, hadavoyIndex: 0, label: 'Hadavoy', title: 'Hadavoy',
          width: 123, count: 1, metres: 39000),
    ];
    final stock = find.byKey(const ValueKey('cut-hadavoy-0'));
    final free = find.byKey(const ValueKey('cut-add-hadavoy'));
    Finder lane(int i) => find.byKey(ValueKey('cut-lane-a-$i'));
    for (final width in [354.0, 328.0, 268.0]) {
      (int, int)? moved;
      int? edited;
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: Center(
        child: SizedBox(width: width, child: PreparationCutStrip(groups,
          extra: 10, free: 377, laneOrder: const ['a', 'a', 'a', 'a', '@0'],
          lengths: const {'a': [39000, 39000, 39000, 39000]},
          onHadavoy: (_) {},
          onMove: (from, to) => moved = (from, to),
          onLaneLongPress: (_, i) => edited = i,
        )),
      ))));
      final bounds = tester.getRect(find.byType(PreparationCutStrip));
      expect(find.text('377 mm'), findsOneWidget);
      for (final cell in [...List.generate(4, lane), stock, free]) {
        final rect = tester.getRect(cell);
        expect(rect.left, greaterThanOrEqualTo(bounds.left - .01));
        expect(rect.right, lessThanOrEqualTo(bounds.right + .01));
        expect(rect.width, greaterThanOrEqualTo(width >= 328 ? 47.9 : 40));
        expect(cell.hitTestable(), findsOneWidget);
      }
      await tester.drag(stock, tester.getCenter(lane(1)) - tester.getCenter(stock));
      await tester.pumpAndSettle();
      expect(moved, (4, 1));
      await tester.longPress(lane(3));
      expect(edited, 3);
    }
  });

  testWidgets('free strip space adds, edits, removes and submits unassigned hadavoy lanes',
      (tester) async {
    final api = _OrdersApi()..rowCount = 1;
    Map<String, dynamic>? submitted;
    api.listResponse = (request) async {
      final material = request.url.queryParameters['material_id'];
      return _response({
        ...api.window(),
        'scope': 'stock|$material',
        'phase': 'free',
        if (material != null) ...{
          'material_id': material, 'selected_material_id': material,
          'micron_counts': {'60': 1},
        },
        'materials': [{'material_id': 'cpp', 'material_name': 'CPP'}],
        'rows': [{
          ...api.row(1),
          if (material != null) 'cutting': {
            'width_mm': 735, 'length_m': 38000, 'microns': [60],
          },
        }],
      });
    };
    await http.runWithClient(() async {
      await api.mount(tester);
      tester.view.physicalSize = const Size(390, 815);
      await tester.pumpAndSettle();
      Future<void> tap(Finder target) async {
        await tester.ensureVisible(target);
        await tester.tap(target);
        await tester.pumpAndSettle();
      }
      final free = find.byKey(const ValueKey('cut-add-hadavoy'));
      void expectFreeWidth(Finder gap) {
        expect(find.descendant(of: gap, matching: find.byType(Icon)), findsNothing);
        expect(find.descendant(of: gap, matching: find.textContaining('mm')), findsOneWidget);
      }
      final width = find.byKey(const ValueKey('hadavoy-width'));
      final metres = find.byKey(const ValueKey('hadavoy-metres'));
      final add = find.widgetWithText(FilledButton, 'Qo‘shish');
      final submit = find.byKey(const ValueKey('preparation-cut-submit'));
      await tap(find.text('CPP'));
      await tap(find.byKey(const ValueKey('app-primary-navigation-button')));
      await tap(find.text('Qo‘lda bichish').last);
      await tap(find.text('Kadr'));
      await tap(find.byTooltip('ORDER-1 kadrini oshirish'));
      expectFreeWidth(free);
      await tap(find.byTooltip('Bichim tafsilotlari'));
      final detailsGap = find.descendant(of: find.byType(BottomSheet), matching: free);
      expectFreeWidth(detailsGap);
      await tap(detailsGap);
      expect(tester.widget<TextFormField>(metres).initialValue, '19000');
      await tap(find.widgetWithText(OutlinedButton, 'Bekor qilish'));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tap(free);
      expect(tester.widget<TextFormField>(metres).initialValue, '19000');
      final cancel = find.widgetWithText(OutlinedButton, 'Bekor qilish');
      expect(tester.getSize(cancel), tester.getSize(add));
      expect(tester.getRect(cancel).right, lessThan(tester.getRect(add).left));
      for (final value in ['0', '-1', '1051']) {
        await tester.enterText(width, value);
        await tester.pumpAndSettle();
        expect(tester.widget<FilledButton>(add).onPressed, isNull);
      }
      await tester.enterText(width, '700');
      await tester.pumpAndSettle();
      resume(tester, fromBackground: true);
      await tester.pumpAndSettle();
      expect(find.textContaining('Bichim yangilandi'), findsNothing);
      expect(tester.widget<FilledButton>(add).onPressed, isNotNull);
      await tap(add);
      expect(find.text('Minimumga 20 mm kerak'), findsOneWidget);
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      await tap(find.text('Hadavoy'));
      final save = find.widgetWithText(FilledButton, 'Saqlash');
      expect(tester.widget<FilledButton>(save).onPressed, isNull);
      expect(tester.getSize(cancel), tester.getSize(save));
      await tester.enterText(width, '550');
      await tester.enterText(metres, '18000');
      await tester.pumpAndSettle();
      await tap(find.widgetWithText(FilledButton, 'Saqlash'));
      await tap(free);
      await tester.enterText(width, '500');
      await tester.pumpAndSettle();
      await tap(add);
      expect(free, findsNothing);
      await tap(find.text('Hadavoy').last);
      await tap(find.byTooltip('Hadavoy kadrni o‘chirish'));
      await tap(free);
      await tester.enterText(width, '500');
      await tester.enterText(metres, '20000');
      await tester.pumpAndSettle();
      expect(find.text('Hadavoy 1 · 550 mm × 2\u202f000 m'), findsOneWidget);
      expect(find.text('01 · 1-kadr · 735 mm × 1\u202f000 m'), findsOneWidget);
      expect(find.textContaining('Jami astatka'), findsNothing);
      await tap(add);
      expect(find.textContaining('Jami astatka'), findsNothing);
      expect(find.text('01 · 1-kadr · 735 mm × 1\u202f000 m'), findsOneWidget);
      expect(find.text('01 · 2-kadr · 735 mm × 1\u202f000 m'), findsOneWidget);
      expect(find.text('Hadavoy 1 · 550 mm × 2\u202f000 m'), findsOneWidget);
      final lastStock = find.text('Hadavoy').last;
      final secondLane = find.byKey(const ValueKey('cut-lane-zakaz-1-1'));
      await tester.drag(lastStock, tester.getCenter(secondLane) - tester.getCenter(lastStock));
      await tester.pumpAndSettle();
      await tap(submit);
      await tap(find.text('Formula tanlang'));
      await tap(find.text('Asosiy'));
      await tap(find.widgetWithText(FilledButton, 'Navbatga topshirish'));
      expect(submitted?['parent_metres'], 20000);
      expect(submitted?['lane_order'], ['zakaz-1', '@1', 'zakaz-1', '@0']);
      expect(submitted?['width_mm'], 2530);
      expect(submitted?['orders'].single['metres'], 38000);
      final stock = (submitted!['variants'] as List).where((v) => v['hadavoy'] == true);
      expect(stock.map((v) => v['width_mm']), [550, 500]);
      expect(stock.map((v) => v['metres_per_lane']), [18000, 20000]);
      expect(stock.every((v) => v['order_id'] == null), isTrue);
      await api.close(tester);
    }, () => MockClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/apparatus-settings')) {
        return _response({'settings': {
          'variant_limit_m': 4000, 'mouth_width_min_m': 2.2, 'mouth_width_max_m': 2.53,
          'width_rules': [{'from_micron': 60, 'to_micron': 60, 'extra_mm': 10}],
        }});
      }
      if (path.endsWith('/preparation/snapshot')) {
        return _response({'assigned_warehouses': ['Tayyor'], 'materials': [], 'orders': [], 'history': []});
      }
      if (path.endsWith('/formula-catalog')) {
        return _response({'formulas': [{
          'id': 'fv-cutting', 'name': 'Asosiy', 'formula_code': '950400000003',
          'product_code': 'product-1', 'product_title': 'Master product 1',
          'material_id': 'cpp', 'material_name': 'CPP',
          'order_codes': ['ORDER-1'], 'shares_complete': true,
        }]});
      }
      if (path.endsWith('/cutting/submit')) {
        submitted = jsonDecode(request.body) as Map<String, dynamic>;
        api.revision++;
        return _response({'job': {
          'id': 42, 'revision': 0, 'status': 'pending', 'submitted_at': 1700000000,
          'reported_remainder_m': 0,
          'plan': {
            ...submitted!, 'material_name': 'CPP', 'extra_width_mm': 0,
            'orders': [for (final order in submitted!['orders'] as List)
              {...order as Map, 'code': '01', 'title': 'Master product'}],
          },
        }});
      }
      return api.respond(request);
    }));
  });

  testWidgets('both strips distribute only on request and keep the remainder selectable',
      (tester) async {
    final api = _OrdersApi()..rowCount = 1;
    Map<String, dynamic>? submitted;
    Completer<void>? refreshing;
    var remaining = 1000;
    api.listResponse = (request) async {
      if (refreshing != null) await refreshing!.future;
      final material = request.url.queryParameters['material_id'];
      return _response({
        ...api.window(),
        'scope': 'partial|$material',
        'phase': 'free',
        if (material != null) ...{
          'material_id': material, 'selected_material_id': material,
          'micron_counts': {'50': 1},
        },
        'materials': [{'material_id': 'cpp', 'material_name': 'CPP'}],
        'rows': [{
          ...api.row(1),
          if (material != null) 'cutting': {
            'width_mm': 575, 'length_m': 14500, 'microns': [50],
            'remaining_m': {'50': submitted == null ? 14500 : remaining},
            'last_job': submitted == null ? 0 : 42,
          },
        }],
      });
    };
    await http.runWithClient(() async {
      await api.mount(tester);
      tester.view.physicalSize = const Size(390, 815);
      await tester.pumpAndSettle();
      Future<void> tap(Finder target) async {
        await tester.ensureVisible(target);
        await tester.tap(target);
        await tester.pumpAndSettle();
      }
      final field = find.byKey(const ValueKey('cut-order-metres'));
      final confirm = find.widgetWithText(FilledButton, 'Tasdiqlash');
      final distribute = find.text('Teng taqsimlash');
      Finder lane(int index) => find.byKey(ValueKey('cut-edit-lane-$index'));
      Future<void> open(Finder parent, int index, String expected) async {
        final lanes = find.descendant(of: parent, matching: find.byKey(ValueKey('cut-lane-zakaz-1-$index')));
        await tester.longPress(lanes.last);
        await tester.pumpAndSettle();
        expect(tester.widget<TextFormField>(field).initialValue, expected);
        expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      }
      Future<void> enter(String text) async {
        await tester.enterText(field, text);
        await tester.pumpAndSettle();
      }
      await tap(find.text('CPP'));
      await tap(find.byKey(const ValueKey('app-primary-navigation-button')));
      await tap(find.text('Avtomatik bichish').last);
      final panel = find.byKey(const ValueKey('preparation-cut-summary'));
      await open(panel, 0, '3625');
      resume(tester);
      await tester.pumpAndSettle();
      expect(find.textContaining('Bichim yangilandi'), findsNothing);
      final cancel = find.widgetWithText(OutlinedButton, 'Bekor qilish');
      expect(tester.getSize(cancel), tester.getSize(confirm));
      expect(tester.getRect(cancel).right, lessThan(tester.getRect(confirm).left));
      final first = tester.getRect(lane(0));
      expect(tester.getRect(lane(1)).left - first.right, inInclusiveRange(2, 4));
      expect(tester.getRect(lane(3)).top, first.top);
      await tap(lane(1));
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      await tap(lane(0));
      await tap(find.byTooltip('1-kadrni qulflash'));
      expect(tester.widget<FilledButton>(confirm).onPressed, isNotNull);
      await tap(find.byTooltip('1-kadr qulfini ochish'));
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      await enter('3500');
      expect(tester.widget<FilledButton>(confirm).onPressed, isNotNull);
      final reads = api.listQueries.length;
      refreshing = Completer<void>();
      resume(tester, fromBackground: true);
      await tester.pump();
      expect(api.listQueries.length, greaterThan(reads));
      expect(find.textContaining('Bichim yangilandi'), findsNothing);
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      refreshing!.complete();
      refreshing = null;
      await tester.pumpAndSettle();
      expect(find.textContaining('Bichim yangilandi'), findsNothing);
      expect(tester.widget<FilledButton>(confirm).onPressed, isNotNull);
      expect(find.byTooltip('1-kadr qulfini ochish'), findsOneWidget);
      expect(find.descendant(of: lane(0), matching: find.text('3\u202f500 m')), findsOneWidget);
      await enter('3625,0');
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      for (final value in ['15000', '0', '-1', '']) {
        await enter(value);
        expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      }
      await enter('5000');
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      expect(find.descendant(of: lane(1), matching: find.text('3\u202f625 m')), findsOneWidget);
      await tap(distribute);
      expect(find.text('5\u202f500 m'), findsNothing);
      expect(find.text('01 · 2-kadr · 575 mm × 1\u202f833 m'), findsOneWidget);
      expect(find.text('01 · 3-kadr · 575 mm × 1\u202f833 m'), findsOneWidget);
      expect(find.text('01 · 4-kadr · 575 mm × 1\u202f834 m'), findsOneWidget);
      await tap(lane(1));
      expect(tester.widget<TextFormField>(field).initialValue, '3167');
      await tap(lane(0));
      expect(tester.widget<TextFormField>(field).initialValue, '5000');
      await tap(confirm);
      expect(find.byIcon(Icons.lock_outline), findsOneWidget);
      expect(find.textContaining('Jami astatka'), findsNothing);
      expect(find.text('01 · 4-kadr · 575 mm × 1\u202f834 m'), findsOneWidget);
      await tap(find.byTooltip('Bichim tafsilotlari'));
      final sheet = find.byType(BottomSheet);
      await open(sheet, 3, '3166');
      await enter('3167');
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      await enter('2166');
      expect(find.text('1\u202f000 m'), findsOneWidget);
      await tap(distribute);
      expect(find.descendant(of: lane(1), matching: find.text('3\u202f667 m')), findsOneWidget);
      await tap(find.text('Bekor qilish'));
      await open(sheet, 3, '3166');
      await enter('2166');
      resume(tester, fromBackground: true);
      await tester.pumpAndSettle();
      expect(find.textContaining('Bichim yangilandi'), findsNothing);
      await tap(confirm);
      expect(find.text('13\u202f500 m'), findsOneWidget);
      expect(find.descendant(of: sheet, matching: find.byIcon(Icons.lock_outline)), findsNWidgets(2));
      await open(sheet, 0, '5000');
      await tap(find.byTooltip('1-kadr qulfini ochish'));
      await tap(confirm);
      expect(find.descendant(of: sheet, matching: find.byIcon(Icons.lock_outline)), findsOneWidget);
      Finder frame(int i) => find.byKey(ValueKey('cut-lane-zakaz-1-$i')).last;
      await tester.drag(frame(3), tester.getCenter(frame(0)) - tester.getCenter(frame(3)));
      await tester.pumpAndSettle();
      expect(find.descendant(of: frame(0), matching: find.byIcon(Icons.lock_outline)), findsOneWidget);
      await open(sheet, 0, '2166');
      await tap(find.text('Bekor qilish'));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.descendant(of: frame(0), matching: find.text('2\u202f166 m')), findsOneWidget);
      await tap(find.byKey(const ValueKey('preparation-cut-submit')));
      await tap(find.text('Formula tanlang'));
      await tap(find.text('Asosiy'));
      await tap(find.widgetWithText(FilledButton, 'Navbatga topshirish'));
      expect(submitted?['parent_metres'], 5000);
      expect(submitted?['orders'].single['metres'], 13500);
      expect({for (final v in submitted!['variants']) v['lane_index']: v['metres_per_lane']},
          {0: 2834, 2: 1833, 3: 1833});
      expect(find.textContaining('Qoldiq 1\u202f000 m'), findsOneWidget);
      // Let the submission snackbar clear before checking the lock warning.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tap(find.byTooltip('Bichishni yopish'));
      await tap(find.byKey(const ValueKey('app-primary-navigation-button')));
      await tap(find.text('Qo‘lda bichish').last);
      await tap(find.text('Kadr'));
      await open(panel, 0, '1000');
      await enter('1001');
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      await enter('1000');
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      await tap(find.byTooltip('1-kadrni qulflash'));
      await tap(confirm);
      expect(find.byIcon(Icons.lock_outline), findsOneWidget);
      await tester.tap(find.byTooltip('ORDER-1 kadrini oshirish'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('Yangi kadrga metraj qolmadi'), findsOneWidget);
      expect(find.byIcon(Icons.lock_outline), findsOneWidget);
      await open(panel, 0, '1000');
      await enter('400');
      await tap(confirm);
      for (var i = 0; i < 3; i++) {
        await tap(find.byTooltip('ORDER-1 kadrini oshirish'));
      }
      await open(panel, 2, '200');
      await enter('300');
      await tap(distribute);
      await tap(confirm);
      await open(panel, 0, '400');
      await tap(find.text('Bekor qilish'));
      await open(panel, 3, '150');
      await enter('140');
      expect(tester.widget<FilledButton>(confirm).onPressed, isNotNull);
      remaining = 800;
      api.revision++;
      resume(tester, fromBackground: true);
      await tester.pumpAndSettle();
      expect(find.textContaining('Bichim yangilandi'), findsOneWidget);
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      await tap(find.text('Bekor qilish'));
      await api.close(tester);
    }, () => MockClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/apparatus-settings')) {
        return _response({'settings': {
          'variant_limit_m': 7000, 'mouth_width_min_m': 2.2, 'mouth_width_max_m': 2.5,
        }});
      }
      if (path.endsWith('/preparation/snapshot')) {
        return _response({'assigned_warehouses': ['Tayyor'], 'materials': [], 'orders': [], 'history': []});
      }
      if (path.endsWith('/formula-catalog')) {
        return _response({'formulas': [{
          'id': 'fv-cutting', 'name': 'Asosiy', 'formula_code': '950400000003',
          'product_code': 'product-1', 'product_title': 'Master product 1',
          'material_id': 'cpp', 'material_name': 'CPP',
          'order_codes': ['ORDER-1'], 'shares_complete': true,
        }]});
      }
      if (path.endsWith('/cutting/submit')) {
        submitted = jsonDecode(request.body) as Map<String, dynamic>;
        api.revision++;
        return _response({'job': {
          'id': 42, 'revision': 0, 'status': 'pending', 'submitted_at': 1700000000,
          'reported_remainder_m': 0,
          'plan': {
            ...submitted!, 'material_name': 'CPP', 'extra_width_mm': 0,
            'orders': [for (final order in submitted!['orders'] as List)
              {...order as Map, 'code': '01', 'title': 'Master product'}],
          },
        }});
      }
      return api.respond(request);
    }));
  });

  testWidgets('automatic cutting navigates multiple layouts and their details',
      (tester) async {
    final api = _OrdersApi();
    api.listResponse = (request) async {
      final material = request.url.queryParameters['material_id'];
      return _response({
        ...api.window(),
        if (material != null) ...{
          'material_id': material,
          'selected_material_id': material,
          'micron_counts': {'12': 1, '14': 1},
        },
        'materials': [{'material_id': 'cpp', 'material_name': 'CPP'}],
        'rows': [
          for (final i in [1, 2])
            {
              ...api.row(i),
              if (material != null) 'cutting': {
                'width_mm': 1200,
                'length_m': i == 1 ? 8000 : 10000,
                'microns': [i == 1 ? 12 : 14],
              },
            },
        ],
      });
    };
    await http.runWithClient(() async {
      await api.mount(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.text('CPP'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('app-primary-navigation-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Avtomatik bichish'));
      await tester.pumpAndSettle();
      expect(find.text('1/2 bichim · 12 µm'), findsOneWidget);
      expect(find.textContaining('4\u202f000\u00a0m'), findsOneWidget);
      await tester.tap(find.byTooltip('Keyingi bichim'));
      await tester.pumpAndSettle();
      expect(find.text('2/2 bichim · 14 µm'), findsOneWidget);
      expect(find.textContaining('5\u202f000\u00a0m'), findsOneWidget);
      await tester.tap(find.byTooltip('Bichim tafsilotlari'));
      await tester.pumpAndSettle();
      expect(find.text('14 µm · 1 ta buyurtma · 2 ta kadr'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Oldingi bichim'));
      await tester.pumpAndSettle();
      expect(find.text('1/2 bichim · 12 µm'), findsOneWidget);
      await api.close(tester);
    }, () => MockClient((request) async {
      if (request.url.path.endsWith('/apparatus-settings')) {
        return _response({'settings': {
          'mouth_width_min_m': 2.2, 'mouth_width_max_m': 2.5,
        }});
      }
      return api.respond(request);
    }));
  });

  testWidgets('manual cut keeps the tails of distinct orders separate',
      (tester) async {
    final api = _OrdersApi()..rowCount = 3;
    api.listResponse = (request) async {
      final material = request.url.queryParameters['material_id'];
      return _response({
        ...api.window(),
        if (material != null) ...{
          'material_id': material,
          'selected_material_id': material,
          'micron_counts': {'65': 3},
        },
        'materials': [{'material_id': 'cpp', 'material_name': 'CPP'}],
        'rows': [
          for (final i in [1, 2, 3])
            {
              ...api.row(i),
              'code': '0${188 + i}',
              if (material != null) 'cutting': {
                'width_mm': 775, 'length_m': 10000 - 2500 * i, 'microns': [65],
              },
            },
        ],
      });
    };
    await http.runWithClient(() async {
      await api.mount(tester);
      Future<void> tap(Finder target) async {
        await tester.ensureVisible(target);
        await tester.tap(target);
        await tester.pumpAndSettle();
      }
      await tap(find.text('CPP'));
      await tap(find.byKey(const ValueKey('app-primary-navigation-button')));
      await tap(find.text('Qo‘lda bichish').last);
      for (var i = 0; i < 3; i++) {
        await tap(find.text('Kadr').first);
      }
      expect(find.text('Variantlar'), findsNothing);
      expect(find.text('0190 · 1-kadr · 775 mm × 2\u202f500 m'), findsOneWidget);
      expect(find.text('0191 · 1-kadr · 775 mm × 5\u202f000 m'), findsOneWidget);
      Finder lane(int id) => find.byKey(ValueKey('cut-lane-zakaz-$id-0')).last;
      List<int> displayed() => [1, 2, 3]..sort((a, b) =>
          tester.getCenter(lane(a)).dx.compareTo(tester.getCenter(lane(b)).dx));
      Future<void> move(int id, int target) async {
        await tester.drag(lane(id), tester.getCenter(lane(target)) - tester.getCenter(lane(id)));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('cut-order-metres')), findsNothing);
      }
      await move(1, 3);
      expect(displayed(), [2, 3, 1]);
      final send = find.byKey(const ValueKey('preparation-cut-submit'));
      expect(find.text('Variant limitidan oshdi'), findsNothing);
      expect(tester.widget<FilledButton>(send).onPressed, isNotNull);
      await tap(find.byTooltip('Bichim tafsilotlari'));
      expect(displayed(), [2, 3, 1]);
      await move(1, 3);
      expect(displayed(), [2, 1, 3]);
      await tester.longPress(lane(1));
      await tester.pumpAndSettle();
      expect(tester.widget<TextFormField>(find.byKey(
          const ValueKey('cut-order-metres'))).initialValue, '7500');
      await tap(find.widgetWithText(OutlinedButton, 'Bekor qilish'));
      expect(find.textContaining('1-rulon · Buyurtmaga 5\u202f000 m · Astatka 0 m'),
          findsOneWidget);
      expect(find.textContaining('1-rulon · Buyurtmaga 2\u202f500 m · Astatka 2\u202f500 m'),
          findsOneWidget);
      expect(find.textContaining('2-rulon · Buyurtmaga 0 m · Astatka 2\u202f500 m'),
          findsNWidgets(2));
      expect(find.textContaining('Jami astatka'), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(displayed(), [2, 1, 3]);
      await tester.longPress(find.byKey(const ValueKey('cut-lane-zakaz-1-0')));
      await tester.pumpAndSettle();
      final field = find.byKey(const ValueKey('cut-order-metres'));
      expect(tester.widget<TextFormField>(field).initialValue, '7500');
      await tester.enterText(field, '5000');
      await tester.pumpAndSettle();
      await tap(find.text('Tasdiqlash'));
      expect(find.text('Variant limitidan oshdi'), findsNothing);
      expect(tester.widget<FilledButton>(send).onPressed, isNotNull);
      expect(find.text('0190 · 1-kadr · 775 mm × 2\u202f500 m'), findsNothing);
      expect(find.text('0191 · 1-kadr · 775 mm × 2\u202f500 m'), findsOneWidget);
      expect(displayed(), [2, 1, 3]);
      await api.close(tester);
    }, () => MockClient((request) async {
      if (request.url.path.endsWith('/apparatus-settings')) {
        return _response({'settings': {
          'mouth_width_min_m': 2.2, 'mouth_width_max_m': 2.53,
          'variant_limit_m': 0,
          'roll_limits': [{'micron': 65, 'max_metres': 5000}],
        }});
      }
      return api.respond(request);
    }));
  });

  testWidgets('variants produce in-range automatic and manual runs after approval',
      (tester) async {
    final api = _OrdersApi();
    api.listResponse = (request) async {
      final material = request.url.queryParameters['material_id'];
      return _response({
          ...api.window(),
          if (material != null) ...{
            'material_id': material,
            'selected_material_id': material,
            'micron_counts': {'12': 2},
          },
          'materials': [
            {'material_id': 'cpp', 'material_name': 'CPP'}
          ],
          'rows': [
            for (final i in [1, 2])
              {
                ...api.row(i),
                if (material != null) 'cutting': {
                  'width_mm': i == 1 ? 795 : 900,
                  'length_m': 7000,
                  'microns': [12],
                },
              },
          ],
      });
    };
    await http.runWithClient(() async {
      await api.mount(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.text('CPP'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('app-primary-navigation-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Avtomatik bichish'));
      await tester.pumpAndSettle();

      final regular = find.textContaining('3\u202f500\u00a0m');
      final review = find.text('Variantli bichimni ko‘rish');
      expect(regular, findsOneWidget);
      await tester.tap(review);
      await tester.pumpAndSettle();
      expect(find.text('Jami variant: 7\u202f000 m / 7\u202f000 m'), findsOneWidget);
      expect(find.textContaining('3\u202f500 m dan keyin astatka'), findsOneWidget);
      await tester.tap(find.text('Bekor qilish'));
      await tester.pumpAndSettle();
      expect(regular, findsOneWidget);

      await tester.tap(review);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tasdiqlash'));
      await tester.pumpAndSettle();
      expect(find.textContaining('7\u202f000\u00a0m'), findsOneWidget);
      await tester.tap(find.byTooltip('Bichim tafsilotlari'));
      await tester.pumpAndSettle();
      expect(find.text('Astatka · 7\u202f000 m'), findsNothing);
      expect(find.text('Astatka · 3\u202f500 m'), findsNWidgets(2));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Variantsiz rejaga qaytish'));
      await tester.pumpAndSettle();
      expect(regular, findsOneWidget);

      await tester.tap(find.byTooltip('Bichishni yopish'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('app-primary-navigation-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Qo‘lda bichish'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kadr').first);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('ORDER-1 kadrini oshirish'));
      await tester.pumpAndSettle();
      expect(find.text('Minimumga 610 mm kerak'), findsOneWidget);
      expect(find.byTooltip('Bichim tafsilotlari'), findsOneWidget);
      await tester.tap(find.text('Variantlar'));
      await tester.pumpAndSettle();
      expect(find.text('Jami variant: 3\u202f500 m / 7\u202f000 m'), findsOneWidget);
      await tester.tap(find.text('Tasdiqlash'));
      await tester.pumpAndSettle();
      expect(find.textContaining('3\u202f500\u00a0m'), findsOneWidget);
      expect(find.text('2\u202f385 mm'), findsOneWidget);
      expect(find.text('115 mm bo‘sh'), findsOneWidget);
      final send = find.byKey(const ValueKey('preparation-cut-submit'));
      expect(tester.widget<FilledButton>(send).onPressed, isNotNull);
      expect(find.text('Variant'), findsOneWidget);
      final sheet = find.byType(BottomSheet);
      Future<void> showDetails() async {
        await tester.tap(find.byTooltip('Bichim tafsilotlari'));
        await tester.pumpAndSettle();
        expect(sheet, findsOneWidget);
      }
      await showDetails();
      expect(find.text('12 µm · 1 ta buyurtma · 3 ta kadr'), findsOneWidget);
      expect(find.text('1 × 795 mm'), findsOneWidget);
      expect(find.textContaining('Astatka'), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Variantsiz rejaga qaytish'));
      await tester.pumpAndSettle();
      await showDetails();
      expect(find.text('Yetishmaydi'), findsOneWidget);
      expect(find.text('610 mm'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kadr').last);
      await tester.pumpAndSettle();
      expect(find.text('Variantlar'), findsNothing);
      await showDetails();
      final astatka = find.text('Astatka · 3\u202f500 m');
      expect(astatka, findsNWidgets(2));
      expect(find.text('1-kadr · 3\u202f500 m dan keyin'), findsOneWidget);
      expect(find.text('2-kadr · 3\u202f500 m dan keyin'), findsOneWidget);
      expect(find.text('12 µm · 2 ta buyurtma · 3 ta kadr'), findsOneWidget);
      expect(tester.getTopLeft(astatka.last).dy,
          lessThan(tester.getTopLeft(find.text('1 × 900 mm')).dy));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await api.close(tester);
    }, () => MockClient((request) async {
      if (request.url.path.endsWith('/apparatus-settings')) {
        return _response({
          'settings': {
            'mouth_width_min_m': 2.2,
            'mouth_width_max_m': 2.5,
            'variant_limit_m': 7000,
          },
        });
      }
      return api.respond(request);
    }));
  });

  testWidgets('cutting waits for a configured range and retries settings inline',
      (tester) async {
    final api = _OrdersApi();
    api.listResponse = (request) async {
      final material = request.url.queryParameters['material_id'];
      return _response({
        ...api.window(),
        'scope': 'retry|$material',
        'materials': [{'material_id': 'cpp', 'material_name': 'CPP'}],
        if (material != null) ...{
          'material_id': material,
          'selected_material_id': material,
        },
      });
    };
    var settingsReads = 0;
    await http.runWithClient(() async {
      await api.mount(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('app-primary-navigation-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Avtomatik bichish'));
      await tester.pumpAndSettle();
      expect(find.text('Bichish uchun xomashyo tabini tanlang.'), findsOneWidget);
      expect(settingsReads, 0);

      await tester.tap(find.text('CPP'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('app-primary-navigation-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Avtomatik bichish'));
      await tester.pumpAndSettle();
      expect(find.text('Apparat sozlamalarini yuklab bo‘lmadi.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Qayta urinish'));
      await tester.tap(find.text('Qayta urinish'));
      await tester.pumpAndSettle();
      expect(find.textContaining('eng kichik va eng katta enini kiriting'), findsOneWidget);
      expect(find.byTooltip('Bichim tafsilotlari'), findsNothing);
      expect(settingsReads, 2);
      await tester.tap(find.byTooltip('Bichishni yopish'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('app-primary-navigation-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Avtomatik bichish'));
      await tester.pumpAndSettle();
      expect(find.textContaining('ishchi rejimini yoqing'), findsOneWidget);
      await api.close(tester);
    }, () => MockClient((request) {
      if (!request.url.path.endsWith('/apparatus-settings')) return api.respond(request);
      settingsReads++;
      if (settingsReads == 3) {
        return Future.value(_response({'settings': {'worker_required': false}}));
      }
      return Future.value(settingsReads == 1
          ? _response({'error': 'offline'}, 503)
          : _response({'settings': {'mouth_width_mm': 2520, 'width_rules': []}}));
    }));
  });

  testWidgets('micron filter shows counts and resets when switching material',
      (tester) async {
    final api = _OrdersApi();
    api.listResponse = (request) async {
      final query = request.url.queryParameters;
      final material = query['material_id'];
      final micron = int.tryParse(query['micron'] ?? '');
      final search = query['search'] ?? '';
      final ids = switch ((material, micron, search)) {
        (null, null, '') => [1, 2, 3],
        ('cpp', null, '') => [1],
        ('cpp', null, 'master product 3') => <int>[],
        ('mcp', null, '') => [2, 3],
        ('mcp', 14, '') => [3],
        ('mcp', 14, 'master product 3') => [3],
        _ => throw StateError('Unexpected query: $query'),
      };
      return _response({
        ...api.window(search: search),
        'scope': 'master|$material|$micron|$search',
        if (material != null) ...{
          'material_id': material,
          'selected_material_id': material,
          'micron': micron,
          'micron_counts': material == 'cpp' ? {'30': 1} : {'12': 10, '14': 9},
        },
        'materials': [
          {'material_id': 'cpp', 'material_name': 'CPP'},
          {'material_id': 'mcp', 'material_name': 'MCP'},
        ],
        'rows': ids.map(api.row).toList(),
        'total': ids.length,
      });
    };
    final filter = find.byKey(const ValueKey('preparation-micron-filter'));
    await http.runWithClient(() async {
      await api.mount(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.text('MCP'));
      await tester.pumpAndSettle();
      await tester.tap(filter);
      await tester.pumpAndSettle();
      expect(find.text('12 µm (10)'), findsOneWidget);
      expect(find.text('14 µm (9)'), findsOneWidget);
      expect(find.text('30 µm (1)'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('preparation-micron-14')));
      await tester.pumpAndSettle();
      expect(api.listQueries.last['micron'], '14');
      expect(find.text('Master product 2'), findsNothing);
      expect(find.text('Master product 3'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('app-search-open')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText).first, 'master product 3');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(api.listQueries.last['micron'], '14');
      expect(api.listQueries.last['search'], 'master product 3');
      await tester.tap(find.text('CPP'));
      await tester.pumpAndSettle();
      expect(api.listQueries.last['material_id'], 'cpp');
      expect(api.listQueries.last, isNot(contains('micron')));
      await tester.tap(filter);
      await tester.pumpAndSettle();
      expect(find.text('30 µm (1)'), findsOneWidget);
      expect(find.text('14 µm (9)'), findsNothing);
      await api.close(tester);
    }, () => MockClient(api.respond));
  });

  testWidgets('master pagination and live refresh retain original positions',
      (tester) async {
    final api = _OrdersApi();
    api.listResponse = (request) async {
      final cursor = request.url.queryParameters['cursor'];
      expect(cursor, anyOf(isNull, 'master-page-2'));
      return _response({
        ...api.window(),
        'total': 3,
        'rows': [
          for (final id in cursor == null ? [1, 2] : [3]) api.row(id)
        ],
        'next_cursor': cursor == null ? 'master-page-2' : null,
      });
    };
    await http.runWithClient(() async {
      await api.mount(tester);
      await tester.pumpAndSettle();
      expect(api.listQueries, hasLength(1));
      expect(find.text('Master product 3'), findsNothing);
      await tester.tap(find.text('Yana yuklash'));
      await tester.pumpAndSettle();
      expect(api.listQueries, hasLength(2));
      expect(api.listQueries.last['cursor'], 'master-page-2');
      for (final id in [1, 2, 3]) {
        expect(find.text('Master product $id'), findsOneWidget);
        expect(find.text('${10 + id}'), findsOneWidget);
      }
      expect(find.text('Yana yuklash'), findsNothing);
      expect(api.detailReads, isEmpty);
      api.revision = 8;
      api.titlePrefix = 'Updated master product';
      api.events.add({'type': 'invalidate'});
      await tester.pumpAndSettle();
      expect(api.listQueries.map((query) => query['cursor']),
          [null, 'master-page-2', null, 'master-page-2']);
      for (final id in [1, 2, 3]) {
        expect(find.text('Updated master product $id'), findsOneWidget);
        expect(find.text('${10 + id}'), findsOneWidget);
      }
      expect(find.text('Master product 3'), findsNothing);
      expect(api.detailReads, isEmpty);
      await api.close(tester);
    }, () => MockClient(api.respond));
  });

  testWidgets('master stale pagination cursor resets to a fresh first page',
      (tester) async {
    final api = _OrdersApi();
    var changed = false;
    api.listResponse = (request) async {
      if (request.url.queryParameters['cursor'] != null) {
        changed = true;
        api.revision = 8;
        api.titlePrefix = 'Updated master product';
        return _response({'code': 'order_page_changed'}, 409);
      }
      return _response({
        ...api.window(),
        'total': changed ? 1 : 3,
        'rows': [
          for (final id in changed ? [3] : [1, 2]) api.row(id)
        ],
        'next_cursor': changed ? null : 'stale-master-cursor',
      });
    };
    await http.runWithClient(() async {
      await api.mount(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Yana yuklash'));
      await tester.pumpAndSettle();
      expect(api.listQueries.map((query) => query['cursor']),
          [null, 'stale-master-cursor', null]);
      expect(find.text('Updated master product 3'), findsOneWidget);
      expect(find.text('Master product 1'), findsNothing);
      expect(find.text('Master product 2'), findsNothing);
      expect(find.text('13'), findsOneWidget);
      expect(find.byType(AppRetryState), findsNothing);
      expect(api.detailReads, isEmpty);
      await api.close(tester);
    }, () => MockClient(api.respond));
  });

  testWidgets('master lightweight live invalidation reloads only list labels',
      (tester) async {
    final api = _OrdersApi();
    await http.runWithClient(() async {
      await api.mount(tester);
      await tester.pumpAndSettle();
      expect(api.events.hasListener, isTrue);
      api.revision = 8;
      api.titlePrefix = 'Updated master product';
      api.events.add({'type': 'invalidate'});
      await tester.pumpAndSettle();
      expect(api.listQueries, hasLength(2));
      expect(find.text('Updated master product 1'), findsOneWidget);
      expect(find.text('Master product 1'), findsNothing);
      expect(api.detailReads, isEmpty);
      expect(
          api.requests.every((request) =>
              request.url.path == _ordersPath ||
              request.url.path.contains('order-image')),
          isTrue);
      await api.close(tester);
    }, () => MockClient(api.respond));
  });

  testWidgets('master permission rejection withdraws previously visible rows',
      (tester) async {
    final api = _OrdersApi();
    await http.runWithClient(() async {
      await api.mount(tester);
      await tester.pumpAndSettle();
      expect(find.text('Master product 1'), findsOneWidget);
      api.listResponse = (_) async => _response(
          {'code': 'forbidden', 'message': 'Master access revoked'}, 403);
      api.events.add({'type': 'invalidate'});
      await tester.pumpAndSettle();
      expect(api.listQueries, hasLength(2));
      expect(find.text('Master product 1'), findsNothing);
      expect(find.text('Master product 2'), findsNothing);
      expect(find.byType(AppRetryState), findsOneWidget);
      expect(api.events.hasListener, isFalse);
      expect(api.detailReads, isEmpty);
      await api.close(tester);
    }, () => MockClient(api.respond));
  });
}
