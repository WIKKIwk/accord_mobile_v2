import 'dart:convert';
import 'dart:typed_data';

import 'package:accord_mobile_v2/src/app/app_router.dart';
import 'package:accord_mobile_v2/src/core/api/mobile_api.dart';
import 'package:accord_mobile_v2/src/core/localization/app_localizations.dart';
import 'package:accord_mobile_v2/src/core/session/session.dart';
import 'package:accord_mobile_v2/src/core/test_mode/test_mode_controller.dart';
import 'package:accord_mobile_v2/src/core/notifications/service/push_messaging_service.dart';
import 'package:accord_mobile_v2/src/features/admin/presentation/admin_push_config_screen.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:file_picker/file_picker.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

final account = {
  'type': 'service_account',
  'project_id': 'demo-project',
  'client_email': 'push@demo-project.iam.gserviceaccount.com',
  'private_key': 'private-test-key'
};

class JsonFilePicker extends FilePicker {
  JsonFilePicker({this.raw, this.name = 'service-account.json'});
  final String? raw;
  final String name;
  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    bool allowCompression = false,
    int compressionQuality = 0,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async {
    expect(type, FileType.custom);
    expect(allowedExtensions, ['json']);
    expect(withData, isTrue);
    final bytes = Uint8List.fromList(utf8.encode(raw ?? jsonEncode(account)));
    return FilePickerResult(
        [PlatformFile(name: name, size: bytes.length, bytes: bytes)]);
  }
}

Map<String, Object?> status(bool ready) => {
      'configured': ready,
      'project_id': ready ? 'demo-project' : '',
      'client_email': ready ? account['client_email'] : '',
      'last_verified_at': ready ? 1 : null
    };
SessionProfile profile(UserRole role) => SessionProfile(
    role: role,
    ref: 'admin-test',
    displayName: 'Admin',
    legalName: '',
    phone: '',
    avatarUrl: '',
    capabilities: const ['admin.settings.read', 'admin.settings.manage']);
Widget app() => MaterialApp(
      locale: const Locale('uz'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate
      ],
      home: AdminPushConfigScreen(
          deviceTokenProvider: () async => 'this-phone-token'),
    );

Future<void> pumpApp(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(1000, 2200));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(app());
}

