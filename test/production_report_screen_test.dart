import 'dart:convert';

import 'package:accord_mobile_v2/src/app/app_router.dart';
import 'package:accord_mobile_v2/src/core/production/production_day.dart';
import 'package:accord_mobile_v2/src/core/theme/app_theme.dart';
import 'package:accord_mobile_v2/src/core/widgets/pickers/calendar_period_cell.dart';
import 'package:accord_mobile_v2/src/features/management/presentation/widgets/report_period_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/admin_route_session.dart';
import 'support/localized_test_app.dart';

Map<String, Object> machine(String operation, String name, int id) => {
      'apparatus_id': 'apparatus:$operation:$id',
      'display': {'display_name': name},
      'source_revision': 1,
      'source_aasx_sha256': 'a' * 64,
      'execution_profile': {
        'operation': operation,
        'technology': 'rotogravure'
      },
    };

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    signInToAdminRoutes();
  });

  Future<void> open(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(375, 760);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
        LocalizedTestApp(theme: AppTheme.dark(), home: const Text('Root')));
    Navigator.of(tester.element(find.text('Root'))).push(
        AppRouter.onGenerateRoute(
            const RouteSettings(name: AppRoutes.adminReport)));
    await tester.pumpAndSettle();
    expect(find.text('Buyurtmalar'), findsOneWidget);
    expect(find.text('Filtr').hitTestable(), findsOneWidget);
  }

  testWidgets('report combines two stages, filters machines and discards edits',
      (tester) async {
    Future<void> tap(String label) async {
      final target = find.text(label).last;
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await http.runWithClient(() async {
      await open(tester);
      await tap('Filtr');
      await tap('Jarayon: Barchasi');
      await tap('Bosma');
      await tap('Apparat: Barchasi');
      expect(find.text('Lam 1'), findsNothing);
      await tap('B1');
      await tap('B2');
      await tap('Ishchi: Barchasi');
      await tester.enterText(find.byType(TextField), 'ali');
      await tester.pumpAndSettle();
      expect(find.text('Vali'), findsOneWidget);
      expect(find.text('Akmal'), findsNothing);
      await tap('Vali');
      await tap('Qo‘llash');
      await tap('Holat: Barchasi');
      await tap('Tugallangan');
      await tap('Qo‘shimcha shart');
      await tap('Jarayon: Barchasi');
      await tap('Laminatsiya');
      await tap('Holat: Barchasi');
      await tap('Boshlanmagan');
      await tap('Qo‘llash');
      expect(find.text('Bosma · B1, B2 · Vali · Tugallangan'), findsOneWidget);
      expect(find.text('Laminatsiya · Boshlanmagan'), findsOneWidget);
      await tap('Filtr (2)');
      await tap('Jarayon: Bosma');
      await tap('Laminatsiya');
      expect(find.text('Apparat: 2'), findsNothing);
      await tester.tap(find.byIcon(Icons.close_rounded).last);
      await tester.pumpAndSettle();
      expect(find.text('Bosma · B1, B2 · Vali · Tugallangan'), findsOneWidget);
      await tap('Filtr (2)');
      await tap('Tozalash');
      await tap('Qo‘llash');
      expect(find.text('Filtr'), findsOneWidget);
      expect(find.text('Laminatsiya · Boshlanmagan'), findsNothing);
    },
        () => MockClient((request) async {
              final data = switch (request.url.path) {
                '/v1/mobile/admin/apparatus' => [
                    machine('print', 'B1', 1),
                    machine('print', 'B2', 2),
                    machine('laminate', 'Lam 1', 3),
                  ],
                '/v1/mobile/admin/users/list'
                    when request.url.queryParameters['role'] == 'worker' =>
                  {
                    'items': request.url.queryParameters['offset'] == '1'
                        ? [
                            {
                              'id': 'w1',
                              'name': 'Vali',
                              'source': 'worker',
                              'principal_role': 'aparatchi'
                            }
                          ]
                        : [
                            {
                              'id': 'w2',
                              'name': 'Akmal',
                              'source': 'worker',
                              'principal_role': 'aparatchi'
                            }
                          ],
                    'has_more':
                        !request.url.queryParameters.containsKey('offset'),
                  },
                _ => throw StateError('Unexpected request ${request.url.path}'),
              };
              return http.Response(jsonEncode(data), 200);
            }));
  });

  testWidgets('period menu selects yesterday and a full calendar month',
      (tester) async {
    await open(tester);
    ReportPeriod selected() => tester
        .widget<ReportPeriodPicker>(find.byType(ReportPeriodPicker))
        .value;
    final today = productionToday();
    expect(selected().dates.start, today);
    await tester.tap(find.text('Bugun'));
    await tester.pumpAndSettle();
    await tester.tap(
        find.widgetWithText(CheckedPopupMenuItem<ReportPeriodKind>, 'Kecha'));
    await tester.pumpAndSettle();
    expect(selected().dates.start,
        DateTime(today.year, today.month, today.day - 1));
    await tester.tap(find.text('Kecha'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(
        CheckedPopupMenuItem<ReportPeriodKind>, 'Oy tanlash'));
    await tester.pumpAndSettle();
    final year = selected().dates.start.year;
    await tester.tap(find.byType(CalendarPeriodCell).first);
    await tester.pumpAndSettle();
    expect(selected().dates.start, DateTime(year, 1));
    expect(selected().dates.end, DateTime(year, 1, 31));
  });

  testWidgets('custom day and range use the selected production dates',
      (tester) async {
    await open(tester);
    ReportPeriod selected() => tester
        .widget<ReportPeriodPicker>(find.byType(ReportPeriodPicker))
        .value;
    Future<void> choose(String name) async {
      await tester.tap(find.byType(ReportPeriodPicker));
      await tester.pumpAndSettle();
      await tester.tap(
          find.widgetWithText(CheckedPopupMenuItem<ReportPeriodKind>, name));
      await tester.pumpAndSettle();
    }

    final today = productionToday();
    final local = MaterialLocalizations.of(
        tester.element(find.byType(ReportPeriodPicker)));
    await choose('Kun tanlash');
    await tester.tap(find.text('1').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(local.okButtonLabel));
    await tester.pumpAndSettle();
    final first = DateTime(today.year, today.month);
    expect(selected().dates, DateTimeRange(start: first, end: first));
    await choose('Sana oralig‘i');
    final calendar = find.byType(DateRangePickerDialog);
    final firstDay = find
        .descendant(of: calendar, matching: find.text('1'))
        .hitTestable()
        .first;
    await tester.tap(firstDay);
    await tester.pumpAndSettle();
    final last = today.day > 1 ? 2 : 1;
    await tester.tap(find
        .descendant(of: calendar, matching: find.text('$last'))
        .hitTestable()
        .first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(local.saveButtonLabel));
    await tester.pumpAndSettle();
    expect(selected().kind, ReportPeriodKind.range);
    expect(
        selected().dates,
        DateTimeRange(
            start: first, end: DateTime(today.year, today.month, last)));
  });
}
