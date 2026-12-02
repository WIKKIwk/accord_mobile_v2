import 'dart:convert';
import 'package:accord_mobile_v2/src/core/localization/app_localizations.dart';
import 'package:accord_mobile_v2/src/core/session/state/app_session.dart';
import 'package:accord_mobile_v2/src/core/test_mode/test_mode_controller.dart';
import 'package:accord_mobile_v2/src/features/material_link/presentation/layer_roll_journal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final sameLayer in [true, false]) {
    testWidgets(
        'Start preserves the normal screen for ${sameLayer ? "identical rolls" : "separate layers"}',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      await TestModeController.instance.setEnabled(false);
      AppSession.instance.token = 'worker-token';
      await http.runWithClient(() async {
        await tester.pumpWidget(MaterialApp(
            home: Builder(
                builder: (context) => TextButton(
                    onPressed: () => showMixedRollJournalAfterStart(context,
                        order: 'order',
                        apparatus: 'station',
                        stage: 's',
                        scanned: {'A', 'B'},
                        isCurrent: () => true),
                    child: const Text('Start')))));
        await tester.tap(find.text('Start'));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
      },
          () => MockClient((_) async => http.Response(
              jsonEncode({
                'can_mount': true,
                'session_id': 's',
                'readings': [],
                'rolls': [
                  {'barcode': 'A', 'material': 'PET', 'micron': 12, 'layer': 1},
                  {
                    'barcode': 'B',
                    'material': sameLayer ? 'PET' : 'OPP',
                    'micron': 12,
                    'layer': sameLayer ? 1 : 2
                  },
                ]
              }),
              200)));
    });
  }
  for (final second in [('PET', 18), ('OPP', 12)]) {
    testWidgets('mount, switch and close PET12 + ${second.$1}${second.$2}',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      await TestModeController.instance.setEnabled(false);
      AppSession.instance.token = 'worker-token';
      final rolls = [
        {'barcode': 'A', 'layer': 1, 'material': 'PET', 'micron': 12},
        {
          'barcode': 'B',
          'layer': 1,
          'material': second.$1,
          'micron': second.$2
        },
      ];
      final readings = <Map<String, dynamic>>[];
      final posts = <Map<String, dynamic>>[];
      await http.runWithClient(() async {
        await tester.pumpWidget(MaterialApp(
            locale: const Locale('en'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate
            ],
            home: Scaffold(
                body: Builder(
                    builder: (context) => TextButton(
                        onPressed: () => showMixedRollJournalAfterStart(context,
                            order: 'order',
                            apparatus: 'apparatus:test:print',
                            stage: 'print',
                            scanned: {'b', 'a'},
                            isCurrent: () => true),
                        child: const Text('Start'))))));
        await tester.tap(find.text('Start'));
        await tester.pumpAndSettle();
        Future<void> record(String button, String meter) async {
          await tester.tap(find.text(button));
          await tester.pumpAndSettle();
          await tester.enterText(find.byType(TextField), meter);
          await tester.pump();
          await tester.tap(find.byType(FilledButton));
          await tester.pumpAndSettle();
        }

        await record('Mount roll · PET 12 µm · A', '125,125');
        await record(
            'Mount roll · ${second.$1} ${second.$2} µm · B', '6125.125');
        await record('Finish roll usage', '10125.125');
        expect(find.text('Layer 1 · Total 10000 m'), findsOneWidget);
        expect(find.textContaining('6000 m'), findsOneWidget);
        expect(find.textContaining('4000 m'), findsOneWidget);
        expect(
            posts.map((p) => [
                  p['session_id'],
                  p['layer'],
                  p['barcode'],
                  p['expected_revision'],
                  p['counter_mm']
                ]),
            [
              ['s', 1, 'A', 0, 125125],
              ['s', 1, 'B', 1, 6125125],
              ['s', 1, null, 2, 10125125]
            ]);
      },
          () => MockClient((request) async {
                expect(request.url.path, '/v1/mobile/layer-roll-readings');
                expect(request.url.queryParameters, {
                  'order_id': 'order',
                  'apparatus': 'apparatus:test:print',
                  'stage_node_id': 'print'
                });
                if (request.method == 'POST') {
                  final mark = jsonDecode(request.body) as Map<String, dynamic>;
                  posts.add(mark);
                  final roll = rolls
                      .where((r) => r['barcode'] == mark['barcode'])
                      .firstOrNull;
                  if (readings.isNotEmpty) {
                    readings.last['used_mm'] = (mark['counter_mm'] as int) -
                        (readings.last['counter_mm'] as int);
                  }
                  readings.add({
                    'stage_node_id': 'print',
                    'session_id': 's',
                    'layer': 1,
                    'revision': readings.length + 1,
                    'counter_mm': mark['counter_mm'],
                    'barcode': mark['barcode'],
                    'material': roll?['material'],
                    'micron': roll?['micron'],
                    'used_mm': null
                  });
                }
                return http.Response(
                    jsonEncode({
                      'session_id': 's',
                      'can_mount': true,
                      'can_close': true,
                      'rolls': rolls,
                      'readings': readings
                    }),
                    200);
              }));
    }, variant: const TargetPlatformVariant({TargetPlatform.linux}));
  }
}
