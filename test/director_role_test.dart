import 'dart:convert';

import 'package:accord_mobile_v2/src/app/app_router.dart';
import 'package:accord_mobile_v2/src/app/access/role_routes.dart';
import 'package:accord_mobile_v2/src/core/session/session_read_scope.dart';
import 'package:accord_mobile_v2/src/core/widgets/cards/home_shortcut_card.dart';
import 'package:accord_mobile_v2/src/features/management/presentation/management_home_screen.dart';
import 'package:accord_mobile_v2/src/features/management/presentation/widgets/director_dock.dart';
import 'package:accord_mobile_v2/src/features/management/presentation/widgets/management_dock.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support/localized_test_app.dart';
import 'package:accord_mobile_v2/src/core/session/session.dart';
import 'package:accord_mobile_v2/src/core/localization/app_localizations.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:accord_mobile_v2/src/features/management/presentation/director_menu.dart';
import 'package:material_ui/material_ui.dart';
import 'package:accord_mobile_v2/src/features/admin/presentation/admin_warehouses_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _capabilities = ['director.access'];

SessionProfile _profile([List<String> capabilities = _capabilities]) =>
    SessionProfile.fromJson({
      'role': 'director',
      'display_name': 'Director',
      'ref': 'director_test',
      'capabilities': capabilities,
    });

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppSession.instance.token = 'director-token';
    AppSession.instance.profile = _profile();
  });

  tearDown(() {
    AppSession.instance.token = null;
    AppSession.instance.profile = null;
  });

  test(
      'director identity survives login profile persistence and directory decode',
      () async {
    await AppSession.instance
        .setSession(token: 'director-token', profile: _profile());
    AppSession.instance.token = null;
    AppSession.instance.profile = null;
    await AppSession.instance.load();

    final profile = AppSession.instance.profile!;
    expect(profile.role, UserRole.director);
    expect(profile.toJson()['role'], 'director');
    expect(profile.accessRole, UserRole.director);
    expect(profile.isCapabilityOnlyProfile, isFalse);
    expect(AppSession.instance.homeRoute, AppRoutes.directorHome);
    final entry = AdminUserListEntry.fromJson({
      'source': 'system_user',
      'principal_role': 'director',
      'entity_ref': 'director_test',
      'name': 'Director',
    });
    expect(entry.kind, AdminUserKind.director);
    expect(entry.id, 'director_test');
    expect(entry.roleLabel, 'Director');
  });

  testWidgets(
      'Qadoq opens Brigader home and keeps Director identity and extra pages',
      (tester) async {
    final session = AppSession.instance;
    final before = currentSessionReadScope();
    final requests = <String>[];
    await http.runWithClient(() async {
      await tester.pumpWidget(const LocalizedTestApp(
          home: DirectorHomeScreen(),
          onGenerateRoute: AppRouter.onGenerateRoute));
      final back = find.descendant(
        of: find.byType(AppBar),
        matching: find.byIcon(Icons.arrow_back_rounded),
      );
      expect(back, findsNothing);
      expect(AppRouter.canOpenRoute(AppRoutes.adminCalculate), isFalse);
      await tester.pumpAndSettle();
      expect(requests, ['/v1/mobile/director/qadoq']);
      expect(session.inQadoq, isFalse);
      await tester.tap(find.text('Qadoq'));
      await tester.pumpAndSettle();
      expect(requests, ['/v1/mobile/director/qadoq']);
      expect(find.byType(ManagementHomeScreen), findsOneWidget);
      expect(find.byType(ManagementDock), findsOneWidget);
      expect(find.byType(DirectorDock), findsOneWidget);
      expect(find.text('Ishlab chiqarish'), findsNothing);
      for (final label in [
        'Ish xaritasi',
        'Zavod kartasi',
        'Qoliplar',
        'Tarix va statistika',
        'Xodimlar',
        'O‘ramalar ombori',
        'Xomashyolar'
      ]) {
        expect(find.widgetWithText(HomeShortcutCard, label), findsOneWidget,
            reason: label);
      }
      for (final route in {...brigaderRoutes, ...directorRoutes}) {
        expect(AppRouter.canOpenRoute(route), isTrue, reason: route);
      }
      expect(AppRouter.canOpenRoute(AppRoutes.adminRoles), isFalse);
      expect(session.snapshot().profile!.role, UserRole.director);
      expect(session.can('director.access'), isTrue);
      expect(session.canUseAdminComponents, isTrue);
      expect(session.homeRoute, AppRoutes.directorQadoq);
      expect(currentSessionReadScope(), isNot(before));
      expect(tester.getCenter(back).dx,
          lessThan(tester.getCenter(find.text('Qadoq')).dx));
      await tester.ensureVisible(find.text('O‘ramalar ombori'));
      await tester.tap(find.text('O‘ramalar ombori'));
      await tester.pumpAndSettle();
      expect(requests, contains('/v1/mobile/director/stock'));
      await tester.tap(back);
      await tester.pumpAndSettle();
      expect(session.inQadoq, isTrue);
      expect(find.byType(ManagementHomeScreen), findsOneWidget);
      await tester.tap(back);
      await tester.pumpAndSettle();
      expect(session.homeRoute, AppRoutes.directorHome);
      expect(requests, isNot(contains('/v1/mobile/admin/suppliers/summary')));
      expect(session.canUseAdminComponents, isFalse);
      expect(AppRouter.canOpenRoute(AppRoutes.adminCalculate), isFalse);
      expect(currentSessionReadScope(), before);
      await tester.tap(find.text('Ishlab chiqarish'));
      await tester.pumpAndSettle();
      expect(back, findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(back, findsNothing);
      expect(find.text('Qadoq'), findsOneWidget);
    },
        () => MockClient((request) async {
              requests.add(request.url.path);
              expect(request.headers['authorization'], 'Bearer director-token');
              if (request.url.path.endsWith('/director/qadoq')) {
                expect(request.headers['x-director-workspace'], isNull);
                return http.Response(
                    jsonEncode({
                      'ref': 'director_test',
                      'capabilities': [
                        'brigader.access',
                        'party.supplier.read',
                        'production.map.manage'
                      ],
                    }),
                    200);
              }
              if (request.url.path.contains('/admin/')) {
                expect(request.headers['x-director-workspace'], 'qadoq');
                return http.Response('{}', 200);
              }
              expect(request.headers['x-director-workspace'], isNull);
              return http.Response('{"items":[]}', 200);
            }));
  });

  testWidgets('Qadoq ignores a preload after the session changes',
      (tester) async {
    var reads = 0;
    await http.runWithClient(() async {
      await tester.pumpWidget(const LocalizedTestApp(
          home: DirectorHomeScreen(),
          onGenerateRoute: AppRouter.onGenerateRoute));
      await tester.pumpAndSettle();
      expect(reads, 1);
      AppSession.instance.revision.value++;
      await tester.tap(find.text('Qadoq'));
      await tester.pumpAndSettle();
      expect(reads, 2);
      expect(find.text('Qadoq bo‘limi ochilmadi'), findsOneWidget);
      expect(AppSession.instance.inQadoq, isFalse);
      expect(AppRouter.canOpenRoute(AppRoutes.adminCalculate), isFalse);
      expect(find.byType(ManagementHomeScreen), findsNothing);
    }, () => MockClient((request) async {
      expect(request.url.path, '/v1/mobile/director/qadoq');
      if (++reads == 1) {
        return http.Response(
            '{"ref":"director_test","capabilities":["brigader.access"]}', 200);
      }
      return http.Response('{"error":"forbidden"}', 403);
    }));
  });

  test('Qadoq requires a matching Director and cannot outlive their grant', () {
    final session = AppSession.instance;
    final view =
        _profile(['brigader.access']).copyWith(role: UserRole.brigader);
    expect(() => session.enterQadoq(view.copyWith(ref: 'other')),
        throwsStateError);
    expect(() => session.enterQadoq(_profile()), throwsStateError);
    session.enterQadoq(view);
    session.profile = _profile([]);
    expect(session.inQadoq, isFalse);
    expect(AppRouter.canOpenRoute(AppRoutes.adminCalculate), isFalse);
    session.leaveQadoq(view);
  });

  testWidgets('drawer stays open for a division and routes the selected page',
      (tester) async {
    final key = GlobalKey<ScaffoldState>();
    final selected = <String>[];
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: const [AppLocalizations.delegate],
      home: Scaffold(
        key: key,
        drawer: DirectorMenu(drawer: true, onNavigate: selected.add),
      ),
    ));
    key.currentState!.openDrawer();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ishlab chiqarish'));
    await tester.pumpAndSettle();
    expect(key.currentState!.isDrawerOpen, isTrue);
    expect(find.text('Qoliplar'), findsNothing);
    expect(find.text('Xodimlar'), findsOneWidget);
    expect(find.text('CPP'), findsNothing);
    expect(find.text('Boshqalar'), findsNothing);
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();
    expect(key.currentState!.isDrawerOpen, isTrue);
    expect(find.text('Qadoq'), findsOneWidget);
    await tester.tap(find.text('Ishlab chiqarish'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xodimlar'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 300));
    expect(key.currentState!.isDrawerOpen, isFalse);
    expect(selected, [AppRoutes.directorStaff]);
  });

  testWidgets('roll filters use all stock pages and exclude non-film materials',
      (tester) async {
    final cursors = <String?>[];
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(
        localizationsDelegates: const [AppLocalizations.delegate],
        home: const DirectorHomeScreen(),
        routes: {
          AppRoutes.directorRolls: (_) =>
              const WarehouseStockScreen(rolls: true),
        },
      ));
      await tester.tap(find.text('Ishlab chiqarish'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('O‘ramalar ombori'));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget);
      expect(find.byIcon(Icons.menu_rounded), findsNothing);
      expect(cursors, ['', '2']);
      expect(find.text('Kley'), findsNothing);
      expect(find.text('PE 20'), findsOneWidget);
      expect(find.text('CPP 30'), findsOneWidget);
      await tester.tap(find.textContaining('Qalinlik'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilterChip, '30 µm'));
      await tester.pumpAndSettle();
      expect(find.text('PE 20'), findsNothing);
      expect(find.text('CPP 30'), findsOneWidget);
      await tester.tap(find.textContaining('Turi'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('PE'));
      await tester.pumpAndSettle();
      expect(find.text('PE 20'), findsOneWidget);
      expect(find.text('CPP 30'), findsNothing);
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();
      expect(find.text('3-sex'), findsOneWidget);
      expect(find.text('Qadoq'), findsNothing);
    },
        () => MockClient((request) async {
              expect(request.method, 'GET');
              if (request.url.path.endsWith('/director/qadoq')) {
                return http.Response('{"ref":"director_test","capabilities":["brigader.access"]}', 200);
              }
              if (request.url.path.endsWith('/director/sections')) {
                return http.Response(
                    jsonEncode({
                      'items': [
                        {'name': '3-sex', 'id': 's1', 'archived': false}
                      ],
                      'materials': {},
                      'masters': []
                    }),
                    200);
              }
              expect(request.url.path, '/v1/mobile/director/stock');
              cursors.add(request.url.queryParameters['after']);
              final first = cursors.length == 1;
              return http.Response(
                  jsonEncode({
                    'items': first
                        ? [
                            {
                              'id': '1',
                              'item_name': 'PE 20',
                              'item_group': 'PE',
                              'micron': 20,
                              'qty': 15
                            },
                            {
                              'id': '2',
                              'item_name': 'Kley',
                              'item_group': 'Kley',
                              'qty': 12
                            }
                          ]
                        : [
                            {
                              'id': '3',
                              'item_name': 'CPP 30',
                              'item_group': 'CPP',
                              'micron': 30,
                              'qty': 10
                            }
                          ],
                    'has_more': first,
                  }),
                  200);
            }));
  });

  test('warehouse separates measured rolls and film groups from glue', () {
    expect(isFilmStock(AdminRawMaterialStockEntry.fromJson({'micron': 20})),
        isTrue);
    expect(
        isFilmStock(
            AdminRawMaterialStockEntry.fromJson({'item_group': 'Plyonkalar'})),
        isTrue);
    expect(
        isFilmStock(
            AdminRawMaterialStockEntry.fromJson({'item_group': 'Kley'})),
        isFalse);
    expect(AppRouter.canOpenRoute(AppRoutes.directorRolls), isTrue);
    expect(AppRouter.canOpenRoute(AppRoutes.directorMaterials), isTrue);
    expect(AppRouter.canOpenRoute(AppRoutes.adminWarehouses), isFalse);
  });

  test('director requires a current grant and cannot reuse admin grants', () {
    AppSession.instance.profile = _profile(['admin.access']);
    expect(AppSession.instance.homeRoute, AppRoutes.login);
    expect(AppRouter.canOpenRoute(AppRoutes.directorHome), isFalse);
    AppSession.instance.profile = _profile([
      ..._capabilities,
      'admin.access',
      'production.map.manage',
      'qolip.manage',
    ]);
    expect(AppRouter.canOpenRoute(AppRoutes.directorHome), isTrue);
    for (final route in [
      AppRoutes.adminHome,
      AppRoutes.adminSettings,
      AppRoutes.adminUserCreate,
      AppRoutes.adminCalculate,
      AppRoutes.qolipLocationTransfer,
      AppRoutes.apparatusQueue,
    ]) {
      expect(AppRouter.canOpenRoute(route), isFalse, reason: route);
    }
  });
}
