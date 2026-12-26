import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:accord_mobile_v2/src/core/api/mobile_api.dart';
import 'package:accord_mobile_v2/src/core/localization/app_localizations.dart';
import 'package:accord_mobile_v2/src/core/network/server_endpoint_store.dart';
import 'package:accord_mobile_v2/src/core/session/session.dart';
import 'package:accord_mobile_v2/src/core/test_mode/test_mode_controller.dart';
import 'package:accord_mobile_v2/src/features/admin/presentation/admin_server_monitor_screen.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FilePicker extends FilePicker {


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
    return FilePickerResult([
      PlatformFile(name: 'mini.accord-backup.tar.gz', size: 2, bytes: Uint8List(2)),
    ]);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ServerEndpointStore.instance.load();
    await ServerEndpointStore.instance.clearOverride();
    resetMobileApiTestModeData();
    await TestModeController.instance.setEnabled(true);
    AppSession.instance.token = 'token';
    AppSession.instance.profile = const SessionProfile(
      role: UserRole.admin,
      displayName: 'Admin',
      legalName: 'Admin',
      ref: 'admin',
      phone: '',
      avatarUrl: '',
    );
  });

  tearDown(() async {
    AppSession.instance.token = null;
    AppSession.instance.profile = null;
    resetMobileApiTestModeData();
    await TestModeController.instance.setEnabled(false);
  });

  testWidgets('archive picker explains full restore before sending any bytes', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    FilePicker.platform = _FilePicker();
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(useMaterial3: true),
        locale: const Locale('uz'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: const AdminServerMonitorScreen(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final button = find.byKey(const ValueKey('server-backup-import'));
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.textContaining('mini.accord-backup.tar.gz'), findsOneWidget);
    expect(find.textContaining('kalitlar va ERP dasturi'), findsOneWidget);
    expect(find.byKey(const ValueKey('server-backup-import-confirm')), findsOneWidget);
    Navigator.of(tester.element(find.byType(AlertDialog))).pop(false);
    await tester.pumpAndSettle();
    expect((await MobileApi.instance.adminServerMonitor()).backups.snapshotCount, 1);
  });

  testWidgets('backup day cells expose ready and empty day actions', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(useMaterial3: true),
        locale: const Locale('uz'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: const AdminServerMonitorScreen(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final today = DateTime.now();
    final todayKey = ValueKey(
      'server-backup-day-${today.year}-${today.month}-${today.day}',
    );
    expect(find.byKey(todayKey), findsOneWidget);

    tester.widget<InkWell>(find.byKey(todayKey)).onTap?.call();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Backupni yuklab olish'), findsOneWidget);
    expect(find.text('Bugun yana backup olish'), findsOneWidget);
    Navigator.of(tester.element(find.text('Backupni yuklab olish'))).pop();
    await tester.pump(const Duration(milliseconds: 300));

    final yesterday = today.subtract(const Duration(days: 1));
    final yesterdayKey = ValueKey(
      'server-backup-day-${yesterday.year}-${yesterday.month}-${yesterday.day}',
    );
    tester.widget<InkWell>(find.byKey(yesterdayKey)).onTap?.call();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Bu kun uchun backup yo‘q'), findsOneWidget);
    expect(find.byKey(const ValueKey('server-backup-start-confirm')),
        findsNothing);
  });

  testWidgets('endpoint field opens the saved server switcher', (tester) async {
    await ServerEndpointStore.instance.saveEndpoint(
      'https://erp-two.example.com',
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(useMaterial3: true),
        locale: const Locale('uz'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: const AdminServerMonitorScreen(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final endpointField = find.byKey(const ValueKey('server-endpoint-input'));
    await tester.scrollUntilVisible(
      endpointField,
      400,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(
      endpointField,
    );
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('Saqlangan serverlar'), findsOneWidget);
    expect(find.text('https://erp-two.example.com'), findsOneWidget);
    const configured = String.fromEnvironment('MOBILE_API_ALTERNATE_BASE_URLS');
    for (final raw in configured.split(',')) {
      final baseUrl = ServerEndpointStore.normalize(raw);
      if (baseUrl != null) {
        expect(find.byKey(ValueKey('saved-server-$baseUrl')), findsOneWidget);
      }
    }
    Navigator.of(tester.element(find.text('Saqlangan serverlar'))).pop();
    await tester.pump(const Duration(milliseconds: 300));
  });
}
