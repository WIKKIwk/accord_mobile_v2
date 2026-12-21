import 'dart:convert';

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

  testWidgets('home counts only unplanned orders and runnable pending plans',
      (tester) async {
    await http.runWithClient(() async {
      await tester.pumpWidget(_app);
      await tester.pumpAndSettle();
      expect(find.text('2 rejasiz'), findsOneWidget);
      expect(find.text('1 navbatda'), findsOneWidget);
      expect(find.textContaining('qabul qilish'), findsNothing);
    }, () => MockClient((request) async {
      final body = switch (request.url.pathSegments.last) {
        'snapshot' => {
          'materials': [], 'orders': [], 'history': [],
          'responsibilities': [{'material_id': 'pe', 'material_name': 'PE'}],
        },
        'orders' => {
          'ok': true, 'projection': 'preparation_order_list_v1',
          'scope': 'master|all', 'epoch': 'test', 'rev': 1,
          'version': '1' * 64, 'phase': request.url.queryParameters['phase'],
          'all_apparatus': true, 'apparatus_id': '', 'apparatus': [],
          'limit': 30, 'search': '', 'total': 2, 'next_cursor': null,
          'rows': [
            for (final id in [1, 2])
              {'id': 'id-$id', 'code': '0$id', 'order_number': 'N$id',
                'title': 'Product', 'customer_name': '', 'image_id': '', 'position': id},
          ],
        },
        'work-map' => {
          'sequence_version': 'v1',
          'jobs': [
            for (final id in [1, 2, 3])
              {
                'id': id, 'revision': 0, 'submitted_at': 1700000000,
                'status': id == 1 ? 'in_progress' : 'pending',
                'reported_remainder_m': 0,
                'plan': {
                  'material_name': 'PE', 'micron': 60, 'width_mm': 2100,
                  'parent_metres': 5000, 'extra_width_mm': 0,
                  if (id != 3) 'preparation_formula': {
                    'variant_name': 'Asosiy', 'variant_code': 'C-1', 'formulas': [],
                  },
                  'orders': [], 'variants': [],
                },
              },
          ],
        },
        _ => throw StateError(request.url.path),
      };
      return http.Response(jsonEncode(body), 200);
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
