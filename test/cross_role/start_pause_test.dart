import 'dart:convert';

import 'package:accord_mobile_v2/src/core/api/mobile_api.dart';
import 'package:accord_mobile_v2/src/core/session/session.dart';
import 'package:accord_mobile_v2/src/core/test_mode/test_mode_controller.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../order_scan_bootstrap_fixtures.dart';

const _cut = 'apparatus:default:asset-010';
const _worker = SessionProfile(
    role: UserRole.aparatchi,
    displayName: 'Cut',
    legalName: '',
    ref: 'worker-1',
    avatarUrl: '',
    phone: '',
    assignedApparatus: [_cut],
    capabilities: ['apparatus.queue.manage']);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final master = _worker.copyWith(role: UserRole.rezkaMaster, ref: 'master-1');
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await TestModeController.instance.setEnabled(false);
    AppSession.instance.token = 'cut-current';
    AppSession.instance.profile = _worker;
  });
  tearDown(() {
    AppSession.instance.profile = null;
    AppSession.instance.token = null;
  });

  for (final (id, original, current) in [
    ('CR-CANCEL-003', _worker, master),
    ('CR-CANCEL-004', master, _worker),
    ('CR-CANCEL-005', master, master.copyWith(ref: 'master-2')),
  ]) {
    test('$id Cut refuses another employee before sending Cancel Start',
        () async {
      AppSession.instance.profile = current;
      final grant = AdminCancelStartControl.tryFromJson({
        'worker_ref': original.ref,
        'session_id': 'cut-1',
        'token': 'a' * 64,
        'previous_state': 'pending'
      })!;
      final writes = <http.Request>[];
      await http.runWithClient(() async {
        await expectLater(
            MobileApi.instance.adminCancelStartedWork(
                apparatus: _cut, orderId: scanOrder, control: grant),
            throwsA(isA<MobileApiException>()
                .having((e) => e.code, 'guard', 'queue_action_not_allowed')));
      },
          () => MockClient((req) async {
                writes.add(req);
                return http.Response('{"ok":true}', 200);
              }));
      expect(writes, isEmpty, reason: '$id identity mismatch');
      expect(grant.workerRef, original.ref);
      expect(AppSession.instance.profile!.ref, current.ref);
    });
  }

  for (final (id, person, role) in [
    ('CR-PAUSE-001', _worker, 'aparatchi'),
    ('CR-PAUSE-002', master, 'rezka_master')
  ]) {
    test('$id measured Cut Pause keeps both frame identities and quantities',
        () async {
      AppSession.instance.profile = person;
      final frames = [
        {
          'produced_qty': 94.0,
          'gross_qty': 9.5,
          'bobina_kg': 0.5,
          'diameter': 49.5
        },
        {
          'produced_qty': 62.0,
          'gross_qty': 6.0,
          'bobina_kg': 0.0,
          'diameter': 43.0
        }
      ];
      final writes = <http.Request>[];
      final result = await http.runWithClient(
          () => MobileApi.instance.adminApparatusQueueActionResult(
              apparatus: _cut,
              orderId: scanOrder,
              action: 'pause',
              rezkaFrames: frames,
              printer: 'zebra',
              printMode: 'rfid',
              uom: 'm'),
          () => MockClient((req) async {
                writes.add(req);
                return http.Response(
                    jsonEncode({
                      'states': {scanOrder: 'paused'},
                      'rev': 18,
                      'epoch': 'cut-run',
                      'progress_batches': [
                        for (final n in [0, 1])
                          {
                            ...frames[n],
                            'batch_id': 'roll-$n',
                            'session_id': 'active-cut',
                            'order_id': scanOrder,
                            'apparatus': _cut,
                            'status': 'roll_detached',
                            'action': 'detach_roll',
                            'uom': 'm',
                            'worker_ref': person.ref,
                            'worker_role': role,
                            'qr_payload': 'cut-qr-$n'
                          }
                      ]
                    }),
                    200);
              }));
      final request = writes.single;
      expect(request.url.path, '/v1/mobile/admin/production-maps/queue-action');
      expect(request.method, 'POST');
      expect(request.headers['Authorization'], 'Bearer cut-current');
      final body = jsonDecode(request.body) as Map;
      expect(body['apparatus'], _cut);
      expect(body['order_id'], scanOrder);
      expect(body['action'], 'pause', reason: '$id ordinary Pause');
      expect(body['rezka_frames'], frames, reason: '$id measured frames');
      for (final key in [
        'worker_handoff',
        'remove_roll_from_apparatus',
        'freeze_with_issue',
        'temporary_pause'
      ]) {
        expect(body[key] ?? false, isFalse, reason: '$id unexpected $key');
      }
      expect(body.containsKey('worker_ref'), isFalse);
      expect(result.states[scanOrder], 'paused');
      expect(result.revision, 18);
      expect(result.progressBatches, hasLength(2));
      for (final (n, b) in result.progressBatches.indexed) {
        expect(b.orderId, scanOrder);
        expect(b.batchId, 'roll-$n');
        expect(b.qrPayload, 'cut-qr-$n');
        expect(b.action, 'detach_roll');
        expect(b.status, 'roll_detached');
        expect(b.workerRole, role);
        expect(b.workerRef, person.ref);
        expect(b.producedQty, n == 0 ? 94 : 62);
        expect(b.diameter, n == 0 ? 49.5 : 43);
        expect(b.bobinaKg, n == 0 ? 0.5 : 0, reason: '$id zero is recorded');
      }
    });
  }
}
