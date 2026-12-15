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
  displayName: 'Cut operator',
  legalName: '',
  ref: 'operator-1',
  avatarUrl: '',
  phone: '',
  assignedApparatus: [_cut],
  capabilities: ['apparatus.queue.read', 'apparatus.queue.manage'],
);

void _signIn(SessionProfile profile) {
  AppSession.instance.profile = profile;
  AppSession.instance.token = 'session-${profile.ref}';
}

Matcher _reason(String code) =>
    throwsA(isA<MobileApiException>().having((e) => e.code, 'guard', code));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final api = MobileApi.instance;
  final peer = _worker.copyWith(ref: 'operator-2');
  final master = _worker.copyWith(role: UserRole.rezkaMaster, ref: 'master-1');
  final master2 = master.copyWith(ref: 'master-2');
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await TestModeController.instance.setEnabled(false);
    _signIn(_worker);
  });
  tearDown(() {
    AppSession.instance.profile = null;
    AppSession.instance.token = null;
  });

  for (final (id, first, next) in [
    ('CR-REOPEN-007', _worker, peer),
    ('CR-REOPEN-008', _worker, master),
    ('CR-REOPEN-009', master, _worker),
    ('CR-REOPEN-010', master, master2),
  ]) {
    test('$id Cut preview is private to the requesting employee', () async {
      _signIn(first);
      final requests = <http.Request>[];
      const selector = {
        'order_id': scanOrder,
        'apparatus': _cut,
        'batch_id': 'final-frame-3'
      };
      final oldTarget = {
        ...selector,
        'session_id': 'cut-run-1',
        'stage_node_id': 'cut-repeat-2',
        'token': 'a' * 64
      };
      final newTarget = {...oldTarget, 'token': 'b' * 64};
      Future<AdminWorkReactivationPreview> preview() =>
          api.adminWorkReactivationPreview(
              apparatus: _cut, orderId: scanOrder, batchId: 'final-frame-3');
      await http.runWithClient(() async {
        final previous = (await preview()).target!;
        expect(previous.toJson(), oldTarget);
        _signIn(next);
        await expectLater(api.adminReactivateCompletedWork(previous),
            _reason('reactivation_unavailable'));
        expect(requests, hasLength(1),
            reason: '$id foreign target must not reach the server');
        final current = (await preview()).target!;
        expect(current.toJson(), newTarget);
        await api.adminReactivateCompletedWork(current);
      },
          () => MockClient((req) async {
                requests.add(req);
                if (req.url.path.endsWith('/preview')) {
                  return http.Response(
                      jsonEncode({
                        'available': true,
                        'target': requests.length == 1 ? oldTarget : newTarget
                      }),
                      200);
                }
                return http.Response('{"ok":true}', 200);
              }));
      expect(requests, hasLength(3));
      for (final req in requests.take(2)) {
        expect(req.url.path, endsWith('/reactivation/preview'));
        expect(jsonDecode(req.body), selector);
      }
      expect(requests.map((r) => r.headers['authorization']), [
        'Bearer session-${first.ref}',
        'Bearer session-${next.ref}',
        'Bearer session-${next.ref}'
      ]);
      expect(requests.last.url.path, endsWith('/production-maps/reactivation'));
      expect(jsonDecode(requests.last.body), newTarget);
    });
  }

  for (final (id, owner, other) in [
    ('CR-RECLOSE-004', master, _worker),
    ('CR-RECLOSE-005', _worker, master),
    ('CR-RECLOSE-006', master, master2),
  ]) {
    test('$id Reclose checks role and employee even in a fresh response',
        () async {
      final calls = <http.Request>[];
      final receipt = {
        'token': 'c' * 64,
        'session_id': 'continued-7',
        'stage_node_id': 'cut-2'
      };
      AdminReactivationRecloseControl grant() =>
          AdminReactivationRecloseControl.tryFromJson({
            ...receipt,
            'worker_role': userRoleToJson(owner.role),
            'worker_ref': owner.ref
          })!;
      Future<void> attempt(AdminReactivationRecloseControl c) =>
          api.adminRecloseReactivatedWork(
              apparatus: _cut, orderId: scanOrder, control: c);
      await http.runWithClient(() async {
        _signIn(owner);
        final taken = grant();
        _signIn(other);
        await expectLater(attempt(taken), _reason('queue_action_not_allowed'));
        await expectLater(
            attempt(grant()), _reason('queue_action_not_allowed'));
        if (owner.role != other.role) {
          _signIn(other.copyWith(ref: owner.ref));
          await expectLater(
              attempt(grant()), _reason('queue_action_not_allowed'));
        }
        expect(calls, isEmpty,
            reason: '$id foreign employee or mismatched role');
        _signIn(owner);
        await attempt(grant());
      },
          () => MockClient((req) async {
                calls.add(req);
                return http.Response('{"ok":true}', 200);
              }));
      expect(calls.single.url.path, endsWith('/reactivation/reclose'));
      expect(
          calls.single.headers['authorization'], 'Bearer session-${owner.ref}');
      expect(jsonDecode(calls.single.body),
          {'order_id': scanOrder, 'apparatus': _cut, ...receipt});
    });
  }

  final admin = _worker.copyWith(role: UserRole.admin, ref: 'admin-1');
  final lead = _worker.copyWith(role: UserRole.brigader, ref: 'lead-1');
  for (final (id, worker, first, stale) in [
    ('CR-APPROVE-015', _worker, admin, admin.copyWith(ref: 'admin-2')),
    ('CR-APPROVE-016', _worker, admin, lead),
    ('CR-APPROVE-017', _worker, lead, admin),
    ('CR-APPROVE-018', _worker, lead, lead.copyWith(ref: 'lead-2')),
    ('CR-APPROVE-019', master, admin, admin.copyWith(ref: 'admin-2')),
    ('CR-APPROVE-020', master, admin, lead),
    ('CR-APPROVE-021', master, lead, admin),
    ('CR-APPROVE-022', master, lead, lead.copyWith(ref: 'lead-2')),
  ]) {
    test('$id stale decision surfaces rejection and retains the first reviewer',
        () async {
      final calls = <http.Request>[];
      const event = 'completion-request-17';
      await http.runWithClient(() async {
        _signIn(first);
        final approved = await api.adminProductionMapCompletionRequestDecision(
            eventId: event, decision: 'approve');
        _signIn(stale);
        await expectLater(
            api.adminProductionMapCompletionRequestDecision(
                eventId: event, decision: 'reject'),
            _reason('queue_action_not_allowed'));
        expect(approved.requestEventId, event);
        expect(approved.eventId, 'first-decision');
        expect(approved.decision, 'approved');
        expect(approved.workerRole, userRoleToJson(worker.role));
        expect(approved.workerRef, worker.ref);
        expect(approved.decidedByRole, userRoleToJson(first.role));
        expect(approved.decidedByRef, first.ref);
        expect(approved.orderId, scanOrder);
        expect(approved.apparatus, _cut);
      },
          () => MockClient((req) async {
                calls.add(req);
                if (calls.length == 2) {
                  return http.Response(
                      '{"error":"queue_action_not_allowed"}', 400);
                }
                return http.Response(
                    jsonEncode({
                      'decision': {
                        'request_event_id': event,
                        'event_id': 'first-decision',
                        'decision': 'approved',
                        'apparatus': _cut,
                        'order_id': scanOrder,
                        'worker_role': userRoleToJson(worker.role),
                        'worker_ref': worker.ref,
                        'decided_by_role': userRoleToJson(first.role),
                        'decided_by_ref': first.ref
                      }
                    }),
                    200);
              }));
      expect(calls, hasLength(2));
      for (final r in calls) {
        expect(r.method, 'POST');
        expect(r.url.path, endsWith('/completion-requests/decision'));
      }
      expect(
          calls.first.headers['authorization'], 'Bearer session-${first.ref}');
      expect(
          calls.last.headers['authorization'], 'Bearer session-${stale.ref}');
      expect(jsonDecode(calls.first.body),
          {'event_id': event, 'decision': 'approve'});
      expect(jsonDecode(calls.last.body),
          {'event_id': event, 'decision': 'reject'});
    });
  }
}
