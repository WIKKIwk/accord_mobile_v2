import 'dart:convert';

import 'package:accord_mobile_v2/src/core/localization/app_localizations.dart';
import 'package:accord_mobile_v2/src/core/session/state/app_session.dart';
import 'package:accord_mobile_v2/src/features/preparation/presentation/preparation_cutting_edit_screen.dart';
import 'package:accord_mobile_v2/src/features/preparation/presentation/preparation_work_map_screen.dart';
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
  testWidgets(
      'master edits the saved plan in place and running rolls stay read-only',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(480, 1240));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({});
    final session = AppSession.instance
      ..token = 'master-token'
      ..profile = const SessionProfile(
        role: UserRole.tayyorlovMasteri,
        ref: 'prep-master',
        displayName: 'Master',
        legalName: 'Master',
        phone: '',
        avatarUrl: '',
        capabilities: ['preparation.access'],
      );
    addTearDown(() {
      session.token = null;
      session.profile = null;
    });
    final active = _job(1, 'in_progress');
    var pending = _job(2, 'pending');
    final writes = <Map<String, dynamic>>[];

    await http.runWithClient(() async {
      await tester.pumpWidget(const MaterialApp(
        locale: Locale('uz'),
        localizationsDelegates: [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: PreparationWorkMapScreen(),
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('master-cutting-roll-1')));
      await tester.pumpAndSettle();
      expect(find.text('Tahrirlash'), findsNothing);
      Navigator.of(tester.element(find.text('Buyurtmalar'))).pop();
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('master-cutting-roll-2')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tahrirlash'));
      await tester.pumpAndSettle();
      expect(find.byType(PreparationCuttingEditScreen), findsOneWidget);
      expect(find.text('Asosiy'), findsOneWidget);
      final metres = find.widgetWithText(TextFormField, 'Rulon metraji (m)');
      expect(tester.widget<TextFormField>(metres).initialValue, '1000');
      await tester.enterText(metres, '850');
      await tester.pumpAndSettle();
      final save = find.text('Saqlash');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();

      expect(find.text('Kadrlarning chapdan o‘ngga tartibi'), findsNothing);
      expect(writes, hasLength(1));
      expect(writes.single['revision'], 4);
      final plan = writes.single['plan'] as Map;
      expect(plan['parent_metres'], 850);
      expect(plan['width_mm'], 2100);
      expect(plan['warehouse'], 'Tayyor rulon ombori');
      expect(plan.containsKey('formula_variant_id'), isFalse);
      expect(plan.containsKey('lane_order'), isFalse);
      expect(plan['orders'], [
        {'order_id': 'zakaz-1', 'width_mm': 1050, 'lanes': 2, 'metres': 1700},
      ]);
      expect(find.byType(PreparationCuttingEditScreen), findsNothing);
      expect(
          find.byKey(const ValueKey('master-cutting-roll-2')), findsOneWidget);
      expect(find.text('Rulon #2'), findsNothing);
      expect(find.textContaining('850 m'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
        () => MockClient((request) async {
              switch ((request.method, request.url.path)) {
                case ('GET', '/v1/mobile/preparation/cutting/work-map'):
                  return _json({
                    'jobs': [active, pending],
                    'sequence_version': 'v1'
                  });
                case ('GET', '/v1/mobile/preparation/cutting/work-map/2/edit'):
                  return _json({'job': pending});
                case ('GET', '/v1/mobile/preparation/snapshot'):
                  return _json({
                    'materials': [],
                    'assigned_warehouses': ['Tayyor rulon ombori'],
                    'orders': [],
                    'history': [],
                    'responsibilities': [
                      {'material_id': 'film', 'material_name': 'Film'},
                    ],
                  });
                case ('GET', '/v1/mobile/preparation/apparatus-settings'):
                  return _json({
                    'settings': {
                      'mouth_width_min_m': 2.1,
                      'mouth_width_max_m': 2.5,
                      'rezka_apparatus_enabled': true,
                      'rezka_setup': {
                        'large': {'max_width_mm': 2500},
                        'small': {'max_width_mm': 1600},
                      },
                    }
                  });
                case ('PUT', '/v1/mobile/preparation/cutting/work-map/2/edit'):
                  writes.add(jsonDecode(request.body) as Map<String, dynamic>);
                  final draft = writes.single['plan'] as Map;
                  pending = {
                    ...pending,
                    'revision': 5,
                    'plan': {
                      ...(pending['plan'] as Map),
                      'parent_metres': draft['parent_metres']
                    },
                  };
                  return _json({'job': pending});
                default:
                  return http.Response('{}', 404);
              }
            }));
  });
}

http.Response _json(Object json) => http.Response(
      jsonEncode(json),
      200,
      headers: {'content-type': 'application/json'},
    );

Map<String, Object?> _job(int id, String status) => {
      'id': id,
      'revision': 4,
      'status': status,
      'submitted_at': 1700000000,
      'reported_remainder_m': 0,
      'plan': {
        'material_id': 'film',
        'material_name': 'Film',
        'micron': 30,
        'width_mm': 2100,
        'parent_metres': 1000,
        'extra_width_mm': 0,
        'preparation_formula': {'variant_name': 'Asosiy', 'formulas': []},
        'orders': [
          {
            'order_id': 'zakaz-1',
            'code': '001',
            'title': 'Buyurtma',
            'lanes': 2,
            'width_mm': 1050,
            'metres': 2000,
          },
        ],
        'variants': [],
      },
    };
