import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:accord_mobile_v2/src/app/app_router.dart';
import 'package:accord_mobile_v2/src/core/production/production_day.dart';
import 'package:accord_mobile_v2/src/features/production/state/sequence_warm_store.dart';
import 'package:accord_mobile_v2/src/features/production/state/order_page_cache.dart';
import 'package:accord_mobile_v2/src/features/production/presentation/orders/production_orders_screen.dart';
import 'package:accord_mobile_v2/src/core/session/session.dart';
import 'package:accord_mobile_v2/src/core/theme/app_theme.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:accord_mobile_v2/src/core/widgets/pickers/calendar_period_cell.dart';
import 'package:accord_mobile_v2/src/features/management/presentation/widgets/report_period_picker.dart';
import 'package:file_picker/file_picker.dart';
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

Map<String, Object?> reportPage(
        {List<String> ids = const [],
        bool draft = false,
        int offset = 0,
        String? next}) =>
    {
      'projection': 'orders_list_v1',
      'version': 'v1',
      'epoch': 'test',
      'rev': 1,
      'scope': 'orders',
      'offset': offset,
      'total': offset + ids.length + (draft ? 1 : 0) + (next == null ? 0 : 1),
      'next_cursor': next,
      'order_ids': ids,
      'rows': {
        for (final id in ids)
          id: {
            'id': id,
            'code': id,
            'title': 'Order $id',
            'customer_name': 'Customer $id',
            'image_id': '',
            'display_state': 'pending',
            'watermarks': [
              if (id == 'A')
                {'kind': 'paused', 'apparatus_id': 'apparatus:print:1'}
            ],
          },
      },
      'pending_ids': [if (draft) 'draft'],
      'pending_rows': {
        if (draft)
          'draft': {
            'id': 'draft',
            'code': 'D',
            'title': 'Draft',
            'customer_name': 'D',
            'image_id': '',
            'kg': 100,
          },
      },
    };

class _ReportPicker extends FilePicker {
  final saved = <String, Uint8List>{};
  bool failNext = true;

  @override
  Future<String?> saveFile({
    String? dialogTitle,
    String? fileName,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Uint8List? bytes,
    bool lockParentWindow = false,
  }) async {
    if (failNext) {
      failNext = false;
      throw StateError('storage unavailable');
    }
    saved[fileName!] = bytes!;
    return fileName;
  }
}

