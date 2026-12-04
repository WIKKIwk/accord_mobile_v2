import 'dart:convert';

import 'package:accord_mobile_v2/src/core/localization/app_localizations.dart';
import 'package:accord_mobile_v2/src/core/session/state/app_session.dart';
import 'package:accord_mobile_v2/src/features/preparation/presentation/preparation_apparatus_workers_screen.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('saves an ordered apparatus width range in meters',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 900));
    SharedPreferences.setMockInitialValues({});
    AppSession.instance.token = 'token';
    AppSession.instance.profile = const SessionProfile(
      role: UserRole.tayyorlovMasteri,
      displayName: 'Master',
      legalName: 'Master',
      ref: 'preparation-master',
      phone: '',
      avatarUrl: '',
      capabilities: ['preparation.access'],
    );
    addTearDown(() async {
      AppSession.instance.token = null;
      AppSession.instance.profile = null;
      await tester.binding.setSurfaceSize(null);
    });

    var settings = <String, Object?>{'mouth_width_mm': 1250, 'width_rules': []};
    var saves = 0;
    const app = MaterialApp(
      locale: Locale('uz'),
      localizationsDelegates: [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: PreparationApparatusWorkersScreen(),
    );

    await http.runWithClient(() async {
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();
      final min = find.widgetWithText(TextFormField, 'Eng kichik en');
      final max = find.widgetWithText(TextFormField, 'Eng katta en');
      final save = find.widgetWithText(FilledButton, 'Saqlash');
      expect(tester.widget<TextFormField>(min).initialValue, '');
      expect(tester.widget<TextFormField>(max).initialValue, '1.25');

      await tester.enterText(min, '1.5');
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.text('Eng kichik endan kam'), findsOneWidget);
      expect(saves, 0);

      await tester.enterText(min, '0,85');
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(saves, 1);
      expect(settings, {
        'mouth_width_min_m': 0.85,
        'mouth_width_max_m': 1.25,
        'width_rules': [],
      });

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();
      expect(tester.widget<TextFormField>(min).initialValue, '0.85');
      expect(tester.widget<TextFormField>(max).initialValue, '1.25');
    },
        () => MockClient((request) async {
              expect(request.url.path,
                  '/v1/mobile/preparation/apparatus-settings');
              if (request.method == 'PUT') {
                saves++;
                settings =
                    (jsonDecode(request.body) as Map).cast<String, Object?>();
              }
              final data = request.method == 'PUT'
                  ? {'ok': true}
                  : {'settings': settings};
              return http.Response(
                jsonEncode(data),
                200,
                headers: {'content-type': 'application/json; charset=utf-8'},
              );
            }));
  });
}
