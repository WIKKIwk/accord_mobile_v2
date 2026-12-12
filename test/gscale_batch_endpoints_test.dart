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
  const start = GScaleRpsBatchStartRequest(
    clientBatchId: 'id',
    driverUrl: 'test',
    itemCode: 'A',
    itemName: 'Item',
    warehouse: 'W',
    printer: 'godex',
    printMode: 'label',
    quantitySource: 'scale',
  );
  const update = GScaleRpsBatchUpdateRequest(
    batchId: 'id',
    expectedRevision: 3,
    itemCode: 'A',
    itemName: 'Item',
    warehouse: 'W',
  );
  const stop = GScaleRpsBatchStopRequest(batchId: 'id', expectedRevision: 4);
  const label = GScaleRpsBatchPrintRequest(
    batchId: 'id',
    expectedRevision: 4,
    expectedItemCode: 'A',
    expectedWarehouse: 'W',
    grossQty: 3,
    driverUrl: 'test',
  );

  test('batch changes retain their payloads and print decodes a receipt',
      () async {
    final requests = <http.Request>[];
    await http.runWithClient(() async {
      expect((await api.gscaleRpsBatchStart(start)).ok, isTrue);
      expect((await api.gscaleRpsBatchUpdate(update)).ok, isTrue);
      expect((await api.gscaleRpsBatchPrint(label)).epc, 'label-01');
      expect((await api.gscaleRpsBatchStop(stop)).ok, isTrue);
    },
        () => MockClient((r) async {
              requests.add(r);
              return http.Response('{"ok":true,"epc":"label-01"}', 200);
            }));
    expect(requests.map((r) => r.url.path.split('/').last),
        ['start', 'update', 'print', 'stop']);
    expect(requests.map((r) => jsonDecode(r.body)),
        [start.toJson(), update.toJson(), label.toJson(), stop.toJson()]);
    for (final request in requests) {
      expect(request.method, 'POST');
      expect(request.url.path, startsWith('/v1/mobile/rps/batch/'));
      expect(request.headers['Authorization'], 'Bearer test-token');
    }
  });

  test('the server detail takes precedence and the fallback names the action',
      () async {
    await http.runWithClient(() async {
      await expectLater(
          api.gscaleRpsBatchUpdate(update),
          throwsA(isA<MobileApiException>()
              .having((e) => e.message, 'message', 'changed')
              .having((e) => e.code, 'code', 'stale')));
      await expectLater(
          api.gscaleRpsBatchPrint(label),
          throwsA(isA<MobileApiException>()
              .having((e) => e.message, 'message', 'RPS batch print failed')
              .having((e) => e.code, 'code', 'rps_batch_print_failed')));
    },
        () => MockClient((r) async => http.Response(
            r.url.path.endsWith('update')
                ? '{"error":"stale","detail":"changed","message":"other"}'
                : '{}',
            409)));
  });
}