Future<void> tap(WidgetTester tester, String key) async {
  final button = find.byKey(ValueKey(key));
  await tester.scrollUntilVisible(button, 200,
      scrollable: find.byType(Scrollable).first);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await TestModeController.instance.setEnabled(false);
    AppSession.instance.token = 'admin-token';
    AppSession.instance.profile = profile(UserRole.admin);
    PushMessagingService.instance.deviceStatus.value = 'device_not_checked';
    PushMessagingService.instance.deviceErrorDetail.value = null;
  });
  tearDown(() async {
    AppSession.instance.token = null;
    AppSession.instance.profile = null;
  });

  testWidgets(
      'admin saves JSON, sees only metadata, checks and tests current device',
      (tester) async {
    final requests = <http.Request>[];
    await http.runWithClient(() async {
      await pumpApp(tester);
      await tester.pumpAndSettle();
      expect(find.text('Server: Firebase hali sozlanmagan'), findsOneWidget);
      expect(
          tester
              .widget<OutlinedButton>(
                  find.byKey(const ValueKey('push-config-test')))
              .onPressed,
          isNull);
      await tester.enterText(
          find.byKey(const ValueKey('push-config-json')), jsonEncode(account));
      await tap(tester, 'push-config-save');
      expect(find.text('Server: Firebase kaliti saqlangan'), findsOneWidget);
      expect(
          tester
              .widget<TextField>(find.byKey(const ValueKey('push-config-json')))
              .controller!
              .text,
          isEmpty);
      expect(find.textContaining('Serverga darhol qo‘llandi'), findsOneWidget);
      await tap(tester, 'push-config-check');
      await tap(tester, 'push-config-test');
      expect(
          find.textContaining('FCM tomonidan qabul qilindi'), findsOneWidget);
      final saved = requests.singleWhere((r) => r.method == 'PUT');
      expect(jsonDecode(saved.body)['service_account'], account);
      final test = requests.singleWhere((r) => r.url.path.endsWith('/test'));
      expect(jsonDecode(test.body), {'token': 'this-phone-token'});
      expect(
          requests
              .every((r) => r.headers['authorization'] == 'Bearer admin-token'),
          isTrue);
    },
        () => MockClient((r) async {
              requests.add(r);
              if (r.url.path.endsWith('/test')) {
                return http.Response('{"ok":true,"accepted_by_fcm":true}', 200);
              }
              return http.Response(jsonEncode(status(r.method != 'GET')), 200);
            }));
  });

  testWidgets('a device token cannot be saved as service-account JSON',
      (tester) async {
    var mutations = 0;
    await http.runWithClient(() async {
      await pumpApp(tester);
      await tester.pumpAndSettle();
      await tester.enterText(
          find.byKey(const ValueKey('push-config-json')), 'fcm-device-token');
      await tap(tester, 'push-config-save');
      expect(
          find.textContaining('To‘g‘ri service-account JSON'), findsOneWidget);
      expect(mutations, 0);
    },
        () => MockClient((r) async {
              if (r.method != 'GET') mutations++;
              return http.Response(jsonEncode(status(false)), 200);
            }));
  });

  testWidgets('admin uploads a JSON file and saves its credentials',
      (tester) async {
    FilePicker.platform = JsonFilePicker();
    Map<String, dynamic>? uploaded;
    await http.runWithClient(() async {
      await pumpApp(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.text('JSON faylni tanlash'));
      await tester.pumpAndSettle();
      expect(find.text('service-account.json'), findsOneWidget);
      expect(uploaded, isNull);
      await tap(tester, 'push-config-save');
      expect(uploaded?['service_account'], account);
      expect(find.text('service-account.json'), findsNothing);
      expect(find.textContaining('Serverga darhol qo‘llandi'), findsOneWidget);
    },
        () => MockClient((request) async {
              if (request.method == 'PUT') {
                uploaded = jsonDecode(request.body) as Map<String, dynamic>;
              }
              return http.Response(
                  jsonEncode(status(request.method == 'PUT')), 200);
            }));
  });

  testWidgets('a failed save keeps the previous status and lets admin retry',
      (tester) async {
    await http.runWithClient(() async {
      await pumpApp(tester);
      await tester.pumpAndSettle();
      await tester.enterText(
          find.byKey(const ValueKey('push-config-json')), jsonEncode(account));
      await tap(tester, 'push-config-save');
      expect(find.byKey(const ValueKey('push-config-error')), findsOneWidget);
      await tester.drag(find.byType(ListView), const Offset(0, 900));
      await tester.pumpAndSettle();
      expect(find.text('Server: Firebase kaliti saqlangan'), findsOneWidget);
      expect(
          tester
              .widget<TextField>(find.byKey(const ValueKey('push-config-json')))
              .controller!
              .text,
          contains('private-test-key'));
      expect(find.textContaining('Serverga darhol qo‘llandi'), findsNothing);
    },
        () => MockClient((r) async => r.method == 'GET'
            ? http.Response(jsonEncode(status(true)), 200)
            : http.Response('{"error":"push_config_google_rejected"}', 502)));
  });

  testWidgets('non-admin cannot open configuration or fetch secrets',
      (tester) async {
    AppSession.instance.profile = profile(UserRole.aparatchi);
    expect(AppRouter.canOpenRoute(AppRoutes.adminPushConfig), isFalse);
    await http.runWithClient(() async {
      await pumpApp(tester);
      await tester.pumpAndSettle();
      expect(find.text('Bu sahifa faqat admin uchun'), findsOneWidget);
      expect(find.byKey(const ValueKey('push-config-json')), findsNothing);
    },
        () => MockClient(
            (_) async => throw StateError('must not request configuration')));
  });

  testWidgets(
      'verified server never reports that an unconfigured phone is ready',
      (tester) async {
    PushMessagingService.instance.deviceStatus.value =
        'push_config_client_missing';
    await http.runWithClient(() async {
      await pumpApp(tester);
      await tester.pumpAndSettle();
      expect(find.text('Server: Firebase kaliti saqlangan'), findsOneWidget);
      expect(find.text('Shu telefonning holati'), findsOneWidget);
      final device =
          tester.widget<Text>(find.byKey(const ValueKey('push-device-status')));
      expect(device.data, contains('Firebase fayli serverga yuklanmagan'));
      expect(device.data, isNot(contains('tokeni serverga ulandi')));
    },
        () => MockClient(
            (_) async => http.Response(jsonEncode(status(true)), 200)));
  });

  testWidgets('shows Apple registration failure separately from server status',
      (tester) async {
    PushMessagingService.instance.deviceStatus.value =
        'push_config_apns_entitlement_missing';
    PushMessagingService.instance.deviceErrorDetail.value =
        'NSCocoaErrorDomain (3000): No valid aps-environment entitlement';
    await http.runWithClient(() async {
      await pumpApp(tester);
      await tester.pumpAndSettle();
      expect(find.text('Server: Firebase kaliti saqlangan'), findsOneWidget);
      final device =
          tester.widget<Text>(find.byKey(const ValueKey('push-device-status')));
      expect(device.data, contains('Push Notifications huquqi yo‘q'));
      expect(find.textContaining('NSCocoaErrorDomain (3000)'), findsOneWidget);
    },
        () => MockClient(
            (_) async => http.Response(jsonEncode(status(true)), 200)));
  });

  testWidgets('clears an APNs test error after late device registration',
      (tester) async {
    PushMessagingService.instance.deviceStatus.value =
        'push_config_apns_unavailable';
    await http.runWithClient(() async {
      await pumpApp(tester);
      await tester.pumpAndSettle();
      await tap(tester, 'push-config-test');
      expect(find.textContaining('Apple push ro‘yxatidan javob'),
          findsAtLeastNWidgets(1));
      PushMessagingService.instance.deviceStatus.value = 'device_registered';
      await tester.pumpAndSettle();
      expect(find.textContaining('Apple push ro‘yxatidan javob'), findsNothing);
    }, () => MockClient((request) async {
          if (request.url.path.endsWith('/test')) {
            return http.Response(
                jsonEncode({'error': 'push_config_apns_unavailable'}), 409);
          }
          return http.Response(jsonEncode(status(true)), 200);
        }));
  });

  testWidgets('admin saves Android client options from the same settings page',
      (tester) async {
    final androidFile = {
      'project_info': {'project_id': 'demo-project', 'project_number': '123'},
      'client': [
        {
          'client_info': {
            'mobilesdk_app_id': '1:123:android:abc',
            'android_client_info': {
              'package_name': 'com.example.accord_mobile_v2'
            }
          },
          'api_key': [
            {'current_key': 'AIzaPublicKey'}
          ]
        }
      ]
    };
    FilePicker.platform = JsonFilePicker(
        raw: jsonEncode(androidFile), name: 'google-services.json');
    Map<String, dynamic>? saved;
    await http.runWithClient(() async {
      await pumpApp(tester);
      await tester.pumpAndSettle();
      await tap(tester, 'push-config-android');
      expect(saved?['platform'], 'android');
      expect(saved?['config']['project_id'], 'demo-project');
      expect(saved?['config'].containsKey('private_key'), isFalse);
      expect(find.text('Ilova konfiguratsiyasi saqlangan'), findsOneWidget);
    },
        () => MockClient((request) async {
              final result = status(true);
              if (request.method == 'PUT') {
                expect(request.url.path, '/v1/mobile/admin/push-config/mobile');
                saved = jsonDecode(request.body) as Map<String, dynamic>;
                result['mobile'] = {'android': saved!['config'], 'ios': null};
              }
              return http.Response(jsonEncode(result), 200);
            }));
  });

  test('test mode cannot upload credentials or send a real test', () async {
    await TestModeController.instance.setEnabled(true);
    await http.runWithClient(() async {
      for (final action in <Future<dynamic> Function()>[
        () => MobileApi.instance.adminPushConfig(),
        () => MobileApi.instance.saveAdminPushConfig(account),
        () => MobileApi.instance.checkAdminPushConfig(),
        () => MobileApi.instance.testAdminPushConfig('token'),
      ]) {
        await expectLater(
            action(),
            throwsA(isA<MobileApiException>()
                .having((e) => e.code, 'code', 'push_config_test_mode')));
      }
    }, () => MockClient((_) async => throw StateError('must not send')));
  });
}
