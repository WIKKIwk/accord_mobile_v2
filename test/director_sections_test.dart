import 'dart:convert';
import 'package:accord_mobile_v2/src/app/access/route_access.dart';
import 'package:accord_mobile_v2/src/app/access/role_routes.dart';
import 'package:accord_mobile_v2/src/app/app_router.dart';
import 'package:accord_mobile_v2/src/features/preparation/presentation/preparation_screen.dart';
import 'package:accord_mobile_v2/src/core/widgets/cards/home_shortcut_card.dart';
import 'package:accord_mobile_v2/src/core/api/mobile_api.dart';
import 'package:accord_mobile_v2/src/core/session/session.dart';
import 'package:accord_mobile_v2/src/core/session/session_read_scope.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:accord_mobile_v2/src/features/management/presentation/director_menu.dart';
import 'package:accord_mobile_v2/src/features/preparation/presentation/preparation_apparatus_workers_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/localized_test_app.dart';

void login({bool master = false}) {
  AppSession.instance.token = 'test';
  AppSession.instance.profile = SessionProfile.fromJson({
    'role': master ? 'tayyorlov_masteri' : 'director',
    'ref': master ? 'm' : 'd',
    'capabilities': [master ? 'preparation.access' : 'director.access'],
  });
}

http.Response ok(Object data) =>
    http.Response.bytes(utf8.encode(jsonEncode(data)), 200,
        headers: {'content-type': 'application/json; charset=utf-8'});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    login();
  });
  tearDown(() {
    AppSession.instance.token = null;
    AppSession.instance.profile = null;
  });

  testWidgets(
      'Director creates a custom section, assigns a master, locks settings and configures the correct master',
      (t) async {
    Map<String, dynamic>? section;
    final patches = <Map<String, dynamic>>[];
    final requests = <Uri>[];
    Future<void> tap(String title) async {
      final target = find.text(title).first;
      if (find.text(title).evaluate().isEmpty) {
        await t.scrollUntilVisible(find.text(title), 250,
            scrollable: find
                .descendant(
                    of: find.byType(ListView),
                    matching: find.byType(Scrollable))
                .first);
      }
      await t.ensureVisible(target);
      await t.pumpAndSettle();
      await t.tap(target);
      await t.pumpAndSettle();
    }

    await http.runWithClient(() async {
      await t.pumpWidget(const LocalizedTestApp(home: DirectorHomeScreen()));
      await tap('Ishlab chiqarish');
      await tap('Bo‘lim yaratish');
      await t.enterText(find.byType(TextField).first, 'Yangi liniya');
      await tap('Masterlar');
      await tap('Anvar');
      await t.tap(find.byTooltip('Tanlovni saqlash'));
      await t.pumpAndSettle();
      expect(find.text('Anvar'), findsOneWidget);
      await tap('Xomashyolar');
      await tap('Maxsus material');
      final confirm = find.byTooltip('Tanlovni saqlash');
      final close = find.byIcon(Icons.close_rounded);
      expect(t.getCenter(confirm).dx, lessThan(t.getCenter(close).dx));
      await t.enterText(find.byType(EditableText).last, 'cpp');
      await t.pump(const Duration(milliseconds: 250));
      await t.pumpAndSettle();
      await tap('CPP');
      expect(find.text('Xomashyolar (2)'), findsOneWidget);
      await t.tap(confirm);
      await t.pumpAndSettle();
      expect(find.textContaining('Maxsus material, CPP'), findsOneWidget);
      expect(section, isNull);
      await tap('Xomashyolar');
      expect(
          t
              .widgetList<Checkbox>(find.byType(Checkbox))
              .where((c) => c.value == true),
          hasLength(2));
      await t.tap(find.text('CPP').last);
      await t.pumpAndSettle();
      expect(find.text('Xomashyolar (1)'), findsOneWidget);
      await t.tap(close);
      await t.pumpAndSettle();
      expect(find.textContaining('Maxsus material, CPP'), findsOneWidget);
      expect(find.byType(InputChip), findsNothing);
      await tap('Masterlar');
      await t.tap(find.text('Anvar').last);
      await t.tap(find.byTooltip('Tanlovni saqlash'));
      await t.pumpAndSettle();
      expect(find.text('Tanlanmagan'), findsOneWidget);
      await tap('Masterlar');
      await tap('Anvar');
      await t.tap(find.byTooltip('Tanlovni saqlash'));
      await t.pumpAndSettle();
      await tap('Sozlamalarni qulflash');
      await tap('Saqlash');
      expect(section?['masters'], ['m']);
      expect(section?['locked'], true);
      expect(
          section?['materials'], {'plastic': 'Maxsus material', 'cpp': 'CPP'});
      await tap('Yangi liniya');
      expect(find.byType(HomeShortcutCard), findsNWidgets(8));
      for (final label in [
        'Buyurtmalar va bichim',
        'Ishlab chiqarish navbati',
        'Ishlab chiqarish jurnali',
        'Ombor qoldiqlari',
        'Ombor harakatlari',
        'Paddonlar',
        'Xomashyo katalogi',
        'Formulalar'
      ]) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.text('Opening WIP'), findsNothing);
      expect(t.getSize(find.widgetWithText(
          HomeShortcutCard, 'Ombor qoldiqlari')).height, 60.0);
      expect(find.text('Anvar'), findsNothing);
      await t.tap(find.byTooltip('Bo‘lim sozlamalari'));
      await t.pumpAndSettle();
      await tap('Qo‘shimcha sozlamalar');
      await tap('CPP apparati mavjud');
      expect(patches, [
        {'cpp_apparatus_enabled': true}
      ]);
      expect(requests.length, 2);
      for (final uri in requests) {
        expect(uri.queryParameters, {'master_ref': 'm', 'section_id': 's'});
      }
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      await tap('Arxivlash');
      await t.tap(find.text('Arxivlash').last);
      await t.pumpAndSettle();
      expect(section?['archived'], true);
      expect(find.text('Yangi liniya'), findsNothing);
      await tap('Arxiv');
      await tap('Yangi liniya');
      await tap('Tiklash');
      expect(section?['archived'], false);
    },
        () => MockClient((req) async {
              if (req.url.path.endsWith('/director/qadoq')) {
                return ok({'ref': 'd', 'capabilities': ['brigader.access']});
              }
              if (req.url.path.endsWith('/director/sections')) {
                if (req.method == 'POST') {
                  final body = jsonDecode(req.body) as Map<String, dynamic>;
                  expect(
                      body['materials'], unorderedEquals(['plastic', 'cpp']));
                  if (section != null) {
                    expect(body['revision'], section!['revision']);
                  }
                  section = {
                    ...body,
                    'materials': {'plastic': 'Maxsus material', 'cpp': 'CPP'},
                    'revision': (section?['revision'] ?? 0) + 1,
                    'id': 's'
                  };
                  return ok({'saved': true, 'section': section});
                }
                return ok({
                  'items': [if (section != null) section],
                  'masters': [
                    {'id': 'm', 'name': 'Anvar'}
                  ],
                  'materials': {'plastic': 'Maxsus material', 'cpp': 'CPP'}
                });
              }
              if (req.url.path.endsWith('/apparatus-settings')) {
                requests.add(req.url);
                if (req.method == 'PATCH') {
                  patches.add(jsonDecode(req.body));
                  return ok({'ok': true});
                }
                return ok({'settings': {}});
              }
              if (req.url.path.endsWith('/people/staff')) {
                return ok({
                  'items': [
                    {'role': 'tayyorlov_masteri', 'name': 'Anvar', 'id': 'm'}
                  ]
                });
              }
              return ok({'items': []});
            }));
  });

  testWidgets('Unassigned section cannot operate on an arbitrary master',
      (t) async {
    await http.runWithClient(() async {
      await t.pumpWidget(const LocalizedTestApp(home: DirectorHomeScreen()));
      await t.tap(find.text('Ishlab chiqarish'));
      await t.pumpAndSettle();
      await t.tap(find.text('CPP'));
      await t.pumpAndSettle();
      expect(find.byType(HomeShortcutCard), findsNWidgets(8));
      await t.tap(find.text('Ishlab chiqarish navbati'));
      await t.pumpAndSettle();
      expect(find.text('Bo‘limga master biriktirilmagan'), findsOneWidget);
      expect(AppSession.instance.preparationWorkspace, isNull);
    }, () => MockClient((req) async {
      if (req.url.path.endsWith('/director/qadoq')) {
        return ok({'ref': 'd', 'capabilities': ['brigader.access']});
      }
      expect(req.url.path, '/v1/mobile/director/sections');
      return ok({
        'items': [
          {'id': 's', 'name': 'CPP', 'archived': false, 'masters': []}
        ],
        'masters': [
          {'id': 'm', 'name': 'Anvar'}
        ],
        'materials': {},
      });
    }));
  });

  test('Director reads orders and confirms cutting only in the active section',
      () async {
    final api = MobileApi.instance;
    final session = AppSession.instance;
    final workspace = PreparationWorkspace(
        's',
        SessionProfile.fromJson({
          'role': 'tayyorlov_masteri',
          'ref': 'm',
          'capabilities': ['preparation.access'],
        }));
    const order = PreparationOrderListRow(
      id: 'zakaz-1',
      code: '1',
      orderNumber: '1',
      title: 'CPP',
      customerName: 'Customer',
      imageId: '',
      position: 1,
      cutKey: 'cut-1',
    );
    const page = PreparationOrderListWindow(
      scope: 'preparation-all',
      epoch: 'server',
      revision: 1,
      version: 'v1',
      rows: [order],
      total: 1,
    );
    final calls = <String>[];
    await http.runWithClient(() async {
      session.enterPreparation(workspace);
      try {
        final row = (await api.preparationOrders(phase: 'free')).rows.single;
        expect(row.id, order.id);
        await api.markPreparationOrdersCut({row.id: row.cutKey});
      } finally {
        session.leavePreparation(workspace);
      }
      await expectLater(
          api.preparationOrders(), throwsA(isA<MobileApiException>()));
      await expectLater(api.markPreparationOrdersCut({order.id: order.cutKey}),
          throwsA(isA<MobileApiException>()));
      expect(calls, ['GET', 'POST']);
    },
        () => MockClient((req) async {
              calls.add(req.method);
              expect(req.headers['authorization'], 'Bearer test');
              expect(req.headers['x-preparation-section'], 's');
              expect(req.headers['x-preparation-master'], 'm');
              if (req.method == 'GET') {
                expect(req.url.path, '/v1/mobile/preparation/orders');
                expect(req.url.queryParameters['all_apparatus'], 'true');
                return ok(page.toJson());
              }
              expect(req.url.path, '/v1/mobile/preparation/orders/mark-cut');
              expect(jsonDecode(req.body)['orders'], {order.id: order.cutKey});
              return ok({
                'ok': true,
                'confirmed_order_ids': [order.id]
              });
            }));
  });

  for (final several in [false, true]) {
    testWidgets(
        'Director opens original catalog, writes and returns (several: $several)',
        (t) async {
      final session = AppSession.instance;
      final initial = currentSessionReadScope();
      final selected = several ? 'm2' : 'm';
      final operations = <String>[];
      await http.runWithClient(() async {
        await t.pumpWidget(const LocalizedTestApp(
            home: DirectorHomeScreen(),
            onGenerateRoute: AppRouter.onGenerateRoute));
        await t.tap(find.text('Ishlab chiqarish'));
        await t.pumpAndSettle();
        await t.tap(find.text('CPP'));
        await t.pumpAndSettle();
        expect(find.byType(HomeShortcutCard), findsNWidgets(8));
        expect(
            find.byTooltip('Master'), several ? findsOneWidget : findsNothing);
        if (several) {
          await t.tap(find.byTooltip('Master'));
          await t.pumpAndSettle();
          await t.tap(
              find.widgetWithText(CheckedPopupMenuItem<String>, 'Ikkinchi'));
          await t.pumpAndSettle();
        }
        final catalog = find.text('Xomashyo katalogi');
        await t.ensureVisible(catalog);
        await t.pumpAndSettle();
        await t.tap(catalog);
        await t.pumpAndSettle();
        expect(find.byType(PreparationMaterialsScreen), findsOneWidget);
        expect(session.profile?.role, UserRole.director);
        expect(session.operationalProfile?.ref, selected);
        expect(session.homeRoute, AppRoutes.directorHome);
        expect(session.token, 'test');
        expect(currentSessionReadScope(), isNot(initial));
        for (final route in directorPreparationCards) {
          expect(RouteAccess.canOpen(route), isTrue, reason: route);
        }
        expect(RouteAccess.canOpen(AppRoutes.preparationOpeningWip), isFalse);
        expect(RouteAccess.canOpen(AppRoutes.preparationWorkers), isFalse);
        expect(
            await MobileApi.instance
                .preparationRenameMaterial(itemCode: 'raw-1', name: 'Test CPP'),
            'Test CPP');
        expect(operations, ['GET', 'PATCH']);
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        expect(find.byType(HomeShortcutCard), findsNWidgets(8));
        expect(currentSessionReadScope(), initial);
        expect(RouteAccess.canOpen(AppRoutes.preparationMaterials), isFalse);
        expect(session.preparationWorkspace, isNull);
        await expectLater(MobileApi.instance.preparationOwnedMaterials(),
            throwsA(isA<MobileApiException>()));
      },
          () => MockClient((req) async {
                expect(req.headers['authorization'], 'Bearer test');
                if (req.url.path.endsWith('/director/qadoq')) {
                  return ok({'ref': 'd', 'capabilities': ['brigader.access']});
                }
                if (req.url.path.endsWith('/director/sections')) {
                  return ok({
                    'items': [
                      {
                        'id': 's',
                        'name': 'CPP',
                        'archived': false,
                        'masters': ['m', if (several) 'm2'],
                        'materials': {'cpp': 'CPP'}
                      }
                    ],
                    'masters': [
                      {'id': 'm', 'name': 'Anvar'},
                      {'id': 'm2', 'name': 'Ikkinchi'}
                    ],
                    'materials': {'cpp': 'CPP'},
                  });
                }
                if (req.url.path.endsWith('/director/preparation/workspace')) {
                  expect(req.url.queryParameters,
                      {'section_id': 's', 'master_ref': selected});
                  return ok({
                    'role': 'tayyorlov_masteri',
                    'ref': selected,
                    'capabilities': ['preparation.access'],
                    'assigned_warehouses': ['A']
                  });
                }
                expect(req.url.path, '/v1/mobile/preparation/materials');
                expect(req.headers['x-preparation-section'], 's');
                expect(req.headers['x-preparation-master'], selected);
                operations.add(req.method);
                if (req.method == 'PATCH') return ok(jsonDecode(req.body));
                return ok({'materials': []});
              }));
    });
  }

  testWidgets(
      'locked master cannot change settings and cannot submit a director request',
      (t) async {
    final old = currentSessionReadScope();
    login(master: true);
    var calls = 0;
    await http.runWithClient(() async {
      await t.pumpWidget(const LocalizedTestApp(
          home: PreparationApparatusWorkersScreen(additional: true)));
      await t.pumpAndSettle();
      expect(find.text('Sozlamalarni direktor boshqaradi'), findsOneWidget);
      await t.tap(find.text('CPP apparati mavjud'), warnIfMissed: false);
      await t.pumpAndSettle();
      await expectLater(
          MobileApi.instance.saveProductionSection(old, {}), throwsStateError);
      await expectLater(
          MobileApi.instance.savePreparationCppApparatus(true,
              target: (masterRef: 'm', sectionId: 's')),
          throwsStateError);
      expect(calls, 1);
    },
        () => MockClient((req) async {
              calls++;
              expect(req.method, 'GET');
              expect(req.url.queryParameters, isEmpty);
              return ok({
                'settings': {'director_locked': true}
              });
            }));
  });
}
