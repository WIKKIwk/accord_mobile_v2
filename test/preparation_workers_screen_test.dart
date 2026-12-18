import 'dart:convert';

import 'package:accord_mobile_v2/src/core/api/mobile_api.dart';
import 'package:accord_mobile_v2/src/core/localization/app_localizations.dart';
import 'package:accord_mobile_v2/src/core/session/state/app_session.dart';
import 'package:accord_mobile_v2/src/core/test_mode/test_mode_controller.dart';
import 'package:accord_mobile_v2/src/features/directory/presentation/worker/worker_detail_screen.dart';
import 'package:accord_mobile_v2/src/features/admin/presentation/admin_worker_settings_screen.dart';
import 'package:accord_mobile_v2/src/core/widgets/feedback/top_notice.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:accord_mobile_v2/src/core/widgets/pickers/m3_picker_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('preparation creates a worker and sets up login from the profile',
      (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(430, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({});
    await TestModeController.instance.setEnabled(false);
    AppSession.instance.token = 'token';
    AppSession.instance.profile = const SessionProfile(
      role: UserRole.tayyorlovMasteri,
      displayName: 'Tayyorlov',
      legalName: 'Tayyorlov',
      ref: 'prep-master',
      phone: '',
      avatarUrl: '',
      capabilities: ['preparation.access'],
    );
    addTearDown(() {
      AppSession.instance.token = null;
      AppSession.instance.profile = null;
    });
    Map<String, Object?>? submitted;
    String? apparatus;
    var workerPhone = '';
    String? workerCode;
    String? copiedCode;
    var generations = 0;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copiedCode = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    addTearDown(() =>
        messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    final worker = {
      'id': 'new-worker',
      'name': 'Tayyorlov ishchisi',
      'level': '3 - darajali',
      'phone': '',
    };

    await http.runWithClient(() async {
      await tester.pumpWidget(const MaterialApp(
        locale: Locale('uz'),
        localizationsDelegates: [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: AdminWorkerSettingsScreen.preparation(),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Ishchi topilmadi'), findsOneWidget);
      expect(find.text('Ishchi qo‘shish'), findsNothing);

      await tester.tap(find.byIcon(Icons.add_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Ishchi qo‘shish'), findsOneWidget);
      await tester.tap(find.text('Ishchi qo‘shish'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Master').first);
      await tester.pumpAndSettle();
      expect(find.text('Brigader'), findsNothing);
      expect(find.text('1 - darajali'), findsOneWidget);
      expect(find.text('2 - darajali'), findsOneWidget);
      final picker = find.byType(M3PickerSheet<String>);
      await tester.enterText(
        find.descendant(of: picker, matching: find.byType(TextField)),
        '3',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('3 - darajali'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'Tayyorlov ishchisi');
      await tester.tap(find.widgetWithText(FilledButton, 'Ishchi qo‘shish'));
      await tester.pumpAndSettle();
      expect(submitted?['level'], '3 - darajali');
      expect(submitted?['request_id'], isNotEmpty);
      expect(find.text('Tayyorlov ishchisi'), findsOneWidget);
      dismissTopNotice();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Tayyorlov ishchisi'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('worker-apparatus-picker-new-worker')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Asosiy tayyorlov apparati'), findsOneWidget);
      expect(find.text('Katta rezka №1'), findsOneWidget);
      await tester.enterText(find.byType(SearchBar).last, 'Kichik');
      await tester.pumpAndSettle();
      expect(find.text('Kichik rezka №1'), findsOneWidget);
      await tester.ensureVisible(find.text('Kichik rezka №2'));
      await tester.tap(find.text('Kichik rezka №2'));
      await tester.pumpAndSettle();
      expect(apparatus, 'small');
      expect(find.text('Kichik rezka №2'), findsOneWidget);
      dismissTopNotice();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('worker-apparatus-picker-new-worker')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(SearchBar).last, 'Metalayzer');
      await tester.pumpAndSettle();
      expect(find.text('Metalayzer №1'), findsOneWidget);
      expect(find.text('Metalayzer №2'), findsNothing);
      await tester.tap(find.text('Metalayzer №1'));
      await tester.pumpAndSettle();
      expect(apparatus, 'metalayzer');
      expect(find.text('Metalayzer №1'), findsOneWidget);
      dismissTopNotice();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Profilni ochish'));
      await tester.pumpAndSettle();
      expect(find.byType(WorkerDetailScreen), findsOneWidget);
      expect(find.text('Tayyorlov ishchisi'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('admin-worker-detail-admin-toggle')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Kirish o‘chiq'), findsOneWidget);

      final phoneAction =
          find.byKey(const ValueKey('admin-worker-detail-phone-action'));
      await tester.tap(phoneAction);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('admin-worker-detail-phone-input')),
        '901238822',
      );
      await tester.pumpAndSettle();
      await tester.tap(phoneAction);
      await tester.pumpAndSettle();
      expect(workerPhone, '+998901238822');
      await tester.tap(find.byTooltip('Kirish kodini yaratish'));
      await tester.pumpAndSettle();
      expect(find.text('971234567890'), findsOneWidget);
      expect(find.text('Kirish yoqilgan'), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Profilni ochish'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('admin-worker-detail-admin-toggle')),
      );
      await tester.pumpAndSettle();
      expect(find.text('971234567890'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.content_copy_outlined));
      await tester.pumpAndSettle();
      expect(copiedCode, '971234567890');
      expect(generations, 1);

      await tester.tap(find.text('Kirishni o‘chirish'));
      await tester.pumpAndSettle();
      expect(workerCode, isNotNull);
      await tester.tap(find.text('Tasdiqlash'));
      await tester.pumpAndSettle();
      expect(workerCode, isNull);
      expect(find.text('971234567890'), findsNothing);
      expect(find.text('Kirish o‘chiq'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('+998901238822'), findsWidgets);
      AppSession.instance.revision.value++;
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
        () => MockClient((request) async {
              final path = request.url.path;
              final Object data;
              if (path.endsWith('/apparatus-settings')) {
                data = {
                  'settings': {'worker_required': true}
                };
              } else if (path.endsWith('/workers/new-worker/apparatus')) {
                expect(request.method, 'PATCH');
                final patch = jsonDecode(request.body) as Map;
                expect(patch['apparatus_id'], patch['apparatus'] == 'metalayzer' ? 'm1' : 'small-2');
                apparatus = patch['apparatus'] as String;
                data = {'apparatus': apparatus};
              } else if (path ==
                  '/v1/mobile/preparation/workers/new-worker/login') {
                if (request.method == 'PATCH') {
                  final patch = jsonDecode(request.body) as Map;
                  if (patch['action'] == 'phone') {
                    expect(patch['phone'], '901238822');
                    workerPhone = '+998901238822';
                  } else if (patch['action'] == 'disable') {
                    workerCode = null;
                  } else {
                    expect(patch['action'], 'generate');
                    generations++;
                    workerCode = '971234567890';
                  }
                } else {
                  expect(request.method, 'GET');
                }
                data = {
                  'profile': {
                    ...worker,
                    'phone': workerPhone,
                    'login_enabled': workerCode != null,
                  },
                  if (workerCode != null) 'code': workerCode,
                };
              } else {
                expect(path, '/v1/mobile/preparation/workers');
                if (request.method == 'POST') {
                  submitted =
                      (jsonDecode(request.body) as Map).cast<String, Object?>();
                  data = {'worker': worker};
                } else {
                  data = {
                    'workers': [
                      if (submitted != null) {...worker, 'phone': workerPhone}
                    ],
                    'editable_worker_ids': [
                      if (submitted != null) 'new-worker'
                    ],
                    'login_worker_ids': [if (submitted != null) 'new-worker'],
                    'renameable_worker_ids': [
                      if (submitted != null) 'new-worker'
                    ],
                    'apparatus_by_worker': {
                      if (submitted != null) 'new-worker': apparatus
                    },
                    'rezka_configured': true,
                    'metalayzer_machines': [
                      for (var n = 1; n <= 2; n++)
                        {'stage':'metalayzer', 'name':'Metalayzer №$n',
                         'apparatus_id':'m$n', 'active':n == 1},
                    ],
                    'machine_by_worker': {
                      if (apparatus != null) 'new-worker': apparatus == 'metalayzer' ? 'm1' : 'small-2'
                    },
                    'rezka_machines': [
                      for (final stage in ['large', 'small'])
                        for (var n = 1; n <= 2; n++)
                          {
                            'apparatus_id': '$stage-$n',
                            'stage': stage,
                            'name':
                                '${stage == 'large' ? 'Katta' : 'Kichik'} rezka №$n',
                            'max_width_mm': stage == 'large' ? 2500 : 1400,
                            'active': true,
                            'diameter_enabled': false
                          },
                    ],
                  };
                }
              }
              return http.Response(jsonEncode(data), 200,
                  headers: {'content-type': 'application/json; charset=utf-8'});
            }));
  });

  testWidgets(
      'admin attaches an existing worker from the preparation teams tab', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(430, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({});
    resetMobileApiTestModeWorkerSettingsData();
    await TestModeController.instance.setEnabled(true);
    AppSession.instance.token = 'token';
    AppSession.instance.profile = const SessionProfile(
      role: UserRole.admin,
      displayName: 'Admin',
      legalName: 'Admin',
      ref: 'admin',
      phone: '',
      avatarUrl: '',
      capabilities: ['admin.access'],
    );
    addTearDown(() async {
      AppSession.instance.token = null;
      AppSession.instance.profile = null;
      await TestModeController.instance.setEnabled(false);
    });
    final existing = await MobileApi.instance.adminCreateWorker(
      name: 'Mavjud test ishchisi',
      level: 'Master',
    );
    Map<String, Object?>? assignment;

    await http.runWithClient(() async {
      await tester.pumpWidget(const MaterialApp(
        locale: Locale('uz'),
        localizationsDelegates: [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: AdminWorkerSettingsScreen(),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tayyorlov jamoalari'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ishchini jamoaga biriktirish'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(existing.name));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tayyorlov mas’uli'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Master'));
      await tester.pumpAndSettle();

      expect(assignment, {
        'master_ref': 'prep-master',
        'expected_team_id': null,
        'level': 'Master',
      });
      await tester.tap(find.text('Tayyorlov mas’uli'));
      await tester.pumpAndSettle();
      expect(find.text(existing.name), findsOneWidget);
    },
        () => MockClient((request) async {
              const route = '/v1/mobile/admin/preparation-teams';
              final Object data;
              if (request.method == 'PUT') {
                expect(request.url.path, '$route/workers/${existing.id}');
                assignment =
                    (jsonDecode(request.body) as Map).cast<String, Object?>();
                data = {'ok': true};
              } else {
                expect(request.url.path, route);
                data = {
                  'teams': [
                    if (assignment != null)
                      {'id': 1, 'master_ref': 'prep-master'}
                  ],
                  'masters': [
                    {'id': 'prep-master', 'name': 'Tayyorlov mas’uli'}
                  ],
                  'workers': [
                    if (assignment != null)
                      {
                        'id': existing.id,
                        'name': existing.name,
                        'level': 'Master',
                        'team_id': 1
                      },
                  ],
                };
              }
              return http.Response(jsonEncode(data), 200,
                  headers: {'content-type': 'application/json; charset=utf-8'});
            }));
  });
}
