import 'dart:convert';

import 'package:accord_mobile_v2/src/core/api/mobile_api.dart';
import 'package:accord_mobile_v2/src/core/network/server_endpoint_store.dart';
import 'package:accord_mobile_v2/src/core/session/session.dart';
import 'package:accord_mobile_v2/src/core/test_mode/test_mode_controller.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'order_scan_bootstrap_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const worker = SessionProfile(
    role: UserRole.aparatchi,
    displayName: 'Worker',
    legalName: '',
    ref: 'worker',
    phone: '',
    avatarUrl: '',
    capabilities: ['apparatus.queue.manage'],
    assignedApparatus: [scanApparatus],
  );
  late String originalBaseUrl;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    originalBaseUrl = ServerEndpointStore.instance.baseUrl;
    AppSession.instance.token = 'temporary-pause-token';
    AppSession.instance.profile = worker;
    await TestModeController.instance.setEnabled(false);
  });
  tearDown(() async {
    AppSession.instance.token = null;
    AppSession.instance.profile = null;
    await ServerEndpointStore.instance.setBaseUrl(originalBaseUrl);
  });

  final cycle = List.filled(64, 'd').join();
  test('roll cycle is copied from backend control', () {
    final control = AdminApparatusQueueOrderActionControl.fromJson({
      ...scanControl(),
      'roll_cycle_id': cycle,
    });
    expect(control.rollCycleId, cycle);
    expect(
        AdminApparatusQueueOrderActionControl.fromJson(scanControl())
            .rollCycleId,
        isEmpty);
  });

  test(
      'lost reply keeps operation across preferences reload, changed cycle gets new ID',
      () async {
    final requests = <Map<String, dynamic>>[];
    Future<void> send(String id) async {
      await http.runWithClient(
          () => MobileApi.instance.adminApparatusQueueActionResult(
                apparatus: scanApparatus,
                orderId: scanOrder,
                action: 'pause',
                finishedGoodsMeter: 25,
                finishedGoodsKg: 2.5,
                bobinaKg: 0.5,
                rollCycleId: id,
              ),
          () => MockClient((request) async {
                final data = jsonDecode(request.body) as Map<String, dynamic>;
                requests.add(data);
                if (requests.length == 1) {
                  return http.Response('{"error":"unavailable"}', 503);
                }
                return http.Response(
                    jsonEncode({
                      'ok': true,
                      'states': {scanOrder: 'in_progress'},
                      'roll_result': 'already_saved',
                      'roll_receipt': {
                        'operation_id': data['operation_id'],
                        'cycle_id': id
                      }
                    }),
                    200);
              }));
    }

    await expectLater(send(cycle), throwsA(isA<MobileApiException>()));
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final pending =
        prefs.getKeys().where((k) => k.startsWith("pending_roll.")).single;
    expect(prefs.getString(pending), contains(requests.first["operation_id"]));
    await send(cycle);
    expect(requests[0]['roll_cycle_id'], cycle);
    expect(requests[0]['operation_id'], isNotEmpty);
    expect(requests[0]['operation_id'], requests[1]['operation_id']);
    expect(prefs.containsKey(pending), isFalse);
    await send(List.filled(64, 'e').join());
    expect(
        requests.last['operation_id'], isNot(requests.first['operation_id']));
  });

  test('late success after account switch does not acknowledge a roll',
      () async {
    final result = http.runWithClient(
        () => MobileApi.instance.adminApparatusQueueActionResult(
              apparatus: scanApparatus,
              orderId: scanOrder,
              action: 'detach_roll',
              rollCycleId: cycle,
              finishedGoodsMeter: 25,
            ),
        () => MockClient((request) async {
              final data = jsonDecode(request.body) as Map<String, dynamic>;
              AppSession.instance.profile = null;
              return http.Response(
                  jsonEncode({
                    'ok': true,
                    'states': {},
                    'roll_receipt': {
                      'operation_id': data['operation_id'],
                      'cycle_id': cycle
                    }
                  }),
                  200);
            }));
    await expectLater(
        result,
        throwsA(isA<MobileApiException>()
            .having((e) => e.code, 'code', 'roll_cycle_conflict')));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys().where((k) => k.startsWith("pending_roll.")),
        hasLength(1));
  });

  test('resume retry stays on the selected pause after a lost reply', () async {
    final control = AdminApparatusQueueOrderActionControl.fromJson({
      ...scanControl(),
      'pause_id': cycle,
    });
    expect(control.pauseId, cycle);
    final bodies = <Map<String, dynamic>>[];
    Future<void> send(String pause) async {
      await http.runWithClient(() async {
        final result = await MobileApi.instance.adminApparatusQueueActionResult(
          apparatus: scanApparatus,
          orderId: scanOrder,
          action: 'resume',
          pauseId: pause,
          includeControl: true,
        );
        expect(result.states[scanOrder], 'paused');
      },
          () => MockClient((request) async {
                final body = jsonDecode(request.body) as Map<String, dynamic>;
                bodies.add(body);
                if (bodies.length == 1) return http.Response('{}', 503);
                return http.Response(
                    jsonEncode({
                      'ok': true,
                      'states': {scanOrder: 'paused'},
                      'resume_result': 'already_applied',
                      'resume_receipt': {
                        'operation_id': body['operation_id'],
                        'pause_id': pause
                      }
                    }),
                    200);
              }));
    }

    await expectLater(
        send(control.pauseId), throwsA(isA<MobileApiException>()));
    SharedPreferences.setMockInitialValues({});
    await send(control.pauseId);
    await send(List.filled(64, 'e').join());
    expect(bodies.first['pause_id'], cycle);
    expect(bodies.first['operation_id'], hasLength(64));
    expect(bodies[1], bodies.first);
    expect(bodies.last['operation_id'], isNot(bodies.first['operation_id']));
    expect(bodies.first.containsKey('roll_cycle_id'), isFalse);
  });

  test(
      'stale resume reports a conflict without replaying against a fresh pause',
      () async {
    var calls = 0;
    final result = http.runWithClient(
        () => MobileApi.instance.adminApparatusQueueActionResult(
              apparatus: scanApparatus,
              orderId: scanOrder,
              action: 'resume',
              pauseId: cycle,
            ),
        () => MockClient((request) async {
              calls++;
              return http.Response(
                  jsonEncode({'error': 'resume_pause_changed'}), 409);
            }));
    await expectLater(
        result,
        throwsA(isA<MobileApiException>()
            .having((e) => e.code, 'code', 'resume_pause_changed')));
    expect(calls, 1);
  });

  test('late resume response cannot cross an account switch', () async {
    final result = http.runWithClient(
        () => MobileApi.instance.adminApparatusQueueActionResult(
              apparatus: scanApparatus,
              orderId: scanOrder,
              action: 'resume',
              pauseId: cycle,
            ),
        () => MockClient((request) async {
              AppSession.instance.profile = null;
              return http.Response(
                  jsonEncode({
                    'ok': true,
                    'states': {scanOrder: 'in_progress'}
                  }),
                  200);
            }));
    await expectLater(
        result,
        throwsA(isA<MobileApiException>()
            .having((e) => e.code, 'code', 'resume_pause_changed')));
  });

  test('unrelated actions and individual cards keep their own contracts',
      () async {
    for (final action in ['resume', 'complete', 'freeze', 'roll_complete']) {
      await http.runWithClient(
          () => MobileApi.instance.adminApparatusQueueActionResult(
                apparatus: scanApparatus,
                orderId: scanOrder,
                action: action,
                freezeWithIssue: action == 'freeze',
                issueNote: action == 'freeze' ? 'fault' : '',
                rezkaRecordFrameIndex: action == 'roll_complete' ? 1 : null,
                rezkaOutputCycle: action == 'roll_complete' ? 'card-cycle' : '',
                rollCycleId: cycle,
              ),
          () => MockClient((request) async {
                final data = jsonDecode(request.body) as Map<String, dynamic>;
                expect(data.containsKey('roll_cycle_id'), isFalse);
                expect(data.containsKey('operation_id'), isFalse);
                if (action == 'roll_complete') {
                  expect(data['rezka_output_cycle'], 'card-cycle');
                }
                return http.Response('{"ok":true,"states":{}}', 200);
              }));
    }
  });
}
