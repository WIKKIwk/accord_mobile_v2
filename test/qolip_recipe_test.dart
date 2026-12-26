import 'dart:convert';

import 'package:accord_mobile_v2/src/core/api/mobile_api.dart';
import 'package:accord_mobile_v2/src/core/localization/app_localizations.dart';
import 'package:accord_mobile_v2/src/core/session/session_read_scope.dart';
import 'package:accord_mobile_v2/src/core/session/session.dart';
import 'package:accord_mobile_v2/src/core/test_mode/test_mode_controller.dart';
import 'package:accord_mobile_v2/src/features/qolip/presentation/qolip_management_dialogs.dart';
import 'package:accord_mobile_v2/src/features/qolip/qolip_search_matcher.dart';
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

const product = QolipProduct(code: 'P', name: 'Paprika', itemGroup: 'Products');
final identity = {
  'set_id': '950100000111',
  'set_name': 'Chips',
  'set_size': 2,
  'products': [
    {'name': 'Smetana', 'code': 'S', 'color': '#212121'},
    {'name': 'Paprika', 'code': 'P', 'color': '#E53935'},
  ],
};
final set = QolipSharedSet.fromJson({
  'set_id': '950100000111',
  'fingerprint': 'a' * 64,
  'products': identity['products'],
  'members': [
    for (final n in [1, 2])
      {'qolip_code': 'Q-$n', 'color': '#212121', 'size': 40, 'mold': identity}
  ],
});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await TestModeController.instance.setEnabled(false);
    AppSession.instance.token = 'mock';
    AppSession.instance.profile = const SessionProfile(
        role: UserRole.qolipchi,
        displayName: 'M',
        legalName: '',
        ref: 'one',
        avatarUrl: '',
        phone: '');
  });
  tearDown(() {
    AppSession.instance.profile = null;
    AppSession.instance.token = null;
  });

  test('one cell matches every effective name, set name, ID and physical code',
      () {
    final cell = QolipLocationEntry.fromJson(
        {'qolip_code': 'Q-1', 'item_name': 'Smetana', 'mold': identity});
    for (final q in ['Q-1', 'Chips', '950100000111', 'Smetana', 'Paprika']) {
      expect(qolipLocationSearchMatches(q, cell), isTrue, reason: q);
    }
    expect(qolipLocationSearchMatches('Unrelated', cell), isFalse);
    expect(set.recipeFor('S')['Q-1'], '#212121');
    expect(set.recipeFor('P')['Q-1'], '#E53935');
  });

  test('stale scope and unrelated codes never reach the server', () async {
    for (final scope in ['stale', currentSessionReadScope()]) {
      await expectLater(
          MobileApi.instance.saveQolipRecipe(
              set: set,
              product: product,
              colors: {scope == 'stale' ? 'Q-1' : 'OTHER': '#E53935'},
              scope: scope),
          throwsA(isA<MobileApiException>()));
    }
  });

  testWidgets(
      'a partial recipe sends only selected members and keeps the physical color',
      (tester) async {
    List<QolipProduct>? saved;
    var writes = 0;
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(
        locale: const Locale('uz'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
            body: Builder(
                builder: (context) => TextButton(
                    onPressed: () async {
                      saved =
                          await reuseSelectedQolipSet(context, set, product);
                    },
                    child: const Text('Open')))),
      ));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.palette_rounded).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sariq'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('recipe-Q-2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('save-recipe')));
      await tester.pumpAndSettle();
      expect(writes, 1);
      expect(saved!.single.qolipColor, '#FDD835');
      expect(set.members.first.qolipColor, '#212121');
    },
        () => MockClient((r) async {
              writes++;
              expect(r.method, 'PUT');
              expect(r.url.path, '/v1/mobile/qolip/shared-sets');
              final body = jsonDecode(r.body);
              expect(body['previous'], {'Q-1': '#E53935', 'Q-2': '#E53935'});
              expect(body['colors'], {'Q-1': '#FDD835'});
              return http.Response(
                  jsonEncode({
                    'ok': true,
                    'products': [
                      {
                        'qolip_code': 'Q-1',
                        'qolip_set_id': set.id,
                        'code': 'P',
                        'color': '#FDD835'
                      }
                    ]
                  }),
                  200);
            }));
  });
}