const job = '1234567890abcdef1234567890abcdef';
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    signInToAdminRoutes();
    ProductionOrderPageCache.debugOverride = ProductionOrderPageCache();
    ProductionSequenceWarmStore.debugOverride = ProductionSequenceWarmStore();
    addTearDown(() {
      ProductionSequenceWarmStore.debugOverride?.dispose();
      ProductionSequenceWarmStore.debugOverride = null;
      ProductionOrderPageCache.instance.clear();
      ProductionOrderPageCache.debugOverride = null;
    });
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
    expect(find.byType(ProductionOrdersScreen), findsOneWidget);
    expect(find.byKey(const PageStorageKey('admin-opened-orders')),
        findsOneWidget);
    expect(find.text('Buyurtmalar'), findsOneWidget);
    expect(find.text('Filtr').hitTestable(), findsOneWidget);
  }

  Future<void> openEmpty(WidgetTester tester) => http.runWithClient(
      () => open(tester),
      () => MockClient((request) async => http.Response(
          jsonEncode(
              request.url.path.endsWith('/order-page') ? reportPage() : []),
          200)));

  testWidgets('one export dialog keeps the list still and downloads both files',
      (tester) async {
    final picker = _ReportPicker();
    FilePicker.platform = picker;
    final response = Completer<http.Response>();
    var requests = 0;
    final downloads = <String>[];
    await http.runWithClient(() async {
      await open(tester);
      final row = find.byKey(const ValueKey('opened-order-A'));
      final bounds = tester.getRect(row);
      await tester.tap(find.byIcon(Icons.add_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Excel'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final dialog = find.byType(AlertDialog);
      final card = tester.element(dialog);
      expect(
          find.descendant(
              of: dialog, matching: find.text('Fayl tayyorlanmoqda…')),
          findsOneWidget);
      expect(find.byIcon(Icons.download_rounded), findsNothing);
      expect(tester.getRect(row), bounds);
      response.complete(
          http.Response(jsonEncode({'id': job, 'status': 'preparing'}), 202));
      await tester.pumpAndSettle();
      expect(downloads, isEmpty);
      expect(tester.element(dialog), same(card));
      expect(find.text('Fayl tayyorlanmoqda…'), findsNothing);
      expect(find.text('Umumiy hisobot'), findsOneWidget);
      expect(find.text('Ishchilar bo‘yicha ZIP'), findsOneWidget);
      final buttons = find.byIcon(Icons.download_rounded);
      expect(buttons.hitTestable(), findsNWidgets(2));
      expect(find.text('Yuklab olish'), findsNWidgets(2));
      await tester.tap(buttons.first);
      await tester.pumpAndSettle();
      expect(find.text('Faylni saqlab bo‘lmadi'), findsOneWidget);
      expect(tester.element(dialog), same(card));
      for (final button in [buttons.first, buttons.last]) {
        await tester.tap(button);
        await tester.pumpAndSettle();
      }
      expect(picker.saved.keys.map((s) => s.split('.').last), ['xlsx', 'zip']);
      expect(picker.saved.values.every((bytes) => bytes.isNotEmpty), isTrue);
      expect(requests, 1);
      expect(downloads, ['0', '0', '1']);
      expect(picker.saved['report.xlsx'], [80, 75, 0]);
      expect(picker.saved['workers.zip'], [80, 75, 1]);
      await tester.tap(find.descendant(
          of: dialog, matching: find.byIcon(Icons.close_rounded)));
      await tester.pumpAndSettle();
      expect(tester.getRect(row), bounds);
    },
        () => MockClient((request) async {
              if (request.url.path.endsWith('/production-report/exports')) {
                requests++;
                expect(request.method, 'POST');
                expect(jsonDecode(request.body)['format'], 'Excel');
                return response.future;
              }
              if (request.url.path.endsWith('/exports/$job')) {
                return http.Response(
                    jsonEncode({
                      'id': job,
                      'status': 'ready',
                      'files': [
                        {'index': 0, 'name': 'report.xlsx', 'size': 3},
                        {'index': 1, 'name': 'workers.zip', 'size': 3},
                      ]
                    }),
                    200);
              }
              if (request.url.path.contains('/exports/$job/files/')) {
                expect(request.method, 'GET');
                final index = request.url.pathSegments.last;
                downloads.add(index);
                return http.Response.bytes([80, 75, int.parse(index)], 200);
              }
              return http.Response(
                  jsonEncode(request.url.path.endsWith('/order-page')
                      ? reportPage(ids: ['A'])
                      : []),
                  200);
            }));
  });

  for (final role in [UserRole.admin, UserRole.brigader, UserRole.director]) {
    testWidgets(
        'report ${role.name} selects orders across pages and offers export formats',
        (tester) async {
      if (role == UserRole.brigader) {
        AppSession.instance.profile = const SessionProfile(
            role: UserRole.brigader,
            displayName: 'Brigader',
            legalName: '',
            ref: 'brigader',
            phone: '',
            avatarUrl: '',
            capabilities: ['brigader.access']);
      }
      if (role == UserRole.director) {
        AppSession.instance.profile = SessionProfile.fromJson({
          'role': 'director', 'ref': 'director_1',
          'capabilities': ['director.access'],
        });
      }
      final reads = <String?>[];
      final reports = <Map<String, dynamic>>[];
      await http.runWithClient(() async {
        await open(tester);
        expect(reads, [null, 'more']);
        Finder exportButton() => role == UserRole.director
            ? find.ancestor(of: find.byIcon(Icons.download_outlined),
                matching: find.byType(InkWell)).first
            : find.byIcon(Icons.add_rounded);
        Finder row(String id) => find.byKey(ValueKey('opened-order-$id'));
        Finder check(String id) =>
            find.byKey(ValueKey('opened-order-selected-$id'));
        final firstBounds = tester.getRect(row('A'));
        final secondBounds = tester.getRect(row('B'));
        final draft = find.byKey(const ValueKey('pending-order-draft'));
        final draftBounds = tester.getRect(draft);
        expect(firstBounds.top - draftBounds.bottom, 2);
        expect(secondBounds.top - firstBounds.bottom, 2);
        void expectStableList() {
          expect(tester.getRect(row('A')), firstBounds);
          expect(tester.getRect(row('B')), secondBounds);
          expect(tester.getRect(draft), draftBounds);
        }

        await tester.longPress(row('A'));
        await tester.pumpAndSettle();
        expectStableList();
        expect(check('A'), findsOneWidget);
        expect(find.text('1 ta tanlandi'), findsOneWidget);
        await tester.tap(row('B'));
        await tester.pumpAndSettle();
        expect(check('B'), findsOneWidget);
        expect(find.text('2 ta tanlandi'), findsOneWidget);
        await tester.tap(row('A'));
        await tester.pumpAndSettle();
        expect(check('A'), findsNothing);
        expect(check('B'), findsOneWidget);
        await tester
            .longPress(find.byKey(const ValueKey('pending-order-draft')));
        await tester.pumpAndSettle();
        expectStableList();
        expect(check('draft'), findsOneWidget);
        await tester.tap(exportButton());
        await tester.pumpAndSettle();
        for (final format in ['Excel', 'CSV', 'PDF']) {
          expect(find.text(format), findsOneWidget);
        }
        await tester.tap(find.text('PDF'));
        await tester.pumpAndSettle();
        expect(find.textContaining('PDF · 2 ta tanlandi'), findsOneWidget);
        expect(find.textContaining('ma’lumot yo‘q'), findsOneWidget);
        expect(reports.single, {
          'order_ids': ['B', 'draft'],
          'conditions': [],
          'format': 'PDF',
          'from': productionToday().toIso8601String().split('T').first,
          'to': productionToday().toIso8601String().split('T').first
        });
        await tester.tap(find.descendant(
            of: find.byType(AlertDialog),
            matching: find.byIcon(Icons.close_rounded)));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Tozalash'));
        await tester.pumpAndSettle();
        expectStableList();
        expect(check('draft'), findsNothing);
        expect(check('B'), findsNothing);
        await tester.tap(exportButton());
        await tester.pumpAndSettle();
        await tester.tap(find.text('Excel'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Excel · Barchasi'), findsOneWidget);
        expect(reports.length, 2);
        expect(reports.last['format'], 'Excel');
        expect(reports.last['order_ids'], isEmpty);
      },
          () => MockClient((request) async {
                if (request.url.path.endsWith('/production-report/exports')) {
                  reports.add(jsonDecode(request.body) as Map<String, dynamic>);
                  expect(request.method, 'POST');
                  return http.Response(
                      jsonEncode({'id': job, 'status': 'ready', 'files': []}),
                      200);
                }
                if (request.url.path.endsWith('/order-page')) {
                  final query = request.url.queryParameters;
                  if (query['view'] != 'orders') return http.Response('', 404);
                  expect(query['projection'], 'orders_list_v1');
                  if (query['if_version'] != null) {
                    expect(query['if_version'], 'v1');
                    return http.Response('', 304);
                  }
                  reads.add(query['cursor']);
                  return http.Response(
                      jsonEncode(query['cursor'] == null
                          ? reportPage(ids: ['A'], draft: true, next: 'more')
                          : reportPage(ids: ['B'], offset: 2)),
                      200);
                }
                if (request.url.path.endsWith('/apparatus')) {
                  return http.Response('[]', 200);
                }
                return http.Response('', 404);
              }));
    });
  }

  testWidgets('long press and deselect keep a scrolled work map in place',
      (tester) async {
    final ids = List.generate(20, (i) => 'Order-$i');
    await http.runWithClient(() async {
      await open(tester);
      final scroll = find.byKey(const PageStorageKey('admin-opened-orders'));
      await tester.drag(scroll, const Offset(0, -440));
      await tester.pumpAndSettle();
      final row = find.byKey(const ValueKey('opened-order-Order-10'));
      final rect = tester.getRect(row);
      expect(row.hitTestable(), findsOneWidget);
      await tester.longPress(row);
      await tester.pumpAndSettle();
      expect(tester.getRect(row), rect);
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(tester.getRect(row), rect);
      expect(find.text('Buyurtmalar'), findsOneWidget);
    },
        () => MockClient((request) async => http.Response(
            jsonEncode(request.url.path.endsWith('/order-page')
                ? reportPage(ids: ids)
                : []),
            200)));
  });

  testWidgets('date filter can find a work map row beyond a fully hidden page',
      (tester) async {
    final first = List.generate(20, (i) => 'skip-$i');
    final cursors = <String?>[];
    await http.runWithClient(() async {
      await open(tester);
      expect(cursors, [null]);
      await tester.tap(find.text('Bugun'));
      await tester.pumpAndSettle();
      await tester.tap(
          find.widgetWithText(CheckedPopupMenuItem<ReportPeriodKind>, 'Kecha'));
      await tester.pumpAndSettle();
      expect(cursors, [null, 'next']);
      expect(find.byKey(const ValueKey('opened-order-target')), findsOneWidget);
      expect(find.byKey(const ValueKey('opened-order-skip-0')), findsNothing);
    },
        () => MockClient((request) async {
              final uri = request.url;
              if (uri.path.endsWith('/order-page')) {
                if (uri.queryParameters['view'] != 'orders') {
                  return http.Response('', 404);
                }
                if (uri.queryParameters.containsKey('if_version')) {
                  return http.Response('', 304);
                }
                final cursor = uri.queryParameters['cursor'];
                cursors.add(cursor);
                return http.Response(
                    jsonEncode(cursor == null
                        ? reportPage(ids: first, next: 'next')
                        : reportPage(ids: ['target'], offset: 20)),
                    200);
              }
              if (uri.path.endsWith('/production-report/matches')) {
                return http.Response(
                    jsonEncode({
                      'order_ids': ['target']
                    }),
                    200);
              }
              return http.Response('[]', 200);
            }));
  });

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
      expect(find.byKey(const ValueKey('opened-order-A')), findsOneWidget);
      expect(find.byKey(const ValueKey('opened-order-B')), findsNothing);
      expect(
          find.textContaining('Order A', findRichText: true), findsOneWidget);
      expect(find.textContaining('Filtered', findRichText: true), findsNothing);
      expect(find.byKey(const ValueKey('opened-order-active-watermark-A')),
          findsOneWidget);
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
      expect(find.byKey(const ValueKey('opened-order-B')), findsOneWidget);
      ProductionSequenceWarmStore.instance
          .configure(scope: null, foreground: false);
    },
        () => MockClient((request) async {
              if (request.url.path.endsWith('/matches')) {
                expect(request.method, 'POST');
                expect(jsonDecode(request.body)['conditions'], [
                  {
                    'family': 'pechat',
                    'machines': ['apparatus:print:1', 'apparatus:print:2'],
                    'workers': ['w1'],
                    'statuses': ['completed']
                  },
                  {
                    'family': 'laminatsiya',
                    'machines': [],
                    'workers': [],
                    'statuses': ['pending']
                  }
                ]);
              }
              final data = switch (request.url.path) {
                '/v1/mobile/admin/production-maps/order-page' =>
                  reportPage(ids: ['B', 'A']),
                '/v1/mobile/admin/production-maps/production-report/matches' =>
                  {
                    'order_ids': ['A']
                  },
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
    await openEmpty(tester);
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
    await openEmpty(tester);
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
