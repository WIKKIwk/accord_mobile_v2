import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:accord_mobile_v2/src/app/app_router.dart';
import 'package:accord_mobile_v2/src/core/api/mobile_api.dart';
import 'package:accord_mobile_v2/src/core/network/server_endpoint_store.dart';
import 'package:accord_mobile_v2/src/core/realtime/sequence_delta.dart';
import 'package:accord_mobile_v2/src/core/realtime/worker_live_connection.dart';
import 'package:accord_mobile_v2/src/core/localization/app_localizations.dart';
import 'package:accord_mobile_v2/src/core/session/state/app_session.dart';
import 'package:accord_mobile_v2/src/core/test_mode/test_mode_controller.dart';
import 'package:accord_mobile_v2/src/core/widgets/lists/m3_sequence_list.dart';
import 'package:accord_mobile_v2/src/core/widgets/transfer/work_map_transfer_page.dart';
import 'package:accord_mobile_v2/src/features/preparation/models/preparation_cutting_work.dart';
import 'package:accord_mobile_v2/src/features/preparation/presentation/preparation_work_map_screen.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:accord_mobile_v2/src/features/raw_material_split/models/raw_material_split_models.dart';
import 'package:accord_mobile_v2/src/features/production/presentation/widgets/sequence_apparatus_filter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/live_ticket_server.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('action only reconciles if the expected delta is missing',
      (tester) async {
    final action = WorkerActionReconcile();
    var confirmed = false;
    var reads = 0;
    void expectChange() =>
        action.expect(confirmed: () => confirmed, reload: () => reads++);
    expectChange();
    await tester.pump(const Duration(milliseconds: 1900));
    expect(reads, 0);
    confirmed = true;
    await tester.pump(const Duration(milliseconds: 100));
    expect(reads, 0);
    confirmed = false;
    expectChange();
    await tester.pump(const Duration(seconds: 2));
    expect(reads, 1);
    expectChange();
    action.cancel();
    await tester.pump(const Duration(seconds: 3));
    expect(reads, 1);
  });

  test('preparation worker resumes the scoped worker queue and rejects gaps',
      () async {
    HttpOverrides.global = null;
    SharedPreferences.setMockInitialValues({});
    await TestModeController.instance.setEnabled(false);
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final endpoint = ServerEndpointStore.instance;
    final session = AppSession.instance;
    await endpoint.setBaseUrl('http://127.0.0.1:${server.port}');
    session.token = 'worker-test';
    session.profile = const SessionProfile(
        role: UserRole.tayyorlovIshchisi,
        ref: 'worker',
        displayName: 'Worker',
        legalName: '',
        phone: '',
        avatarUrl: '');
    addTearDown(() async {
      await server.close(force: true);
      await endpoint.clearOverride();
      session.token = null;
      session.profile = null;
    });
    final window = workerWindowQuery(5, 'PE');
    const cursor = {'epoch': 'boot', 'scope': 'team'};
    const frame = {...cursor, 'protocol': 'state_delta_v2', 'rev': 8};
    final baseline = CuttingWorkerSnapshot.fromJson({
      ...cursor,
      'rev': 7,
      'queue': [_roll(1, 'pending'), _roll(2, 'pending')],
      'history': [],
      'warehouses': [],
    });
    liveUpgrades(server, '/v1/mobile/preparation/cutting/live', session.token!)
        .listen((request) async {
      expect(request.uri.queryParameters, containsPair('queue_limit', '5'));
      expect(request.uri.queryParameters, containsPair('queue_search', 'PE'));
      expect(request.uri.queryParameters, containsPair('rev', '7'));
      final socket = await WebSocketTransformer.upgrade(request);
      addTearDown(() => unawaited(socket.close()));
      socket.listen((_) {});
      socket.add(jsonEncode({
        ...frame,
        'type': 'state_delta',
        'base_rev': 7,
        'patch': {
          'queue': {
            'remove': [],
            'upsert': {
              '1': {..._roll(1, 'in_progress'), 'revision': 1}
            }
          }
        }
      }));
      socket.add(
          jsonEncode({...frame, 'type': 'state_ready', 'recovered': true}));
      socket.add(jsonEncode({
        ...frame,
        'type': 'state_delta',
        'base_rev': 9,
        'rev': 10,
        'patch': {}
      }));
    });
    final stream =
        StreamIterator(MobileApi.instance.cuttingWorkerLive(baseline, window));
    addTearDown(stream.cancel);
    expect(await stream.moveNext(), isTrue);
    final updated = stream.current;
    expect(updated.jobs.first.status, 'in_progress');
    expect(updated.jobs.last, same(baseline.jobs.last));
    expect(CuttingWorkerSnapshot.fromJson(updated.toCache()).revision, 8);
    expect(await stream.moveNext(), isTrue);
    expect(stream.current, same(updated));
    await expectLater(stream.moveNext(), throwsA(isA<RawSplitResync>()));
  });

  test('cutting socket applies the shared Admin sequence edit and row deltas',
      () async {
    HttpOverrides.global = null;
    SharedPreferences.setMockInitialValues({'test_mode_enabled': false});
    await TestModeController.instance.setEnabled(false);
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final endpoint = ServerEndpointStore.instance;
    final session = AppSession.instance;
    await endpoint.setBaseUrl('http://127.0.0.1:${server.port}');
    session.token = 'cutting-live-test';
    addTearDown(() async {
      await server.close(force: true);
      await endpoint.clearOverride();
      session.token = null;
    });
    liveUpgrades(server, '/v1/mobile/preparation/cutting/live', session.token!)
        .listen((request) async {
      final socket = await WebSocketTransformer.upgrade(request);
      addTearDown(() => unawaited(socket.close()));
      socket.listen((_) {});
      for (final frame in [
        {
          'type': 'snapshot',
          'revision': 1,
          'sequence_version': 'one',
          'jobs': [_roll(1, 'paused'), _roll(2, 'pending')],
        },
        {
          'type': 'delta',
          'base_revision': 1,
          'revision': 2,
          'sequence_version': 'two',
          'jobs': [],
          'sequence_edit': {
            'base_len': 2,
            'base_hash': sequenceFingerprint(['1', '2']),
            'len': 2,
            'hash': sequenceFingerprint(['2', '1']),
            'ops': [
              [0, 1, 1],
              [0, 0, 1]
            ],
          },
        },
        {
          'type': 'delta',
          'base_revision': 2,
          'revision': 3,
          'sequence_version': 'three',
          'jobs': [
            {..._roll(1, 'paused'), 'control_state': 'frozen', 'revision': 1}
          ],
        },
      ]) {
        socket.add(jsonEncode(frame));
      }
    });
    final updates = await MobileApi.instance
        .preparationCuttingLive()
        .take(3)
        .toList()
        .timeout(const Duration(seconds: 5));
    expect(updates[0].jobs.map((job) => job.id), [1, 2]);
    expect(updates[1].jobs.map((job) => job.id), [2, 1]);
    expect(updates[1].jobs.first, same(updates[0].jobs.last));
    expect(updates[2].jobs.map((job) => job.id), [2, 1]);
    expect(updates[2].jobs.last.controlState, 'frozen');
    expect(updates[2].version, 'three');
  });

  testWidgets(
      'master drags one rezka queue and receives the order delta without a second read',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(480, 980));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({});
    await TestModeController.instance.setEnabled(false);
    final session = AppSession.instance
      ..token = 'master-token'
      ..profile = const SessionProfile(
        role: UserRole.tayyorlovMasteri,
        ref: 'master',
        displayName: 'Master',
        legalName: 'Master',
        phone: '',
        avatarUrl: '',
        capabilities: ['preparation.access'],
      );
    addTearDown(() {
      session.token = null;
      session.profile = null;
    });
    final mainLive = StreamController<PreparationWorkMap>();
    addTearDown(mainLive.close);
    final socket = StreamController<RawSplitSnapshot>.broadcast();
    addTearDown(socket.close);
    late RawSplitSnapshot baseline;
    final plans = <Map>[];
    final reads = <String>[];
    final moves = <Map>[];
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(
        locale: const Locale('uz'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: PreparationWorkMapScreen(
          liveSource: () => mainLive.stream,
          rezkaLiveSource: (snapshot) {
            baseline = snapshot;
            return socket.stream;
          },
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.byType(SequenceApparatusFilter), findsOneWidget);
      Future<void> select(String id) async {
        await tester.tap(find.byType(FilterChip).first);
        await tester.pumpAndSettle();
        expect(find.text('Rezka 3'), findsNothing);
        await tester.tap(find.text(id == 'metal' ? 'Metalayzer' : 'Rezka $id').last);
        await tester.pumpAndSettle();
      }

      await select('2');
      await tester.tap(find.textContaining('QR-busy'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Qoldiq rulon'), findsOneWidget);
      await tester.tap(find.text('Kichik Rezka'));
      await tester.pumpAndSettle();
      expect(find.text('Apparatni tanlash'), findsNothing);
      expect(plans.last['mode'], 'small');
      expect(plans.last['paused_stock_id'], 'busy');
      expect(plans.last['revisions'], {'busy':'1'});
      expect(plans.last.containsKey('apparatus_id'), isFalse);
      final handles = find.byType(M3SequenceDragHandle);
      expect(handles, findsNWidgets(2));
      final target = tester.getCenter(handles.first);
      final drag = await tester.startGesture(tester.getCenter(handles.last));
      await drag.moveBy(const Offset(0, -20));
      await tester.pump();
      await drag.moveTo(target + const Offset(0, 10));
      await tester.pump(const Duration(milliseconds: 200));
      await drag.up();
      await tester.pumpAndSettle();
      expect(moves.single['apparatus_id'], '2');
      expect(moves.single['stock_id'], 'b');
      expect(moves.single['before_id'], 'a');
      expect(moves.single['expected_version'],
          'cafc493e22788c338d344f1062e0e8c1aa904c9b226ebfd36c164a13c7ecedc1');
      socket.add(baseline.applyLiveEvent({
        'type': 'state_delta',
        'protocol': 'state_delta_v2',
        'scope': '2',
        'epoch': 'e',
        'base_rev': 1,
        'rev': 2,
        'patch': {
          'sequences': {
            'remove': [],
            'upsert': {
              'queue': ['busy', 'b', 'a']
            }
          }
        }
      }));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 3));
      Finder row(String id) => find.byKey(ValueKey('rezka-sequence-$id'));
      expect(tester.getTopLeft(row('b')).dy,
          lessThan(tester.getTopLeft(row('a')).dy));
      expect(reads, ['2']);
      await select('1');
      expect(reads, ['2', '1']);
      expect(tester.getTopLeft(row('a')).dy,
          lessThan(tester.getTopLeft(row('b')).dy));
      await select('metal');
      expect(reads.last, 'metal');
      expect(handles, findsNWidgets(2));
      await tester.pumpWidget(const SizedBox.shrink());
    },
        () => MockClient((request) async {
              if (request.url.path.endsWith('/apparatus-settings')) {
                return _json({
                  'settings': {
                    'rezka_apparatus_enabled': true,
                    'metalayzer_machines': [
                      {'apparatus_id': 'metal', 'stage': 'metalayzer',
                       'name': 'Metalayzer', 'active': true},
                    ],
                    'rezka_machines': [
                      for (final id in ['1', '2', '3'])
                        {
                          'apparatus_id': id,
                          'stage': 'small',
                          'name': 'Rezka $id',
                          'max_width_mm': 1400,
                          'active': id != '3',
                          'diameter_enabled': false
                        },
                    ]
                  }
                });
              }
              if (request.url.path.endsWith('/rezka-plan')) {
                final data = jsonDecode(request.body) as Map;
                plans.add(data);
                return _json(data.containsKey('mode') ? {'ok':true} : {
                  'paused':true, 'options':['small'], 'mode':'auto',
                  'revisions':{'busy':'1'},
                  'machines':[{'apparatus_id':'2','name':'Rezka 2','modes':['small']}],
                });
              }
              if (request.url.path.endsWith('/rezka-sequence')) {
                if (request.method == 'POST') {
                  moves.add(jsonDecode(request.body) as Map);
                  return _json({'ok': true});
                }
                final id = request.url.queryParameters['apparatus_id']!;
                reads.add(id);
                if (id == 'metal') {
                  return _json({
                    'apparatus_id': id, 'apparatus': 'metalayzer', 'scope': id,
                    'epoch': 'e', 'rev': 1, 'warehouses': ['W'], 'history': [],
                    'queue': [
                      for (final stock in ['m1', 'm2'])
                        {'stock_id': stock, 'barcode': stock, 'warehouse': 'W',
                         'qty': 5, 'uom': 'kg', 'item_code': 'PE', 'item_name': 'PE',
                         'is_metalayzer': false},
                    ],
                  });
                }
                return _json({
                  'apparatus_id': id,
                  'apparatus': 'small',
                  'scope': id,
                  'epoch': 'e',
                  'rev': 1,
                  'warehouses': ['W'],
                  'history': [],
                  'queue': [
                    for (final stock in ['busy', 'a', 'b'])
                      {
                        'stock_id': stock,
                        'barcode': 'QR-$stock',
                        'warehouse': 'W',
                        'revision': '1',
                        'item_code': 'PE',
                        'item_name': 'PE',
                        'kg': '5',
                        'width_mm': '1200',
                        'micron': '60',
                        if (stock == 'busy') ...{
                          'started_at': '2026-12-15T01:00:00Z',
                          'paused': true
                        },
                      }
                  ]
                });
              }
              return _json({'jobs': [], 'sequence_version': 'v'});
            }));
  });

  testWidgets(
      'master keeps the active roll fixed and saves the new pending order',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(480, 980));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    SharedPreferences.setMockInitialValues({});
    await TestModeController.instance.setEnabled(false);
    final session = AppSession.instance
      ..token = 'master-token'
      ..profile = const SessionProfile(
        role: UserRole.tayyorlovMasteri,
        ref: 'master',
        displayName: 'Master',
        legalName: 'Master',
        phone: '',
        avatarUrl: '',
        capabilities: ['preparation.access'],
      );
    addTearDown(() {
      session.token = null;
      session.profile = null;
    });
    expect(AppRouter.canOpenRoute(AppRoutes.preparationWorkMap), isTrue);

    final active = _roll(1, 'in_progress');
    final first = _roll(2, 'pending');
    final second = _roll(3, 'pending');
    final legacy = _roll(4, 'pending', hasFormula: false);
    final closed = _roll(5, 'completed');
    var queue = [active, first, second, legacy];
    var version = 'initial';
    final writes = <Map<String, dynamic>>[];
    final controls = <Map<String, dynamic>>[];
    final historyReads = <String?>[];
    final navigator = GlobalKey<NavigatorState>();
    final live = StreamController<PreparationWorkMap>();
    addTearDown(live.close);

    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(
        navigatorKey: navigator,
        locale: const Locale('uz'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        onGenerateRoute: (settings) =>
            settings.name == AppRoutes.preparationWorkMap
                ? MaterialPageRoute<void>(
                    builder: (_) =>
                        PreparationWorkMapScreen(liveSource: () => live.stream))
                : AppRouter.onGenerateRoute(settings),
        home: const SizedBox.shrink(),
      ));
      navigator.currentState!.pushNamed(AppRoutes.preparationWorkMap);
      await tester.pumpAndSettle();
      Finder rollRow(int id) => find.byKey(ValueKey('master-cutting-roll-$id'));
      expect(find.byType(PreparationWorkMapScreen), findsOneWidget);
      expect(rollRow(1), findsOneWidget);
      expect(find.text('Rulon #1'), findsNothing);
      expect(find.text('Navbatda'), findsNothing);
      expect(find.text('Ishda'), findsOneWidget);
      expect(find.text('Formula kerak'), findsOneWidget);
      expect(find.text('PE · 60 µm · 2\u202f100 mm'), findsWidgets);
      expect(find.byType(M3SequenceDragHandle), findsNWidgets(2));

      final handles = find.byType(M3SequenceDragHandle);
      final firstPosition = tester.getCenter(handles.first);
      final gesture = await tester.startGesture(tester.getCenter(handles.last));
      await gesture.moveBy(const Offset(0, -20));
      await tester.pump();
      await gesture.moveTo(firstPosition + const Offset(0, 10));
      await tester.pump(const Duration(milliseconds: 200));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(writes, [
        {'job_id': 3, 'before_id': 2, 'sequence_version': 'initial'},
      ]);
      expect(tester.getTopLeft(rollRow(1)).dy,
          lessThan(tester.getTopLeft(rollRow(3)).dy));
      expect(tester.getTopLeft(rollRow(3)).dy,
          lessThan(tester.getTopLeft(rollRow(2)).dy));

      await tester.tap(rollRow(3));
      await tester.pumpAndSettle();
      expect(find.text('Buyurtmalar'), findsOneWidget);
      expect(find.textContaining('Vitamin qadoq'), findsOneWidget);
      expect(find.text('Boshlash'), findsNothing);
      Navigator.of(tester.element(find.text('Buyurtmalar'))).pop();
      await tester.pumpAndSettle();

      expect(find.text('Tekshiruv').hitTestable(), findsOneWidget);
      await tester.tap(find.descendant(
          of: rollRow(3), matching: find.byTooltip('Rulon amallari')));
      await tester.pumpAndSettle();
      expect(find.text('Kadrlarni tahrirlash'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.longPress(rollRow(3));
      await tester.pumpAndSettle();
      expect(find.text('Seriyoni o‘zgartirish'), findsOneWidget);
      expect(find.text('Kadrlarni tahrirlash'), findsOneWidget);
      expect(find.text('Flexo lakni tahrirlash'), findsNothing);
      await tester.tap(find.text('Rulonni muzlatish'));
      await tester.pumpAndSettle();
      expect(controls, [
        {'revision': 0, 'action': 'freeze'}
      ]);
      expect(find.text('Muzlatilgan'), findsOneWidget);

      final paused = _roll(1, 'paused')..['roll_detached'] = true;
      queue = [paused, first, legacy];
      version = 'paused';
      live.add((
        jobs: queue.map(PreparationCuttingJob.fromJson).toList(),
        version: version,
      ));
      await tester.pumpAndSettle();
      expect(find.text('Rulon yechilgan'), findsOneWidget);
      expect(find.byType(M3SequenceDragHandle), findsNWidgets(2));
      tester
          .widget<ReorderableListView>(find.byType(ReorderableListView))
          .onReorderItem!(0, 1);
      await tester.pumpAndSettle();
      expect(writes.last,
          {'job_id': 1, 'before_id': null, 'sequence_version': 'paused'});
      expect(tester.getTopLeft(rollRow(2)).dy,
          lessThan(tester.getTopLeft(rollRow(1)).dy));

      final tabs = find.byType(TabBar);
      tester.widget<TabBar>(tabs).controller!.animateTo(2);
      await tester.pumpAndSettle();
      expect(find.byWidgetPredicate((widget) => widget is WorkMapTransferPage),
          findsOneWidget);
      expect(find.byKey(const ValueKey('preparation-roll-move-source-2')),
          findsOneWidget);
      expect(find.byKey(const ValueKey('preparation-roll-move-source-1')),
          findsNothing);
      expect(find.text('Navbat oxiriga'), findsNothing);
      expect(find.byWidgetPredicate((widget) => widget is LongPressDraggable),
          findsNothing);
      expect(find.text('Apparat tanlash'), findsOneWidget);
      await tester
          .tap(find.byKey(const ValueKey('move-boundary-apparatus-picker')));
      await tester.pumpAndSettle();
      final emptyMessage = find.text('Ko‘chirish uchun boshqa apparat yo‘q');
      expect(emptyMessage, findsOneWidget);
      expect(writes, hasLength(2));
      Navigator.of(tester.element(emptyMessage)).pop();
      await tester.pumpAndSettle();

      tester.widget<TabBar>(tabs).controller!.animateTo(3);
      await tester.pumpAndSettle();
      expect(historyReads, [null]);
      expect(rollRow(5), findsOneWidget);
      expect(find.text('Rulon #5'), findsNothing);
      await tester.tap(rollRow(5));
      await tester.pumpAndSettle();
      expect(find.text('Amalda ishlab chiqarilgan rulonlar'), findsOneWidget);
      expect(find.text('Jami astatka: 50 m'), findsOneWidget);
      navigator.currentState!.pop();
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();
      expect(find.byType(PreparationWorkMapScreen), findsNothing);
      expect(navigator.currentState!.canPop(), isFalse);
      await tester.pumpWidget(const SizedBox.shrink());
    },
        () => MockClient((request) async {
              expectSync(
                  request.headers['Authorization'], 'Bearer master-token');
              switch ((request.method, request.url.path)) {
                case ('GET', '/v1/mobile/preparation/cutting/work-map'):
                  return _json({'jobs': queue, 'sequence_version': version});
                case (
                    'POST',
                    '/v1/mobile/preparation/cutting/work-map/sequence'
                  ):
                  writes.add(jsonDecode(request.body) as Map<String, dynamic>);
                  queue = version == 'paused'
                      ? [first, queue.first, legacy]
                      : [active, second, first, legacy];
                  version = 'next';
                  return _json({'jobs': queue, 'sequence_version': version});
                case (
                    'POST',
                    '/v1/mobile/preparation/cutting/work-map/3/control'
                  ):
                  controls
                      .add(jsonDecode(request.body) as Map<String, dynamic>);
                  final frozen = {
                    ...second,
                    'control_state': 'frozen',
                    'revision': 1
                  };
                  queue = [active, first, frozen, legacy];
                  version = 'frozen';
                  return _json({'job': frozen});
                case (
                    'GET',
                    '/v1/mobile/preparation/cutting/work-map/completed'
                  ):
                  historyReads.add(request.url.queryParameters['q']);
                  return _json({
                    'jobs': [closed],
                    'next_before_id': null
                  });
                default:
                  return http.Response('{}', 404);
              }
            }));
  });
}

http.Response _json(Object value) => http.Response(
      jsonEncode(value),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

Map<String, dynamic> _roll(int id, String status, {bool hasFormula = true}) => {
      'id': id,
      'revision': 0,
      'status': status,
      'submitted_at': 1700000000,
      'reported_remainder_m': 0,
      'plan': {
        'material_name': 'PE',
        'micron': 60,
        'width_mm': 2100,
        'parent_metres': 5000,
        'extra_width_mm': 0,
        if (hasFormula)
          'preparation_formula': {
            'variant_name': 'Asosiy',
            'variant_code': 'C-1',
            'formulas': [],
          },
        'variants': [],
        'orders': [
          {
            'order_id': 'order-55',
            'code': '055',
            'title': 'Vitamin qadoq',
            'lanes': 2,
            'width_mm': 1050,
            'metres': 10000,
          },
        ],
      },
      if (status == 'completed')
        'completion': {
          'remainder_m': 50,
          'note': '',
          'rolls': [
            {'order_id': 'order-55', 'metres': 4950},
          ],
        },
    };
