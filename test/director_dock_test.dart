import 'dart:convert';

import 'package:accord_mobile_v2/src/app/app_router.dart';
import 'package:accord_mobile_v2/src/core/session/session.dart';
import 'package:accord_mobile_v2/src/core/widgets/navigation/surface_tab_bar.dart';
import 'package:accord_mobile_v2/src/core/widgets/shell/app_shell.dart';
import 'package:accord_mobile_v2/src/features/aparatchi/presentation/widgets/aparatchi_dock.dart';
import 'package:accord_mobile_v2/src/features/management/presentation/director_menu.dart';
import 'package:accord_mobile_v2/src/features/management/presentation/director_views.dart';
import 'package:accord_mobile_v2/src/features/management/presentation/management_home_screen.dart';
import 'package:accord_mobile_v2/src/features/management/presentation/widgets/director_dock.dart';
import 'package:accord_mobile_v2/src/features/management/presentation/widgets/management_dock.dart';
import 'package:accord_mobile_v2/src/features/preparation/presentation/preparation_navigation.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/localized_test_app.dart';

SessionProfile _roleProfile(String role, List<String> capabilities) =>
    SessionProfile.fromJson({
      'role': role,
      'display_name': role,
      'ref': '${role}_test',
      'capabilities': capabilities,
    });

