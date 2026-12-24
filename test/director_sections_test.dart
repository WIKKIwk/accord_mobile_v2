import 'dart:convert';
import 'package:accord_mobile_v2/src/core/api/mobile_api.dart';
import 'package:accord_mobile_v2/src/core/session/session.dart';
import 'package:accord_mobile_v2/src/core/session/session_read_scope.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:accord_mobile_v2/src/features/management/presentation/director_menu.dart';
import 'package:accord_mobile_v2/src/features/preparation/presentation/preparation_apparatus_workers_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/localized_test_app.dart';

void login({bool master = false}) {
  AppSession.instance.token = 'test';
  AppSession.instance.profile = SessionProfile.fromJson({
    'role': master ? 'tayyorlov_masteri' : 'director',
    'ref': master ? 'm' : 'd',
    'capabilities': [master ? 'preparation.access' : 'director.access'],
  });
}

http.Response ok(Object data) =>
    http.Response.bytes(utf8.encode(jsonEncode(data)), 200,
        headers: {'content-type': 'application/json; charset=utf-8'});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    login();
  });
  tearDown(() {
    AppSession.instance.token = null;
    AppSession.instance.profile = null;
  });

  testWidgets(
      'Director creates a custom section, assigns a master, locks settings and configures the correct master',
      (t) async {
    Map<String, dynamic>? section;
    final patches = <Map<String, dynamic>>[];
    final requests = <Uri>[];
    Future<void> tap(String title) async {
      final target = find.text(title).first;
      if (find.text(title).evaluate().isEmpty) {
        await t.scrollUntilVisible(find.text(title), 250,
            scrollable: find
                .descendant(
                    of: find.byType(ListView),
                    matching: find.byType(Scrollable))
                .first);
      }
      await t.ensureVisible(target);
      await t.pumpAndSettle();
      await t.tap(target);
      await t.pumpAndSettle();
    }

    await http.runWithClient(() async {
      await t.pumpWidget(const LocalizedTestApp(home: DirectorHomeScreen()));
      await tap('Ishlab chiqarish');
      await tap('Bo‘lim yaratish');
      await t.enterText(find.byType(TextField).first, 'Yangi liniya');
      await tap('Masterlar');
      await tap('Anvar');
      await t.tap(find.byTooltip('Tanlovni saqlash'));
      await t.pumpAndSettle();
      expect(find.text('Anvar'), findsOneWidget);
      await tap('Xomashyolar');
      await tap('Maxsus material');
      final confirm = find.byTooltip('Tanlovni saqlash');
      final close = find.byIcon(Icons.close_rounded);
      expect(t.getCenter(confirm).dx, lessThan(t.getCenter(close).dx));
      await t.enterText(find.byType(EditableText).last, 'cpp');
      await t.pump(const Duration(milliseconds: 250));
      await t.pumpAndSettle();
      await tap('CPP');
      expect(find.text('Xomashyolar (2)'), findsOneWidget);
      await t.tap(confirm);
      await t.pumpAndSettle();
      expect(find.textContaining('Maxsus material, CPP'), findsOneWidget);
      expect(section, isNull);
      await tap('Xomashyolar');
      expect(
          t
              .widgetList<Checkbox>(find.byType(Checkbox))
              .where((c) => c.value == true),
          hasLength(2));
      await t.tap(find.text('CPP').last);
      await t.pumpAndSettle();
      expect(find.text('Xomashyolar (1)'), findsOneWidget);
      await t.tap(close);
      await t.pumpAndSettle();
      expect(find.textContaining('Maxsus material, CPP'), findsOneWidget);
      expect(find.byType(InputChip), findsNothing);
      await tap('Masterlar');
      await t.tap(find.text('Anvar').last);
      await t.tap(find.byTooltip('Tanlovni saqlash'));
      await t.pumpAndSettle();
      expect(find.text('Tanlanmagan'), findsOneWidget);
      await tap('Masterlar');
      await tap('Anvar');
      await t.tap(find.byTooltip('Tanlovni saqlash'));
      await t.pumpAndSettle();
      await tap('Master sozlamalarini bloklash');
      await tap('Saqlash');
      expect(section?['masters'], ['m']);
      expect(section?['locked'], true);
      expect(
          section?['materials'], {'plastic': 'Maxsus material', 'cpp': 'CPP'});
      await tap('Yangi liniya');
      expect(find.text('Anvar'), findsOneWidget);
      await t.tap(find.byTooltip('Bo‘lim sozlamalari'));
      await t.pumpAndSettle();
      await tap('Qo‘shimcha sozlamalar');
      await tap('CPP apparati mavjud');
      expect(patches, [
        {'cpp_apparatus_enabled': true}
      ]);
      expect(requests.length, 2);
      for (final uri in requests) {
        expect(uri.queryParameters, {'master_ref': 'm', 'section_id': 's'});
      }
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      await tap('Arxivlash');
      await t.tap(find.text('Arxivlash').last);
      await t.pumpAndSettle();
      expect(section?['archived'], true);
      expect(find.text('Yangi liniya'), findsNothing);
      await tap('Arxiv');
      await tap('Yangi liniya');
      await tap('Tiklash');
      expect(section?['archived'], false);
    },
        () => MockClient((req) async {
              if (req.url.path.endsWith('/director/sections')) {
                if (req.method == 'POST') {
                  final body = jsonDecode(req.body) as Map<String, dynamic>;
                  expect(
                      body['materials'], unorderedEquals(['plastic', 'cpp']));
                  if (section != null) {
                    expect(body['revision'], section!['revision']);
                  }
                  section = {
                    ...body,
                    'materials': {'plastic': 'Maxsus material', 'cpp': 'CPP'},
                    'revision': (section?['revision'] ?? 0) + 1,
                    'id': 's'
                  };
                  return ok({'saved': true, 'section': section});
                }
                return ok({
                  'items': [if (section != null) section],
                  'masters': [
                    {'id': 'm', 'name': 'Anvar'}
                  ],
                  'materials': {'plastic': 'Maxsus material', 'cpp': 'CPP'}
                });
              }
              if (req.url.path.endsWith('/apparatus-settings')) {
                requests.add(req.url);
                if (req.method == 'PATCH') {
                  patches.add(jsonDecode(req.body));
                  return ok({'ok': true});
                }
                return ok({'settings': {}});
              }
              if (req.url.path.endsWith('/people/staff')) {
                return ok({
                  'items': [
                    {'role': 'tayyorlov_masteri', 'name': 'Anvar', 'id': 'm'}
                  ]
                });
              }
              return ok({'items': []});
            }));
  });

  testWidgets(
      'locked master cannot change settings and cannot submit a director request',
      (t) async {
    final old = currentSessionReadScope();
    login(master: true);
    var calls = 0;
    await http.runWithClient(() async {
      await t.pumpWidget(const LocalizedTestApp(
          home: PreparationApparatusWorkersScreen(additional: true)));
      await t.pumpAndSettle();
      expect(find.text('Sozlamalarni direktor boshqaradi'), findsOneWidget);
      await t.tap(find.text('CPP apparati mavjud'), warnIfMissed: false);
      await t.pumpAndSettle();
      await expectLater(
          MobileApi.instance.saveProductionSection(old, {}), throwsStateError);
      await expectLater(
          MobileApi.instance.savePreparationCppApparatus(true,
              target: (masterRef: 'm', sectionId: 's')),
          throwsStateError);
      expect(calls, 1);
    },
        () => MockClient((req) async {
              calls++;
              expect(req.method, 'GET');
              expect(req.url.queryParameters, isEmpty);
              return ok({
                'settings': {'director_locked': true}
              });
            }));
  });
}
