import 'dart:convert';

import 'package:accord_mobile_v2/src/core/api/mobile_api.dart';
import 'package:accord_mobile_v2/src/core/session/state/app_session.dart';
import 'package:accord_mobile_v2/src/core/test_mode/test_mode_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    resetMobileApiTestModeData();
    await TestModeController.instance.setEnabled(false);
    AppSession.instance.token = 'test-token';
  });

  tearDown(() {
    AppSession.instance.token = null;
  });

  final api = MobileApi.instance;

  test(
      'dispatch collections keep distinct paths, typed lists and error messages',
      () async {
    for (final (path, load) in [
      ('pending', api.werkaPending),
      ('history', api.werkaHistory),
      ('notifications', api.werkaNotifications),
    ]) {
      final records = await http.runWithClient(
          load,
          () => MockClient((request) async {
                expect(request.method, 'GET');
                expect(request.url.path, '/v1/mobile/werka/$path');
                expect(request.headers['Authorization'], 'Bearer test-token');
                return http.Response('[{"id":"record"}]', 200);
              }));
      expect(records.single.id, 'record');
      await expectLater(
          http.runWithClient(
              load, () => MockClient((_) async => http.Response('oops', 503))),
          throwsA(predicate(
              (e) => e.toString() == 'Exception: Werka $path failed')));
    }
  });

  test(
      'customer and supplier endpoints preserve ref encoding, verbs and body shapes',
      () async {
    const ref = 'a + b/&';
    final requests = <http.Request>[];
    await http.runWithClient(() async {
      expect((await api.adminCustomerDetail(ref)).ref, ref);
      expect((await api.adminSupplierDetail(ref)).ref, ref);
      await api.adminUpdateCustomerPhone(ref: ref, phone: '123');
      await api.adminUpdateSupplierPhone(ref: ref, phone: '456');
      await api.adminUpdateSupplierItems(ref: ref, itemCodes: ['A', 'B']);
      await api.adminAssignSupplierItem(ref: ref, itemCode: 'A');
      await api.adminSetSupplierBlocked(ref: ref, blocked: false);
      await api.adminRegenerateCustomerCode(ref);
      await api.adminRegenerateSupplierCode(ref);
      await api.adminRestoreSupplier(ref);
    },
        () => MockClient((request) async {
              requests.add(request);
              return http.Response(jsonEncode({'ref': ref}), 200);
            }));
    expect(
        requests.map((r) =>
            '${r.method} ${r.url.path.substring("/v1/mobile/admin/".length)}'),
        [
          'GET customers/detail',
          'GET suppliers/detail',
          'PUT customers/phone',
          'PUT suppliers/phone',
          'PUT suppliers/items',
          'POST suppliers/items/add',
          'PUT suppliers/status',
          'POST customers/code/regenerate',
          'POST suppliers/code/regenerate',
          'POST suppliers/restore',
        ]);
    for (final request in requests) {
      expect(request.url.queryParameters, {'ref': ref});
      expect(request.headers['Authorization'], 'Bearer test-token');
      if (request.body.isNotEmpty) {
        expect(request.headers['Content-Type'], startsWith('application/json'));
      }
    }
    expect(requests.map((r) => r.body.isEmpty ? null : jsonDecode(r.body)), [
      null,
      null,
      {'phone': '123'},
      {'phone': '456'},
      {
        'item_codes': ['A', 'B']
      },
      {'item_code': 'A'},
      {'blocked': false},
      null,
      null,
      null,
    ]);
  });

  test(
      'read and write settings retain typed responses and do not swallow bad JSON',
      () async {
    await http.runWithClient(() async {
      final settings = await api.adminSettings();
      expect(settings.erpUrl, 'test');
      final saved = await api.updateAdminSettings(settings);
      expect(saved.erpUrl, 'updated');
    },
        () => MockClient((request) async {
              expect(request.url.path, '/v1/mobile/admin/settings');
              if (request.method == 'GET') {
                return http.Response('{"erp_url":"test"}', 200);
              }
              expect(request.method, 'PUT');
              expect(jsonDecode(request.body)['erp_url'], 'test');
              return http.Response('{"erp_url":"updated"}', 200);
            }));
    await expectLater(
        http.runWithClient(api.adminSettings,
            () => MockClient((_) async => http.Response('{', 200))),
        throwsFormatException);
  });

  test('roles round trip and the group tree retains its typed records',
      () async {
    await http.runWithClient(() async {
      final roles = await api.adminRoles();
      expect(roles.single.id, 'r1');
      final saved = await api.adminUpsertRole(roles.single);
      expect(saved.label, 'Changed');
      final tree = await api.adminItemGroupTree();
      expect(tree.single.name, 'A');
    },
        () => MockClient((r) async {
              if (r.url.path.endsWith('/item-groups/tree')) {
                expect(r.method, 'GET');
                return http.Response('[{"name":"A"}]', 200);
              }
              expect(r.url.path, '/v1/mobile/admin/roles');
              if (r.method == 'GET') {
                return http.Response('[{"id":"r1","label":"Name"}]', 200);
              }
              expect(r.method, 'PUT');
              expect(jsonDecode(r.body)['label'], 'Name');
              return http.Response('{"id":"r1","label":"Changed"}', 200);
            }));
  });

  test('catalog moves keep separate payloads and domain-specific failures',
      () async {
    final requests = <http.Request>[];
    await http.runWithClient(() async {
      await expectLater(
          api.adminMoveItemGroupParent(name: 'A', parent: 'B'),
          throwsA(isA<MobileApiException>()
              .having((e) => e.code, 'code', 'item_group_parent_move_failed')));
      await expectLater(
          api.adminMoveItemsToGroup(itemCodes: ['item'], itemGroup: 'A'),
          throwsA(isA<MobileApiException>()
              .having((e) => e.code, 'code', 'item_group_bulk_move_failed')));
    },
        () => MockClient((request) async {
              requests.add(request);
              return http.Response('{"error":" "}', 409);
            }));
    expect(requests.map((r) => r.method), ['PUT', 'POST']);
    expect(requests.map((r) => r.url.path), [
      '/v1/mobile/admin/item-groups',
      '/v1/mobile/admin/items/bulk-move-group',
    ]);
    expect(jsonDecode(requests.first.body), {'name': 'A', 'parent': 'B'});
    expect(jsonDecode(requests.last.body), {
      'item_codes': ['item'],
      'item_group': 'A'
    });
  });

  test('role, catalog and detail fixtures bypass the network in demo mode',
      () async {
    await TestModeController.instance.setEnabled(true);
    await http.runWithClient(() async {
      await api.adminRoles();
      await api.adminItemGroupTree();
      await api.adminSettings();
      await api.adminSupplierSummary();
      await api.adminTelegramOverview();
    }, () => MockClient((_) async => fail('unexpected request in demo mode')));
  });
}
