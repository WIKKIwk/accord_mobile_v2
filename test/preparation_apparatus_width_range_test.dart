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
  testWidgets('shows and saves both Rezka settings in the apparatus form',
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
      final limit =
          find.widgetWithText(TextFormField, 'Variant uchun maksimal metraj');
      final save = find.widgetWithText(FilledButton, 'Saqlash');
      for (final field in [min, max]) {
        final input =
            find.descendant(of: field, matching: find.byType(TextField));
        expect(tester.widget<TextField>(input).decoration?.suffixText, 'mm');
      }
      expect(tester.widget<TextFormField>(min).initialValue, '');
      expect(tester.widget<TextFormField>(max).initialValue, '1250');
      expect(tester.widget<TextFormField>(limit).initialValue, '0');

      await tester.enterText(min, '2200');
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.text('Eng kichik endan kam'), findsOneWidget);
      expect(saves, 0);

      await tester.enterText(min, '2200,5');
      await tester.enterText(max, '2500');
      await tester.enterText(limit, '40000');
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(saves, 1);
      expect(settings, {
        'mouth_width_min_m': 2.2005,
        'mouth_width_max_m': 2.5,
        'variant_limit_m': 40000,
        'width_rules': [],
      });

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();
      expect(tester.widget<TextFormField>(min).initialValue, '2200.5');
      expect(tester.widget<TextFormField>(max).initialValue, '2500');
      expect(tester.widget<TextFormField>(limit).initialValue, '40000');

      // The previous form could save the millimetre input in the metre fields.
      settings['mouth_width_min_m'] = 2200;
      settings['mouth_width_max_m'] = 2500;
      settings['mouth_width_mm'] = 2500000;
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();
      expect(tester.widget<TextFormField>(min).initialValue, '2200');
      expect(tester.widget<TextFormField>(max).initialValue, '2500');
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(saves, 2);
      expect(settings['mouth_width_min_m'], 2.2);
      expect(settings['mouth_width_max_m'], 2.5);

      final rezka = find.widgetWithText(SwitchListTile, 'Rezka aparat');
      final large =
          find.widgetWithText(DropdownButtonFormField<String>, 'Katta Rezka');
      final small =
          find.widgetWithText(DropdownButtonFormField<String>, 'Kichik Rezka');
      final largeWidth =
          find.widgetWithText(TextFormField, 'Katta Rezka maksimal kirish eni');
      final smallWidth = find.widgetWithText(
          TextFormField, 'Kichik Rezka maksimal kirish eni');
      expect(tester.widget<SwitchListTile>(rezka).value, isFalse);
      expect(largeWidth, findsNothing);
      await tester.ensureVisible(rezka);
      await tester.tap(rezka);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(rezka).value, isTrue);
      expect(settings['rezka_apparatus_enabled'], isTrue);
      expect(saves, 2);
      expect(find.byType(AlertDialog), findsNothing);
      expect(
          tester.getTopLeft(large).dy, lessThan(tester.getTopLeft(limit).dy));
      expect(tester.widget<TextFormField>(smallWidth).initialValue, '1600');

      await tester.ensureVisible(large);
      await tester.tap(large);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rezka A').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(small);
      await tester.tap(small);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rezka B').last);
      await tester.pumpAndSettle();
      await tester.enterText(largeWidth, '2500');
      await tester.enterText(smallWidth, '1601');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.text('Kichik Rezka limiti 1600 mm'), findsOneWidget);
      expect(saves, 2);
      expect(settings['rezka_setup'], isNull);

      await tester.ensureVisible(smallWidth);
      await tester.enterText(smallWidth, '1550');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(saves, 3);
      expect(settings['rezka_setup'], {
        'large': {'apparatus_id': 'rezka-a', 'max_width_mm': 2500},
        'small': {'apparatus_id': 'rezka-b', 'max_width_mm': 1550},
      });

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(rezka).value, isTrue);
      expect(tester.widget<TextFormField>(smallWidth).initialValue, '1550');
      expect(find.text('Rezka A'), findsWidgets);
      expect(find.text('Rezka B'), findsWidgets);
      await tester.ensureVisible(rezka);
      await tester.tap(rezka);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(rezka).value, isFalse);
      expect(settings['rezka_apparatus_enabled'], isFalse);
      expect(largeWidth, findsNothing);
      expect(smallWidth, findsNothing);
    },
        () => MockClient((request) async {
              if (request.url.path == '/v1/mobile/preparation/rezka-machines') {
                expect(request.method, 'GET');
                return http.Response(
                  jsonEncode({
                    'items': [
                      {
                        'id': 'rezka-a',
                        'name': 'Rezka A',
                        'max_width_mm': 2500
                      },
                      {
                        'id': 'rezka-b',
                        'name': 'Rezka B',
                        'max_width_mm': 1600
                      },
                    ],
                  }),
                  200,
                  headers: {'content-type': 'application/json; charset=utf-8'},
                );
              }
              expect(request.url.path,
                  '/v1/mobile/preparation/apparatus-settings');
              if (request.method == 'PUT') {
                saves++;
                settings
                  ..remove('mouth_width_mm')
                  ..addAll((jsonDecode(request.body) as Map)
                      .cast<String, Object?>());
              } else if (request.method == 'PATCH') {
                final patch = jsonDecode(request.body) as Map<String, dynamic>;
                expect(patch.keys.single,
                    isIn(['rezka_apparatus_enabled', 'rezka_setup']));
                settings.addAll(patch);
              }
              final data = request.method != 'GET'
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
