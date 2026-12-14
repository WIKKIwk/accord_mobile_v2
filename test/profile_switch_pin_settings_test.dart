import 'package:accord_mobile_v2/src/core/localization/app_localizations.dart';
import 'package:accord_mobile_v2/src/core/network/server_endpoint_store.dart';
import 'package:accord_mobile_v2/src/core/security/state/security_controller.dart';
import 'package:accord_mobile_v2/src/core/session/state/app_session.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:accord_mobile_v2/src/features/shared/presentation/profile_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('worker profile settings shows PIN options and saved ERP servers',
      (tester) async {
    SharedPreferences.setMockInitialValues(const <String, Object>{});
    const backup = 'https://saved-erp.example.com';
    final serverStore = ServerEndpointStore.instance;
    await serverStore.load();
    await serverStore.saveEndpoint(backup);
    await AppSession.instance.setSession(
      token: 'token',
      profile: const SessionProfile(
        role: UserRole.aparatchi,
        displayName: 'Saman',
        legalName: 'Saman',
        ref: 'worker-settings-pin',
        phone: '',
        avatarUrl: '',
        capabilities: ['apparatus.queue.read'],
      ),
    );
    await SecurityController.instance.load();
    await tester.binding.setSurfaceSize(const Size(430, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    addTearDown(AppSession.instance.clear);

    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('uz'),
        localizationsDelegates: [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: ProfileScreen(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    await tester.tap(find.byIcon(Icons.tune_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Ilova qulfi PIN-kodi'), findsOneWidget);
    expect(find.text('Profil almashtirish PIN-kodi'), findsOneWidget);
    expect(
      find.text('Faqat ushbu profilga o‘tilayotganda so‘raladi'),
      findsOneWidget,
    );

    final serverAction = find.byKey(const ValueKey('profile-server-settings'));
    expect(
        find.descendant(
            of: serverAction, matching: find.text(serverStore.baseUrl)),
        findsOneWidget);
    await tester.ensureVisible(serverAction);
    await tester.tap(serverAction);
    await tester.pumpAndSettle();
    final backupServer = find.text(backup);
    expect(backupServer, findsOneWidget);
    expect(find.byKey(const ValueKey('add-saved-server')), findsNothing);
    const configured = String.fromEnvironment('MOBILE_API_ALTERNATE_BASE_URLS');
    for (final raw in configured.split(',')) {
      final baseUrl = ServerEndpointStore.normalize(raw);
      if (baseUrl != null) {
        expect(find.byKey(ValueKey('saved-server-$baseUrl')), findsOneWidget);
      }
    }
    Navigator.of(tester.element(backupServer)).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.tune_rounded));
    await tester.pumpAndSettle();

    final disconnectAction = find.text('Sessiyani uzish');
    expect(disconnectAction, findsOneWidget);
    expect(
      find.text('Profil faqat ushbu qurilmadan olib tashlanadi'),
      findsOneWidget,
    );

    await tester.ensureVisible(disconnectAction);
    await tester.tap(disconnectAction);
    await tester.pumpAndSettle();

    expect(
      find.text('Ushbu profil sessiyasini shu qurilmadan uzaymi?'),
      findsOneWidget,
    );
    expect(find.text('Uzish'), findsOneWidget);
  });
}
