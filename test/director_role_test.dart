import 'dart:convert';

import 'package:accord_mobile_v2/src/app/app_router.dart';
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

  testWidgets('Director opens a single branch and returns to the two divisions',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
      body: DirectorMenu(onNavigate: (_) => fail('Unexpected navigation')),
    )));
    expect(find.text('Polimer'), findsOneWidget);
    await tester.tap(find.text('Qadoq'));
    await tester.pumpAndSettle();
    expect(find.text('Polimer'), findsNothing);
    expect(find.text('Ish rejalari'), findsOneWidget);
    expect(find.text('Zavod xaritasi'), findsOneWidget);
    await tester.tap(find.text('Qadoq'));
    await tester.pumpAndSettle();
    expect(find.text('Polimer'), findsOneWidget);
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
    await tester.tap(find.text('Polimer'));
    await tester.pumpAndSettle();
    expect(key.currentState!.isDrawerOpen, isTrue);
    expect(find.text('Qoliplar'), findsNothing);
    expect(find.text('Xodimlar'), findsOneWidget);
    expect(find.text('CPP'), findsOneWidget);
    expect(find.text('Boshqalar'), findsOneWidget);
    await tester.tap(find.text('Polietilen'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 300));
    expect(key.currentState!.isDrawerOpen, isFalse);
    expect(selected, [AppRoutes.directorPe]);
  });

  testWidgets('roll filters use all stock pages and exclude non-film materials',
      (tester) async {
    final cursors = <String?>[];
    await http.runWithClient(() async {
      await tester.pumpWidget(
          const LocalizedTestApp(home: WarehouseStockScreen(rolls: true)));
      await tester.pumpAndSettle();
      expect(cursors, ['', '2']);
      expect(find.text('Kley'), findsNothing);
      expect(find.text('PE 20'), findsOneWidget);
      expect(find.text('CPP 30'), findsOneWidget);
      await tester.tap(find.textContaining('Qalinlik'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('30 µm'));
      await tester.pumpAndSettle();
      expect(find.text('PE 20'), findsNothing);
      expect(find.text('CPP 30'), findsOneWidget);
      await tester.tap(find.textContaining('Turi'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('PE'));
      await tester.pumpAndSettle();
      expect(find.text('PE 20'), findsOneWidget);
      expect(find.text('CPP 30'), findsNothing);
    },
        () => MockClient((request) async {
              expect(request.method, 'GET');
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
