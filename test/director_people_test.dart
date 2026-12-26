import 'dart:convert';

import 'package:accord_mobile_v2/src/app/app_router.dart';
import 'package:accord_mobile_v2/src/core/api/mobile_api.dart';
import 'package:accord_mobile_v2/src/core/session/session.dart';
import 'package:accord_mobile_v2/src/core/session/session_read_scope.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:accord_mobile_v2/src/features/admin/presentation/admin_warehouses_screen.dart';
import 'package:accord_mobile_v2/src/features/management/presentation/director_views.dart';
import 'package:accord_mobile_v2/src/features/directory/logic/user_creation_roles.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/localized_test_app.dart';

SessionProfile profile(String role) => SessionProfile.fromJson({
      'role': role,
      'ref': '${role}_1',
      'display_name': role,
      'capabilities': ['$role.access'],
    });

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppSession.instance.token = 'test';
    AppSession.instance.profile = profile('director');
  });
  tearDown(() {
    AppSession.instance.token = null;
    AppSession.instance.profile = null;
  });

  test('HR workspace is exclusive to the native role and the admin creates it',
      () {
    const role = AdminRoleDefinition(
        id: 'hr',
        label: 'HR',
        baseRole: UserRole.hr,
        capabilityCodes: ['hr.access'],
        system: true);
    expect(systemRoleForCreation(role), UserRole.hr);
    for (final actor in ['admin', 'brigader', 'director']) {
      final choices = userCreationChoices([role], profile: profile(actor));
      expect(choices.any((c) => c.customRole?.id == 'hr'), actor == 'admin');
    }
    expect(AppRouter.canOpenRoute(AppRoutes.hrHome), isFalse);
    AppSession.instance.profile = profile('hr');
    expect(AppSession.instance.homeRoute, AppRoutes.hrHome);
    expect(AppRouter.canOpenRoute(AppRoutes.hrHome), isTrue);
    expect(AppRouter.canOpenRoute(AppRoutes.directorStats), isFalse);
    expect(AppRouter.canOpenRoute(AppRoutes.adminUserCreate), isFalse);
    AppSession.instance.profile = SessionProfile.fromJson({
      'role': 'hr',
      'capabilities': ['admin.access']
    });
    expect(AppRouter.canOpenRoute(AppRoutes.hrHome), isFalse);
  });
  test('staff edits require the original HR session', () async {
    final api = MobileApi.instance;
    await expectLater(
        api.savePeopleRecord(currentSessionReadScope(), {}), throwsStateError);
    AppSession.instance.profile = profile('hr');
    final scope = currentSessionReadScope();
    AppSession.instance.profile = profile('director');
    await expectLater(
        api.savePeopleRecord(scope, {}, incident: true), throwsStateError);
  });
  test('coverage excludes missing, zero and reversed consumption', () {
    expect(stockCoverage(12, 60), '≈ 6 kun');
    expect(stockCoverage(0.1, 60), '1 kundan kam');
    for (final used in [null, 0.0, -1.0]) {
      expect(stockCoverage(12, used), '30 kunlik sarf yo‘q');
    }
  });

  final dates = <String>[];
  final saved = <Map<String, dynamic>>[];
  Future<void> show(
      WidgetTester tester, Widget home, Future<void> Function() run,
      {List<Map<String, dynamic>>? metrics}) async {
    saved.clear();
    dates.clear();
    await http.runWithClient(() async {
      await tester.pumpWidget(LocalizedTestApp(home: home));
      await tester.pumpAndSettle();
      await run();
      await tester.pumpWidget(const SizedBox.shrink());
    },
        () => MockClient((request) async {
              final url = request.url;
              http.Response ok(Object data) => http.Response.bytes(
                  utf8.encode(jsonEncode(data)), 200,
                  headers: {'content-type': 'application/json; charset=utf-8'});
              if (url.path.endsWith('/production-report/exports')) {
                expect(AppSession.instance.profile?.role, UserRole.director);
                saved.add(jsonDecode(request.body));
                return ok({
                  'id': 'a' * 32,
                  'status': 'ready',
                  'files': [{'name': 'ishchi.xlsx', 'size': 100, 'index': 0}],
                });
              }
              if (request.method == 'POST') {
                expect(AppSession.instance.profile?.role, UserRole.hr);
                saved.add(jsonDecode(request.body));
                return ok({'saved': true});
              }
              if (url.path.endsWith('/metrics')) {
                expect(url.queryParameters['staff'],
                    home is DirectorView && home.section == DirectorSection.staff
                        ? 'true' : null);
                dates.add(url.queryParameters['days']!);
              }
              return ok({
                'items': switch (url.path.split('/').last) {
                  'staff' => [
                      {
                        'name': 'Akmal',
                        'role': 'worker',
                        'id': 'w1',
                        'revision': 3,
                        'work_date': '2026-12-24',
                        'card': {
                          'department': 'Bosma',
                          'area': 'qadoq',
                          'name': 'Akmal Aliyev',
                          'birth_date': '2000-03-04'
                        },
                        'present': true
                      },
                      {
                        'name': 'PE usta',
                        'role': 'tayyorlov_masteri',
                        'id': 'u1',
                        'card': {'area': 'pe'},
                        'present': false
                      },
                      {
                        'name': 'CPP usta',
                        'role': 'tayyorlov_masteri',
                        'id': 'u2',
                        'card': {'area': 'cpp'}
                      },
                    ],
                  'metrics' => metrics ?? [
                      {
                        'id': 'b1',
                        'area': 'qadoq',
                        'kind': 'output',
                        'kg': 25,
                        'item': 'Quti',
                        'person_id': 'w1',
                        'machine': 'Bosma A',
                        'order_id': 'Z-1'
                      },
                      {
                        'id': 'b2',
                        'area': 'section-1',
                        'kind': 'output',
                        'kg': 102,
                        'item': 'PE partiya',
                        'person_id': 'u1'
                      },
                      {
                        'id': 'w1',
                        'area': 'qadoq',
                        'kind': 'waste',
                        'kg': 0.75,
                        'item': 'Qirqim'
                      },
                    ],
                  'molds' => [
                      {
                        'item': 'Birinchi',
                        'code': 'Q1',
                        'clients': [
                          {'ref': 'z', 'name': 'Ziyo'}
                        ],
                        'last_used': '2026-01-04T06:00:00Z'
                      },
                      {
                        'item': 'Ikkinchi',
                        'code': 'Q2',
                        'clients': [
                          {'ref': 'a', 'name': 'Anor'}
                        ],
                        'last_used': '2026-02-04T06:00:00Z'
                      },
                    ],
                  'stock' => [
                      {
                        'id': 'a',
                        'item_name': 'Old',
                        'width_mm': 810,
                        'micron': 20,
                        'received_at': '2025-10-10'
                      },
                      {
                        'id': 'b',
                        'item_name': 'New',
                        'width_mm': 600,
                        'micron': 20,
                        'received_at': '2025-10-12'
                      },
                    ],
                  'incidents' => [
                      {
                        'place': 'Sex 3',
                        'area': 'qadoq',
                        'description': 'Qayd',
                        'occurred_at': '2026-12-20T00:00:00Z'
                      }
                    ],
                  _ => throw StateError(url.path),
                }
              });
            }));
  }

  testWidgets('director drills into volumes and their source order', (t) async {
    await show(t, const DirectorView.stats(), () async {
      expect(find.text('25 kg'), findsOneWidget);
      expect(find.text('0.75 kg'), findsOneWidget);
      expect(find.text('102 kg'), findsNothing);
      await t.tap(find.text('7 kun'));
      await t.pumpAndSettle();
      expect(dates, ['30', '7']);
      await t.tap(find.text('Ish hajmi'));
      await t.pumpAndSettle();
      await t.tap(find.text('Quti'));
      await t.pumpAndSettle();
      expect(find.text('Z-1'), findsOneWidget);
    });
  });
  testWidgets('director keeps each apparatus separate on a shared order',
      (t) async {
    Map<String, dynamic> batch(String id, String machine, String apparatus,
            int kg, int meters) =>
        {
          'id': id,
          'area': 'qadoq',
          'kind': 'output',
          'machine': machine,
          'apparatus_id': apparatus,
          'item': 'Partiya $id',
          'order_id': '0047',
          'kg': kg,
          'meters': meters,
        };
    await show(t, const DirectorView.stats(), () async {
      expect(find.text('269 kg · 13120 m'), findsNothing);
      expect(find.text('93 kg · 6500 m'), findsOneWidget);
      expect(find.text('176 kg · 6620 m'), findsOneWidget);
      expect(find.text('Laminatsiya 2'), findsOneWidget);
      await t.tap(find.text('93 kg · 6500 m'));
      await t.pumpAndSettle();
      expect(find.text('Partiya A'), findsOneWidget);
      expect(find.text('Partiya B'), findsOneWidget);
      expect(find.text('Partiya C'), findsNothing);
      await t.tap(find.text('Partiya A'));
      await t.pumpAndSettle();
      expect(find.text('0047'), findsOneWidget);
    }, metrics: [
      batch('A', 'Bosma 8', 'bosma', 90, 6000),
      batch('B', 'Bosma 8', 'bosma', 3, 500),
      batch('C', 'Laminatsiya 2', 'lam', 176, 6620),
    ]);
  });

  testWidgets('matching names never merge distinct apparatus IDs', (t) async {
    await show(t, const DirectorView.stats(), () async {
      expect(find.text('11 kg'), findsOneWidget);
      expect(find.text('12 kg'), findsOneWidget);
      expect(find.text('23 kg'), findsNothing);
    }, metrics: [
      for (final n in [11, 12])
        {
          'area': 'qadoq',
          'kind': 'output',
          'machine': 'Bosma',
          'apparatus_id': 'a$n',
          'kg': n,
        },
    ]);
  });

  testWidgets('a shared warehouse is not a production apparatus', (t) async {
    await show(t, const DirectorView.production({'id': 's', 'name': 'Sex'}),
        () async {
      expect(find.text('23 kg'), findsNothing);
      await t.tap(find.text('Ish hajmi'));
      await t.pumpAndSettle();
      expect(find.text('11 kg'), findsOneWidget);
      expect(find.text('12 kg'), findsOneWidget);
    }, metrics: [
      for (final n in [11, 12])
        {
          'id': 'r$n',
          'area': 's',
          'kind': 'output',
          'machine': 'Ombor',
          'apparatus_id': null,
          'kg': n,
        },
    ]);
  });

  testWidgets('staff separates machines, workers, waste and individual rolls',
      (t) async {
    Map<String, dynamic> row(String id, String machine, num kg) => {
          'id': id,
          'kind': 'output',
          'area': 'qadoq',
          'person_id': 'w1',
          'apparatus_id': machine,
          'machine': machine,
          'order_id': '0047',
          'item': 'Rulon $id',
          'kg': kg,
        };
    await show(t, const DirectorView.staff(), () async {
      expect(find.text('269 kg'), findsNothing);
      expect(find.text('30 kun'), findsOneWidget);
      await t.tap(find.text('Akmal Aliyev'));
      await t.pumpAndSettle();
      expect(find.text('269 kg'), findsNothing);
      expect(find.textContaining('93 kg'), findsOneWidget);
      expect(find.textContaining('176 kg'), findsOneWidget);
      expect(find.textContaining('0.75 kg'), findsOneWidget);
      await t.ensureVisible(find.text('Bosma').last);
      await t.tap(find.text('Bosma').last);
      await t.pumpAndSettle();
      expect(find.textContaining('Rulon A'), findsOneWidget);
      expect(find.textContaining('Rulon B'), findsOneWidget);
      expect(find.textContaining('Rulon C'), findsNothing);
      expect(find.textContaining('Rulon F'), findsNothing);
      await t.tap(find.textContaining('Rulon A'));
      await t.pumpAndSettle();
      expect(find.text('0047'), findsOneWidget);
      expect(find.text('A'), findsOneWidget);
    }, metrics: [
      row('A', 'Bosma', 90),
      row('B', 'Bosma', 3),
      row('C', 'Laminatsiya', 176),
      {...row('D', 'Bosma', 0.75), 'kind': 'waste'},
      {...row('F', 'Bosma', 999), 'person_id': 'u1'},
    ]);
  });

  testWidgets('staff report scopes the ERP export by worker, machine and period',
      (t) async {
    await show(t, const DirectorView.staff(), () async {
      await t.tap(find.text('7 kun'));
      await t.pumpAndSettle();
      expect(dates, ['30', '7']);
      await t.tap(find.textContaining('Apparat'));
      await t.pumpAndSettle();
      await t.tap(find.text('Bosma A'));
      await t.pumpAndSettle();
      expect(find.text('PE usta'), findsNothing);
      await t.tap(find.text('Akmal Aliyev'));
      await t.pumpAndSettle();
      expect(find.byTooltip('Hisobotni saqlash (CSV)'), findsOneWidget);
      await t.tap(find.text('Bosma A'));
      await t.pumpAndSettle();
      await t.tap(find.text('Excel hisoboti'));
      await t.pumpAndSettle();
      expect(find.text('ishchi.xlsx'), findsOneWidget);
      expect(saved.single, {
        'from': '2026-12-18', 'to': '2026-12-24',
        'order_ids': [], 'format': 'Excel',
        'conditions': [
          {'workers': ['w1'], 'machines': ['a1'], 'statuses': []},
        ],
      });
    }, metrics: [
      {
        'id': 'r1', 'area': 'qadoq', 'person_id': 'w1', 'person_role': 'worker',
        'apparatus_id': 'a1', 'machine': 'Bosma A', 'kind': 'output', 'kg': 1,
      }
    ]);
  });

  testWidgets('staff filters attendance and opens the read-only card',
      (t) async {
    await show(t, const DirectorView.staff(), () async {
      await t.tap(find.textContaining('Davomat'));
      await t.pumpAndSettle();
      await t.tap(find.text('Ishda').last);
      await t.pumpAndSettle();
      expect(find.text('PE usta'), findsNothing);
      await t.tap(find.text('Akmal Aliyev'));
      await t.pumpAndSettle();
      expect(find.text('2000-03-04'), findsOneWidget);
      expect(find.text('Saqlash'), findsNothing);
    });
  });
  testWidgets('HR updates attendance with staff identity and revision',
      (t) async {
    AppSession.instance.profile = profile('hr');
    await show(t, const DirectorView.hr(), () async {
      await t.tap(find.text('Akmal Aliyev'));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Ishda emas'));
      await t.tap(find.text('Ishda emas'));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Saqlash'));
      await t.tap(find.text('Saqlash'));
      await t.pumpAndSettle();
      expect(saved.single['present'], false);
      expect(saved.single['id'], 'w1');
      expect(saved.single['revision'], 3);
    });
  });
  testWidgets('HR records a dated incident only after entering its details',
      (t) async {
    AppSession.instance.profile = profile('hr');
    await show(t, const DirectorView.hr(), () async {
      await t.tap(find.text('Hodisalar'));
      await t.pumpAndSettle();
      await t.tap(find.text('Hodisa kiritish'));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Saqlash'));
      await t.tap(find.text('Saqlash'));
      await t.pumpAndSettle();
      expect(saved, isEmpty);
      await t.enterText(find.byType(TextFormField).at(0), 'A sex');
      await t.enterText(find.byType(TextFormField).at(1), 'Sinov yozuvi');
      await t.ensureVisible(find.text('Saqlash'));
      await t.pumpAndSettle();
      await t.tap(find.text('Saqlash'));
      await t.pumpAndSettle();
      expect(saved.single['place'], 'A sex');
      expect(DateTime.parse(saved.single['occurred_at']).isUtc, isTrue);
    });
  });
  testWidgets(
      'section statistics use only the selected section without a second master picker',
      (t) async {
    await show(
        t,
        const DirectorView.production({
          'name': '3-sex',
          'id': 'section-1',
          'masters': ['u1'],
          'materials': {'pe': 'PE'}
        }), () async {
      expect(find.text('PE usta'), findsNothing);
      expect(find.text('CPP usta'), findsNothing);
      expect(find.text('Ish rejalari'), findsNothing);
      expect(find.text('102 kg'), findsOneWidget);
      expect(find.text('25 kg'), findsNothing);
    });
  });
  testWidgets('clients are alphabetical and their molds are isolated',
      (t) async {
    await show(t, const DirectorView.molds(), () async {
      expect(t.getTopLeft(find.text('Anor')).dy,
          lessThan(t.getTopLeft(find.text('Ziyo')).dy));
      await t.tap(find.text('Anor'));
      await t.pumpAndSettle();
      expect(find.text('Ikkinchi'), findsOneWidget);
      expect(find.text('Birinchi'), findsNothing);
    });
  });
  testWidgets('mold production date order can be reversed', (t) async {
    await show(t, const DirectorView.molds(recent: true), () async {
      bool latestFirst() =>
          t.getTopLeft(find.text('Ikkinchi')).dy <
          t.getTopLeft(find.text('Birinchi')).dy;
      expect(latestFirst(), true);
      await t.tap(find.byIcon(Icons.arrow_downward));
      await t.pumpAndSettle();
      expect(latestFirst(), false);
    });
  });
  testWidgets('stock sorts on receipt time and width', (t) async {
    await show(t, const WarehouseStockScreen(rolls: true), () async {
      for (final value in ['Yangi', 'Katta']) {
        await t.tap(find.textContaining('Saralash'));
        await t.pumpAndSettle();
        await t.tap(find.text(value));
        await t.pumpAndSettle();
        expect(
            t.getTopLeft(find.text('New')).dy <
                t.getTopLeft(find.text('Old')).dy,
            value == 'Yangi');
      }
    });
  });
}
