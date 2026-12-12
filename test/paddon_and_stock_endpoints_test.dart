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
  test('pallet reads and batch changes preserve the code, ordering and action',
      () async {
    final requests = <http.Request>[];
    const code = ' A+/B ';
    const ids = [' 1 ', '', '  ', '2', '1'];
    await http.runWithClient(() async {
      expect((await api.adminPaddonDetail(code)).paddon.code, 'A+/B');
      await api.adminPaddonQrReport(code);
      await api.adminPaddonAddWips(paddonCode: code, progressBatchIds: ids);
      await api.adminPaddonRemoveWips(paddonCode: code, progressBatchIds: ids);
    },
        () => MockClient((request) async {
              requests.add(request);
              return http.Response('{"paddon":{"code":"A+/B"}}', 200);
            }));
    const base = '/v1/mobile/admin/production-maps/paddons/';
    expect(requests.map((r) => r.url.path), [
      '${base}detail',
      '${base}qr/report',
      '${base}items/add-batch',
      '${base}items/remove-batch',
    ]);
    for (final r in requests.take(2)) {
      expect(r.method, 'GET');
      expect(r.url.queryParameters, {'code': 'A+/B'});
    }
    for (final r in requests.skip(2)) {
      expect(r.method, 'POST');
      expect(jsonDecode(r.body), {
        'code': 'A+/B',
        'progress_batch_ids': ['1', '2', '1']
      });
    }
  });

  test('empty codes do not trigger HTTP', () async {
    for (final load in [api.adminPaddonDetail, api.adminPaddonQrReport]) {
      await expectLater(
          http.runWithClient(() => load('  '),
              () => MockClient((_) async => fail('no request expected'))),
          throwsA(isA<MobileApiException>()
              .having((e) => e.code, 'code', 'paddon_not_found')));
    }
  });

  test('fallbacks distinguish a delete from a label reprint', () async {
    for (final body in ['bad response', '{"error":" "}', '{"error":42}']) {
      await http.runWithClient(() async {
        await expectLater(
            api.adminDeleteRawMaterialStock(barcode: 'A'),
            throwsA(isA<MobileApiException>()
                .having(
                    (e) => e.code, 'code', 'raw_material_stock_delete_failed')
                .having((e) => e.statusCode, 'status', 409)));
        await expectLater(
            api.adminPrepareRawMaterialStockReprint(barcode: 'A'),
            throwsA(isA<MobileApiException>().having(
                (e) => e.code, 'code', 'raw_material_stock_reprint_failed')));
      }, () => MockClient((request) async => http.Response(body, 409)));
    }
  });

  test('a server code keeps its localized action-specific explanation',
      () async {
    await http.runWithClient(() async {
      await expectLater(
          api.adminDeleteRawMaterialStock(barcode: 'A'),
          throwsA(isA<MobileApiException>()
              .having((e) => e.code, 'code', 'raw_material_stock_locked')
              .having((e) => e.message, 'message', contains('o‘chiri'))));
      await expectLater(
          api.adminPrepareRawMaterialStockReprint(barcode: 'A'),
          throwsA(isA<MobileApiException>()
              .having((e) => e.message, 'message', contains('QR'))));
    },
        () => MockClient((_) async =>
            http.Response('{"error":" raw_material_stock_locked "}', 409)));
  });
}
