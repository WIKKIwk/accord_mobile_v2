import 'dart:convert';

import 'package:accord_mobile_v2/src/app/app_router.dart';
import 'package:accord_mobile_v2/src/core/localization/app_localizations.dart';
import 'package:accord_mobile_v2/src/core/session/state/app_session.dart';
import 'package:accord_mobile_v2/src/core/test_mode/test_mode_controller.dart';
import 'package:accord_mobile_v2/src/core/widgets/lists/m3_sequence_list.dart';
import 'package:accord_mobile_v2/src/core/widgets/transfer/transfer_list.dart';
import 'package:accord_mobile_v2/src/core/widgets/transfer/two_pane_transfer.dart';
import 'package:accord_mobile_v2/src/features/preparation/presentation/preparation_work_map_screen.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
      'master keeps the active roll fixed and saves the new pending order',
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
    expect(AppRouter.canOpenRoute(AppRoutes.preparationWorkMap), isTrue);

    final active = _roll(1, 'in_progress');
    final first = _roll(2, 'pending');
    final second = _roll(3, 'pending');
    final legacy = _roll(4, 'pending', hasFormula: false);
    final closed = _roll(5, 'completed');
    var queue = [active, first, second, legacy];
    var version = 'initial';
    final writes = <Map<String, dynamic>>[];
    final historyReads = <String?>[];
    final navigator = GlobalKey<NavigatorState>();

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
        onGenerateRoute: AppRouter.onGenerateRoute,
        home: const SizedBox.shrink(),
      ));
      navigator.currentState!.pushNamed(AppRoutes.preparationWorkMap);
      await tester.pumpAndSettle();
      expect(find.byType(PreparationWorkMapScreen), findsOneWidget);
      expect(find.text('Rulon #1'), findsOneWidget);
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
      expect(tester.getTopLeft(find.text('Rulon #1')).dy,
          lessThan(tester.getTopLeft(find.text('Rulon #3')).dy));
      expect(tester.getTopLeft(find.text('Rulon #3')).dy,
          lessThan(tester.getTopLeft(find.text('Rulon #2')).dy));

      await tester.tap(find.text('Rulon #3'));
      await tester.pumpAndSettle();
      expect(find.text('Buyurtmalar'), findsOneWidget);
      expect(find.textContaining('Vitamin qadoq'), findsOneWidget);
      expect(find.text('Boshlash'), findsNothing);
      Navigator.of(tester.element(find.text('Buyurtmalar'))).pop();
      await tester.pumpAndSettle();

      final tabs = find.byType(TabBar);
      tester.widget<TabBar>(tabs).controller!.animateTo(2);
      await tester.pumpAndSettle();
      expect(find.byType(TwoPaneTransfer), findsOneWidget);
      final source =
          find.byKey(const ValueKey('preparation-roll-move-source-2'));
      final destination =
          find.byKey(const ValueKey('preparation-roll-move-before-3'));
      expect(find.byKey(const ValueKey('preparation-roll-move-source-1')),
          findsNothing);
      final handle = find.descendant(
          of: source, matching: find.byType(TransferDragHandle));
      final origin = tester.getCenter(handle);
      final drop = await tester.startGesture(origin);
      await tester.pump(const Duration(milliseconds: 600));
      await drop.moveTo(Offset(origin.dx, tester.getCenter(destination).dy));
      await tester.pump();
      await drop.up();
      await tester.pumpAndSettle();
      expect(writes.last,
          {'job_id': 2, 'before_id': 3, 'sequence_version': 'next'});
      expect(writes, hasLength(2));

      tester.widget<TabBar>(tabs).controller!.animateTo(3);
      await tester.pumpAndSettle();
      expect(historyReads, [null]);
      expect(find.text('Rulon #5'), findsOneWidget);
      await tester.tap(find.text('Rulon #5'));
      await tester.pumpAndSettle();
      expect(find.text('Amalda ishlab chiqarilgan rulonlar'), findsOneWidget);
      expect(find.text('Jami astatka: 50 m'), findsOneWidget);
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
                  queue = writes.length == 1
                      ? [active, second, first, legacy]
                      : [active, first, second, legacy];
                  version = 'next';
                  return _json({'jobs': queue, 'sequence_version': version});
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
