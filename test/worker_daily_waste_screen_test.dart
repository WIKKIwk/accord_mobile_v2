import 'dart:convert';

import 'package:accord_mobile_v2/src/app/app_router.dart';
import 'package:accord_mobile_v2/src/core/localization/app_localizations.dart';
import 'package:accord_mobile_v2/src/core/session/state/app_session.dart';
import 'package:accord_mobile_v2/src/core/test_mode/test_mode_controller.dart';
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
  for (final (role, unit, totalLabel, quantity, reference) in [
    (UserRole.aparatchi, 'kg', 'Jami chiqindi', 8.5, 'zakaz-0126'),
    (UserRole.tayyorlovIshchisi, 'm', 'Jami astatka', 120.0, 'Rulon #3'),
  ]) {
    testWidgets('daily waste for ${role.name}', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await TestModeController.instance.setEnabled(false);
      final session = AppSession.instance
        ..token = 'worker-token'
        ..profile = SessionProfile(
          role: role,
          ref: 'worker',
          displayName: 'Ishchi',
          legalName: 'Ishchi',
          phone: '',
          avatarUrl: '',
          capabilities: const ['apparatus.queue.read'],
        );
      addTearDown(() {
        session.token = null;
        session.profile = null;
      });

      final requests = <Uri>[];
      await http.runWithClient(() async {
        expect(AppRouter.canOpenRoute(AppRoutes.workerDailyWaste), isTrue);
        await tester.pumpWidget(MaterialApp(
          initialRoute: AppRoutes.workerDailyWaste,
          onGenerateInitialRoutes: (route) => [
            AppRouter.onGenerateRoute(RouteSettings(name: route)),
          ],
          onGenerateRoute: AppRouter.onGenerateRoute,
          locale: const Locale('uz'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
        ));
        await tester.pumpAndSettle();
        expect(find.text('Kunlik chiqindi'), findsOneWidget);
        expect(find.text(totalLabel), findsOneWidget);
        expect(find.text(reference), findsOneWidget);
        expect(find.text('13:00 · Hisobot'), findsOneWidget);
        expect(
            find.text(
                '${quantity.toStringAsFixed(quantity == 120 ? 0 : 1)} $unit'),
            findsNWidgets(2));
        expect(requests.single.path, '/v1/mobile/waste/daily');
        expect(requests.single.queryParameters.keys, ['date']);
        await tester.pumpWidget(const SizedBox.shrink());
      },
          () => MockClient((request) async {
                requests.add(request.url);
                return http.Response(
                  jsonEncode({
                    'unit': unit,
                    'entries': [
                      {
                        'reference': reference,
                        'detail': null,
                        'reason': 'Hisobot',
                        'quantity': quantity,
                        'recorded_at': DateTime.utc(2026, 12, 9, 8)
                                .millisecondsSinceEpoch ~/
                            1000,
                      },
                    ],
                  }),
                  200,
                  headers: {'content-type': 'application/json; charset=utf-8'},
                );
              }));
    });
  }
}
