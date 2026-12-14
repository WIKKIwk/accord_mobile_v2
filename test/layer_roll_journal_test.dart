import 'dart:convert';
import 'package:accord_mobile_v2/src/core/localization/app_localizations.dart';
import 'package:accord_mobile_v2/src/core/session/state/app_session.dart';
import 'package:accord_mobile_v2/src/core/test_mode/test_mode_controller.dart';
import 'package:accord_mobile_v2/src/features/material_link/presentation/layer_roll_journal.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
      'laminator sees estimates for the accepted input length without a local roll scan',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await TestModeController.instance.setEnabled(false);
    AppSession.instance.token = 'laminator';
    await http.runWithClient(() async {
      await tester.pumpWidget(const MaterialApp(
        locale: Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate
        ],
        home: Scaffold(
            body: LayerRollJournalButton(
                order: 'a', apparatus: 'lam', stage: 'l', allowWrite: true)),
      ));
      await tester.tap(find.byType(OutlinedButton));
      await tester.pumpAndSettle();
      expect(
          find.text('Finished product estimate for input roll length 9800 m'),
          findsOneWidget);
      expect(find.text('Layer 2 · 177.38 kg'), findsOneWidget);
      expect(find.text('Adhesive 24.5 kg'), findsOneWidget);
      expect(find.text('Total 399.448 kg'), findsOneWidget);
      expect(find.text('Record current counter'), findsNothing);
    },
        () => MockClient((req) async {
              expect(req.method, 'GET');
              return http.Response(
                  jsonEncode({
                    'readings': [],
                    'rolls': [],
                    'mix_estimate': {
                      'kg_per_1000_m': 40.76,
                      'net_order_m': 2453.3857,
                      'production_order_m': 3000,
                      'input_roll': {
                        'meters': 9800,
                        'layers_kg': [197.568, 177.38],
                        'adhesive_kg': 24.5,
                        'total_kg': 399.448
                      }
                    }
                  }),
                  200);
            }));
  });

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
      tester.view.physicalSize = const Size(1200, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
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
        await record('Record current counter', '9125.125');
        expect(find.text('Estimate from measured material proportions'),
            findsOneWidget);
        await record('Finish roll usage', '10125.125');
        expect(find.text('Layer 1 · Total 10000 m'), findsOneWidget);
        expect(find.textContaining('6000 m'), findsOneWidget);
        final kg = second.$1 == 'OPP' ? '144.24' : '201.6';
        expect(find.text('Estimated film weight for recorded meters $kg kg'),
            findsOneWidget);
        expect(posts[2]['checkpoint'], true);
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
              ['s', 1, 'B', 2, 9125125],
              ['s', 1, null, 3, 10125125]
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
                  if (readings.isNotEmpty) {
                    final r = readings.last;
                    final gsm = r['barcode'] == 'A'
                        ? 16.8
                        : (second.$1 == 'PET' ? 25.2 : 10.86);
                    r['estimated_kg'] = (r['used_mm'] as int) * gsm / 1000000;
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
                      'supports_checkpoint': true,
                      if (posts.length >= 3)
                        'mix_estimate': {
                          'kg_per_1000_m': 40.76,
                          'net_order_m': 10000,
                          'production_order_m': 11000,
                        },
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