http.Response _json(Object data) => http.Response.bytes(
      utf8.encode(jsonEncode(data)),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppSession.instance.token = 'test-token';
    AppSession.instance.profile =
        _roleProfile('director', ['director.access']);
  });

  tearDown(() {
    AppSession.instance.token = null;
    AppSession.instance.profile = null;
  });

  testWidgets(
      'DirectorDock navigates tabs, resets Ishlab chiqarish on Uy, and cleanly exits Qadoq and Preparation workspaces',
      (tester) async {
    final session = AppSession.instance;
    await http.runWithClient(() async {
      await tester.pumpWidget(const LocalizedTestApp(
        home: DirectorHomeScreen(),
        onGenerateRoute: AppRouter.onGenerateRoute,
      ));
      await tester.pumpAndSettle();

      // Root menu has drawer button and DirectorDock.
      expect(find.byType(DirectorDock), findsOneWidget);
      expect(find.byIcon(Icons.menu), findsOneWidget);

      // Entering Ishlab chiqarish hides the top-right drawer button; tapping Uy resets to Director root.
      await tester.tap(find.text('Ishlab chiqarish'));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.menu), findsNothing);
      expect(find.text('CPP'), findsOneWidget);
      await tester.tap(
        find.descendant(of: find.byType(DirectorDock), matching: find.text('Uy')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Qadoq'), findsOneWidget);
      expect(find.byIcon(Icons.menu), findsOneWidget);

      // Enter Qadoq, verify DirectorDock renders inside ManagementHomeScreen, then switch to Statistika.
      await tester.tap(find.text('Qadoq'));
      await tester.pumpAndSettle();
      expect(session.inQadoq, isTrue);
      expect(find.byType(ManagementHomeScreen), findsOneWidget);
      expect(find.byType(DirectorDock), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.byType(DirectorDock),
          matching: find.text('Statistika'),
        ),
      );
      await tester.pumpAndSettle();
      expect(session.inQadoq, isFalse);
      expect(session.homeRoute, AppRoutes.directorHome);
      expect(find.text('Tarix va statistika'), findsOneWidget);

      // Enter Preparation workspace inside a section, then jump to Xodimlar via DirectorDock.
      await tester.tap(
        find.descendant(of: find.byType(DirectorDock), matching: find.text('Uy')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ishlab chiqarish'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('CPP'));
      await tester.pumpAndSettle();
      final catalog = find.text('Xomashyo katalogi');
      await tester.ensureVisible(catalog);
      await tester.pumpAndSettle();
      await tester.tap(catalog);
      await tester.pumpAndSettle();
      expect(session.preparationWorkspace, isNotNull);
      expect(find.byType(DirectorDock), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.byType(DirectorDock),
          matching: find.text('Xodimlar'),
        ),
      );
      await tester.pumpAndSettle();
      expect(session.preparationWorkspace, isNull);
      expect(find.byType(DirectorView), findsOneWidget);
    }, () => MockClient((req) async {
          if (req.url.path.endsWith('/director/qadoq')) {
            return _json({
              'ref': 'director_test',
              'capabilities': ['brigader.access', 'party.supplier.read'],
            });
          }
          if (req.url.path.endsWith('/director/sections')) {
            return _json({
              'items': [
                {
                  'id': 's1',
                  'name': 'CPP',
                  'archived': false,
                  'masters': ['m1'],
                  'materials': {'cpp': 'CPP'},
                }
              ],
              'masters': [
                {'id': 'm1', 'name': 'Anvar'}
              ],
              'materials': {'cpp': 'CPP'},
            });
          }
          if (req.url.path.endsWith('/director/preparation/workspace')) {
            return _json({
              'role': 'tayyorlov_masteri',
              'ref': 'm1',
              'capabilities': ['preparation.access'],
              'assigned_warehouses': ['A'],
            });
          }
          if (req.url.path.endsWith('/preparation/materials')) {
            return _json({'materials': []});
          }
          return _json({'items': []});
        }));
  });

  testWidgets(
      'Statistics view uses scrollable SurfaceTabBar for days, pull-to-refresh, and no top drawer or refresh icon',
      (tester) async {
    var metricsReads = 0;
    await http.runWithClient(() async {
      await tester.pumpWidget(const LocalizedTestApp(
        home: DirectorView.stats(),
        onGenerateRoute: AppRouter.onGenerateRoute,
      ));
      await tester.pumpAndSettle();

      expect(metricsReads, 1);
      expect(find.byType(DirectorDock), findsOneWidget);
      expect(find.byType(ChoiceChip), findsNothing);
      expect(find.byIcon(Icons.refresh_rounded), findsNothing);
      expect(find.byIcon(Icons.menu), findsNothing);
      expect(find.byType(AppRefreshIndicator), findsOneWidget);

      final tabBars =
          tester.widgetList<SurfaceTabBar>(find.byType(SurfaceTabBar)).toList();
      expect(tabBars.length, 2);
      expect(tabBars[1].isScrollable, isTrue);

      await tester.tap(find.text('7 kun'));
      await tester.pumpAndSettle();
      expect(metricsReads, 2);

      // Pull down to refresh.
      await tester.drag(find.byType(ListView).first, const Offset(0, 320));
      await tester.pumpAndSettle();
      expect(metricsReads, 3);
    }, () => MockClient((req) async {
          if (req.url.path.endsWith('/director/metrics')) metricsReads++;
          return _json({'items': []});
        }));
  });

  testWidgets('Original roles keep their own docks without DirectorDock',
      (tester) async {
    // Brigader keeps ManagementDock (not DirectorDock).
    AppSession.instance.profile = _roleProfile('brigader', ['brigader.access']);
    await tester.pumpWidget(const LocalizedTestApp(
      home: Scaffold(
        bottomNavigationBar: ManagementDock(activeTab: ManagementDockTab.home),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.byType(DirectorDock), findsNothing);
    expect(find.text('Chat'), findsOneWidget);

    // Tayyorlov masteri keeps PreparationDock (not DirectorDock).
    AppSession.instance.profile =
        _roleProfile('tayyorlov_masteri', ['preparation.access']);
    await tester.pumpWidget(const LocalizedTestApp(
      home: Scaffold(bottomNavigationBar: PreparationDock()),
    ));
    await tester.pumpAndSettle();
    expect(find.byType(DirectorDock), findsNothing);
    expect(find.text('Tayyorlov'), findsOneWidget);

    // Aparatchi keeps AparatchiDock (not DirectorDock).
    AppSession.instance.profile =
        _roleProfile('aparatchi', ['apparatus.queue.read']);
    await tester.pumpWidget(const LocalizedTestApp(
      home: Scaffold(
        bottomNavigationBar: AparatchiDock(activeTab: AparatchiDockTab.home),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.byType(DirectorDock), findsNothing);
    expect(find.text('Chat'), findsOneWidget);

    // HR keeps no DirectorDock on DirectorView.hr.
    AppSession.instance.profile = _roleProfile('hr', ['hr.access']);
    await http.runWithClient(() async {
      await tester.pumpWidget(const LocalizedTestApp(home: DirectorView.hr()));
      await tester.pumpAndSettle();
      expect(find.byType(DirectorDock), findsNothing);
    }, () => MockClient((_) async => _json({'items': []})));
  });
}
