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
    displayName: 'Cut worker',
    legalName: '',
    ref: 'worker-cut',
    avatarUrl: '',
    phone: '',
    assignedApparatus: [_cut],
    capabilities: ['apparatus.queue.manage']);

AdminApparatusQueueOrderActionControl _active(
    String role, String ref, String token) {
  final raw = scanControl();
  return AdminApparatusQueueOrderActionControl.fromJson({
    ...raw,
    'state': 'in_progress',
    'allowed_actions': ['pause', 'complete'],
    'interaction': {...raw['interaction'] as Map, 'mode': 'in_progress'},
    're_pause': {'worker_role': role, 'worker_ref': ref, 'resume_id': token},
  });
}

Future<void> _stop(String id) => MobileApi.instance
    .adminRePauseResumedWork(apparatus: _cut, orderId: scanOrder, resumeId: id);

Matcher _denial(String code) => throwsA(isA<MobileApiException>()
    .having((error) => error.code, 'denial reason', code));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final master =
      _worker.copyWith(role: UserRole.rezkaMaster, ref: 'master-cut');
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await TestModeController.instance.setEnabled(false);
    AppSession.instance.token = 'cut-token';
    AppSession.instance.profile = _worker;
  });
  tearDown(() {
    AppSession.instance.token = null;
    AppSession.instance.profile = null;
  });

  for (final (id, previous, current, role) in [
    ('CR-REPAUSE-001', _worker, master, 'rezka_master'),
    ('CR-REPAUSE-003', _worker, _worker.copyWith(ref: 'second'), 'aparatchi'),
    ('CR-REPAUSE-004', master, _worker, 'aparatchi'),
    ('CR-REPAUSE-006', master, master.copyWith(ref: 'second'), 'rezka_master'),
  ]) {
    test('$id Cut uses the current authenticated operator and server token',
        () async {
      AppSession.instance.profile = current;
      final row = _active(role, current.ref, '  resume-2  ');
      expect(row.rePause, isNotNull, reason: '$id must expose the $role grant');
      final grant = row.rePause!;
      expect(row.contractValid, isTrue);
      expect(row.allowedActions, {'pause', 'complete'});
      expect(grant.belongsTo(previous), isFalse);
      expect(grant.belongsTo(null), isFalse);
      expect(grant.belongsTo(current.copyWith(ref: 'third')), isFalse);
      expect(grant.belongsTo(current.copyWith(role: UserRole.admin)), isFalse);
      expect(grant.belongsTo(previous.copyWith(ref: current.ref)),
          previous.role == current.role);
      expect(grant.belongsTo(current), isTrue);
      final writes = <http.Request>[];
      await http.runWithClient(
          () => _stop(grant.resumeId),
          () => MockClient((request) async {
                writes.add(request);
                return http.Response('{"ok":true}', 200);
              }));
      expect(writes, hasLength(1));
      expect(writes.single.method, 'POST');
      expect(
          writes.single.url.path, '/v1/mobile/admin/production-maps/re-pause');
      expect(writes.single.headers['authorization'], 'Bearer cut-token');
      expect(jsonDecode(writes.single.body),
          {'apparatus': _cut, 'order_id': scanOrder, 'resume_id': 'resume-2'});
      expect(AppSession.instance.profile, same(current));
      expect(row.rePause, same(grant));
    });
  }

  for (final (id, current, next) in [
    ('CR-REPAUSE-009', _worker, _worker.copyWith(ref: 'first')),
    ('CR-REPAUSE-011', _worker, master),
    ('CR-REPAUSE-012', master, master.copyWith(ref: 'first')),
    ('CR-REPAUSE-025', master, _worker.copyWith(ref: master.ref)),
  ]) {
    test('$id switching identity during preparation cancels the write',
        () async {
      AppSession.instance.profile = current;
      final writes = <http.Request>[];
      await http.runWithClient(() async {
        final pending = _stop('last-resume');
        AppSession.instance.profile = next;
        await expectLater(pending, _denial('session_scope_changed'));
      },
          () => MockClient((request) async {
                writes.add(request);
                return http.Response('{"ok":true}', 200);
              }));
      expect(writes, isEmpty);
      expect(AppSession.instance.profile, same(next));
    });
  }

  for (final (id, current) in [
    ('CR-REPAUSE-035', master),
    ('CR-REPAUSE-036', _worker)
  ]) {
    test('$id invalid or stale resume authority cannot create a second write',
        () async {
      AppSession.instance.profile = current;
      final role = current == master ? 'rezka_master' : 'aparatchi';
      final max = 'x' * 512;
      final writes = <http.Request>[];
      await http.runWithClient(() async {
        for (final bad in [' ', '${max}x']) {
          final row = _active(role, current.ref, bad);
          expect(row.rePause, isNull);
          expect(row.contractValid, isTrue);
          await expectLater(_stop(bad), _denial('queue_action_not_allowed'));
        }
        expect(writes, isEmpty);
        final checkpoint = _active(role, current.ref, max).rePause;
        expect(checkpoint, isNotNull, reason: '$id accepts 512 characters');
        final stale = checkpoint!;
        expect(stale.belongsTo(current), isTrue);
        await expectLater(
            _stop(stale.resumeId), _denial('queue_action_not_allowed'));
      },
          () => MockClient((request) async {
                writes.add(request);
                return http.Response(
                    '{"error":"queue_action_not_allowed"}', 409);
              }));
      expect(writes, hasLength(1));
      expect(jsonDecode(writes.single.body)['resume_id'], max);
      expect(AppSession.instance.profile, same(current));
    });
  }
}
