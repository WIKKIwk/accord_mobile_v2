import 'dart:convert';

import 'package:accord_mobile_v2/src/core/localization/app_localizations.dart';
import 'package:accord_mobile_v2/src/core/session/state/app_session.dart';
import 'package:accord_mobile_v2/src/core/widgets/buttons/app_action_button_styles.dart';
import 'package:accord_mobile_v2/src/core/widgets/lists/catalog_list_row.dart';
import 'package:accord_mobile_v2/src/features/preparation/presentation/preparation_apparatus_workers_screen.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
      'separates global switches and maintains individual rezka machines',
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

    Future<void> selectMode(String id, String label) async {
      final option = find.descendant(
        of: find.byKey(ValueKey('queue-policy-$id')),
        matching: find.text(label),
      );
      await tester.ensureVisible(option);
      await tester.pumpAndSettle();
      await tester.tap(option);
      await tester.pumpAndSettle();
    }

    Future<void> open(Finder item) async {
      await tester.ensureVisible(item);
      await tester.tap(item);
      await tester.pumpAndSettle();
    }

    Future<void> back() async {
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }

    final mainPage = find.text('Asosiy tayyorlov');
    final table = find.text('Mikron bo‘yicha maksimal rulon metraji');
    final settings = <String, Object?>{
      'mouth_width_mm': 1250,
      'roll_limits': [{'micron': 30, 'max_metres': 12000}],
      'width_rules': []
    };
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
          find.byKey(const ValueKey('preparation-variant-limit-field'));
      final save = find.widgetWithText(FilledButton, 'Saqlash');
      expect(min, findsNothing);
      expect(table, findsNothing);
      await open(mainPage);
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

      await open(table);
      final microns = find.widgetWithText(TextFormField, 'Qalinlik');
      final lengths = find.widgetWithText(TextFormField, 'Maksimal metraj');
      expect(tester.widget<TextFormField>(lengths).initialValue, '12000');
      await open(find.text('Mikron qo‘shish'));
      await tester.enterText(microns.last, '30');
      await tester.enterText(lengths.last, '0');
      await open(find.text('Qo‘llash'));
      expect(find.text('Mikron takrorlangan'), findsNWidgets(2));
      expect(find.text('Musbat son kiriting'), findsOneWidget);
      await tester.enterText(microns.last, '25');
      await tester.enterText(lengths.last, '12300');
      await open(find.text('Qo‘llash'));
      expect(find.text('O‘zgarishlarni saqlang'), findsOneWidget);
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
        'roll_limits': [
          {'micron': 25, 'max_metres': 12300},
          {'micron': 30, 'max_metres': 12000},
        ],
        'width_rules': [],
      });

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();
      await open(mainPage);
      expect(tester.widget<TextFormField>(min).initialValue, '2200.5');
      expect(tester.widget<TextFormField>(max).initialValue, '2500');
      expect(tester.widget<TextFormField>(limit).initialValue, '40000');

      await open(table);
      expect(tester.widget<TextFormField>(lengths.first).initialValue, '12300');
      await open(find.byTooltip('Qatorni o‘chirish').first);
      await back();
      expect(find.text('2 ta mikron'), findsOneWidget);

      // The previous form could save the millimetre input in the metre fields.
      settings['mouth_width_min_m'] = 2200;
      settings['mouth_width_max_m'] = 2500;
      settings['mouth_width_mm'] = 2500000;
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();
      await open(mainPage);
      expect(tester.widget<TextFormField>(min).initialValue, '2200');
      expect(tester.widget<TextFormField>(max).initialValue, '2500');
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(saves, 2);
      expect(settings['mouth_width_min_m'], 2.2);
      expect(settings['mouth_width_max_m'], 2.5);

      Future<void> openSettings({bool additional = false}) async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(MaterialApp(
          locale: app.locale,
          localizationsDelegates: app.localizationsDelegates,
          supportedLocales: app.supportedLocales,
          home: PreparationApparatusWorkersScreen(additional: additional),
        ));
        await tester.pumpAndSettle();
      }

      final rezka =
          find.widgetWithText(SwitchListTile, 'Rezka apparatlari mavjud');
      expect(rezka, findsNothing);
      await openSettings(additional: true);
      expect(find.text('Ishchi talab qilinadi'), findsOneWidget);
      expect(min, findsNothing);
      final largeWidth = find.widgetWithText(TextFormField, 'Katta Rezka');
      final smallWidth = find.widgetWithText(TextFormField, 'Kichik Rezka');
      expect(tester.widget<SwitchListTile>(rezka).value, isFalse);
      expect(largeWidth, findsNothing);
      await tester.ensureVisible(rezka);
      await tester.tap(rezka);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(rezka).value, isTrue);
      expect(settings['rezka_apparatus_enabled'], isTrue);
      await openSettings();
      expect(find.text('Ishchi talab qilinadi'), findsNothing);
      expect(saves, 2);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(DropdownButtonFormField<String>), findsNothing);
      await open(find.text('Rezka apparatlarini sozlash'));
      expect(limit, findsNothing);
      expect(tester.widget<TextFormField>(smallWidth).initialValue, '1600');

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
      expect(saves, 2);
      expect(settings['rezka_setup'], {
        'large': {'max_width_mm': 2500},
        'small': {'max_width_mm': 1550},
      });

      expect(find.byKey(const ValueKey('small')), findsOneWidget);
      expect(
        find.ancestor(
          of: find.text('Asosiy tayyorlov'),
          matching: find.byType(CatalogListRow),
        ),
        findsOneWidget,
      );
      expect(find.byType(CatalogListRow), findsNWidgets(3));
      expect(find.byType(AppPillTonalButton), findsOneWidget);
      await tester.tap(find.text('Apparat qo‘shish'));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsOneWidget);
      final diameter =
          find.widgetWithText(SwitchListTile, 'Rulon diametri (mm)');
      expect(tester.widget<SwitchListTile>(diameter).value, isFalse);
      await tester.tap(diameter);
      await tester.pumpAndSettle();
      await tester.enterText(
          find.widgetWithText(TextFormField, 'Maksimal kirish eni'), '1200');
      await tester.tap(save.last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('second')));
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(diameter).value, isTrue);
      expect(find.byKey(const ValueKey('queue-policy-second')), findsOneWidget);
      await tester.tap(find.text('Faol'));
      await tester.pumpAndSettle();
      await tester.tap(save.last);
      await tester.pumpAndSettle();
      expect(find.textContaining('Nofaol'), findsOneWidget);
      expect(find.byKey(const ValueKey('queue-policy-second')), findsNothing);
      await open(find.byKey(const ValueKey('small')));
      await selectMode('small', 'Ketma-ket');
      await back();
      expect(settings['queue_policies'], {'small': 'strict_sequence'});
      expect(find.byKey(const ValueKey('small')), findsOneWidget);
      await openSettings(additional: true);
      await tester.ensureVisible(rezka);
      await tester.tap(rezka);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(rezka).value, isFalse);
      expect(settings['rezka_apparatus_enabled'], isFalse);
      expect(largeWidth, findsNothing);
      expect(smallWidth, findsNothing);

      final cpp = find.widgetWithText(SwitchListTile, 'CPP apparati mavjud');
      expect(tester.widget<SwitchListTile>(cpp).value, isFalse);
      await tester.ensureVisible(cpp);
      await tester.tap(cpp);
      await tester.pumpAndSettle();
      expect(settings['cpp_apparatus_enabled'], isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
      await openSettings(additional: true);
      expect(tester.widget<SwitchListTile>(cpp).value, isTrue);
      await tester.ensureVisible(cpp);
      await tester.tap(cpp);
      await tester.pumpAndSettle();
      expect(settings['cpp_apparatus_enabled'], isFalse);
      await openSettings();
      final addMetal = find.text('Apparat qo‘shish');
      await tester.ensureVisible(addMetal);
      await tester.tap(addMetal);
      await tester.pumpAndSettle();
      expect(diameter, findsNothing);
      expect(find.text('Maksimal kirish eni'), findsNothing);
      await tester.tap(save.last);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('metal-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('queue-policy-small')), findsNothing);
      await open(mainPage);
      await selectMode('preparation', 'Erkin');
      await back();
      await open(find.byKey(const ValueKey('metal-1')));
      await selectMode('metal-1', 'Ketma-ket');
      expect(settings['queue_policies'], {
        'small': 'strict_sequence',
        'preparation': 'free_pick',
        'metal-1': 'strict_sequence',
      });
      await tester.pumpWidget(const SizedBox.shrink());
      await openSettings();
      await open(find.byKey(const ValueKey('metal-1')));
      await selectMode('metal-1', 'Erkin');
      expect((settings['queue_policies'] as Map)['metal-1'], 'free_pick');
      expect(settings['rezka_apparatus_enabled'], isFalse);
    },
        () => MockClient((request) async {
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
                expect(
                    patch.keys.single,
                    isIn([
                      'queue_policy',
                      'rezka_apparatus_enabled',
                      'rezka_setup',
                      'rezka_machine',
                      'metalayzer_machine',
                      'cpp_apparatus_enabled'
                    ]));
                if (patch['rezka_setup'] case final Map setup) {
                  settings['rezka_machines'] = [
                    for (final stage in ['large', 'small'])
                      <String, dynamic>{
                        'stage': stage,
                        'apparatus_id': stage,
                        'name': stage == 'large'
                            ? 'Katta rezka №1'
                            : 'Kichik rezka №1',
                        'max_width_mm': setup[stage]['max_width_mm'],
                        'active': true,
                        'diameter_enabled': false,
                      },
                  ];
                }
                if (patch['queue_policy'] case final Map change) {
                  final policies = settings['queue_policies'] as Map? ?? {};
                  final id = change['apparatus_id'];
                  expect(change['expected'], policies[id] ??
                      (id == 'preparation' ? 'strict_sequence' : 'free_pick'));
                  settings['queue_policies'] = {...policies, id: change['policy']};
                } else if (patch['metalayzer_machine'] case final Map machine) {
                  expect(machine, {
                    'stage': 'metalayzer', 'active': true, 'name': 'Metalayzer №1',
                  });
                  settings['metalayzer_machines'] = [
                    {...machine, 'apparatus_id': 'metal-1'},
                  ];
                } else if (patch['rezka_machine']
                    case final Map<String, dynamic> machine) {
                  final rows = settings['rezka_machines'] as List;
                  if (machine.containsKey('apparatus_id')) {
                    expect(machine['apparatus_id'], 'second');
                    rows.last = machine;
                  } else {
                    expect(machine['stage'], 'small');
                    expect(machine['max_width_mm'], 1200);
                    rows.add({...machine, 'apparatus_id': 'second'});
                  }
                } else {
                  settings.addAll(patch);
                }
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
