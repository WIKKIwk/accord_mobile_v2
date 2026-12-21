import 'package:accord_mobile_v2/src/core/localization/app_localizations.dart';
import 'package:accord_mobile_v2/src/core/session/state/app_session.dart';
import 'package:accord_mobile_v2/src/features/preparation/presentation/preparation_screen.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppSession.instance
      ..token = 'preparation-test-token'
      ..profile = const SessionProfile(
        role: UserRole.tayyorlovMasteri,
        ref: 'preparation-test',
        displayName: 'Master',
        legalName: 'Master',
        phone: '',
        avatarUrl: '',
        capabilities: ['preparation.access'],
      );
  });

  tearDown(() {
    AppSession.instance
      ..token = null
      ..profile = null;
  });

  testWidgets('snapshot recovers after the ERP bridge comes back',
      (tester) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    var reads = 0;

    await http.runWithClient(() async {
      await tester.pumpWidget(_app);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();

      expect(reads, 2);
      expect(find.text('ERP bilan aloqa uzildi. Qayta ulanmoqda.'),
          findsOneWidget);

      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();

      expect(reads, 3);
      expect(find.text('Xatolik yuz berdi'), findsNothing);
      expect(find.text('Ombor qoldiqlari'), findsOneWidget);

      await tester.pump(const Duration(seconds: 20));
      expect(reads, 3, reason: 'Recovery stops once the snapshot is loaded.');
    },
        () => MockClient((request) async {
              expectSync(request.method, 'GET');
              expectSync(request.url.path, '/v1/mobile/preparation/snapshot');
              return ++reads <= 2
                  ? http.Response('{"error":"upstream_unavailable"}', 502)
                  : http.Response(
                      '{"assigned_warehouses":["Sex ombori"],"materials":[],"orders":[],"history":[]}',
                      200);
            }));
  });

  testWidgets('a forbidden snapshot does not start automatic recovery',
      (tester) async {
    var reads = 0;
    await http.runWithClient(() async {
      await tester.pumpWidget(_app);
      await tester.pumpAndSettle();
      expect(find.text('forbidden'), findsOneWidget);
      await tester.pump(const Duration(seconds: 20));
      expect(reads, 1);
    },
        () => MockClient((request) async {
              reads++;
              return http.Response('{"error":"forbidden"}', 403);
            }));
  });
}

const _app = MaterialApp(
  locale: Locale('uz'),
  localizationsDelegates: [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  home: PreparationScreen(),
);
