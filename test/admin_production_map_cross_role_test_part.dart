part of 'admin_production_map_test_screen_test.dart';

// The snapshot belongs to the employee who pressed Resume. A logged-in
// profile can share the role or ref without being that employee.
class _CutResumeGrant extends _RePauseFixture {
  _CutResumeGrant(UserRole viewer, this.holder)
      : super(station: _rezkaId, role: viewer);

  final String holder;

  @override
  Map<String, dynamic> control({bool other = false}) {
    final row = super.control(other: other);
    if (row['re_pause'] case final Map checkpoint) {
      row['re_pause'] = {...checkpoint, 'worker_role': holder};
    }
    return row;
  }
}

void _registerCrossRoleResumeTests() {
  for (final (id, viewer, holder, employee) in [
    ('CR-REPAUSE-009', UserRole.aparatchi, 'aparatchi', 'second-aparatchi'),
    ('CR-REPAUSE-010', UserRole.aparatchi, 'rezka_master', 'other-master'),
    ('CR-REPAUSE-011', UserRole.rezkaMaster, 'aparatchi', 'other-operator'),
    ('CR-REPAUSE-012', UserRole.rezkaMaster, 'rezka_master', 'second-master'),
    ('CR-REPAUSE-025', UserRole.aparatchi, 'rezka_master', 'inline-new-shift'),
    (
      'CR-REPAUSE-025 reverse',
      UserRole.rezkaMaster,
      'aparatchi',
      'inline-new-shift'
    ),
  ]) {
    testWidgets('$id Cut hides a foreign checkpoint on an active order',
        (tester) async {
      final fixture = _CutResumeGrant(viewer, holder)..owner = employee;
      await http.runWithClient(() async {
        await fixture.open(tester);
        final row = fixture
            .lastSnapshot!.queueActionControls[_rezkaId]![_inlineOrderId]!;
        expect(row.contractValid, isTrue);
        expect(row.state, 'in_progress');
        expect(row.rePause!.workerRef, employee);
        expect(row.rePause!.workerRole, holder);
        expect(row.rePause!.belongsTo(AppSession.instance.profile), isFalse);
        expect(find.byKey(const ValueKey('worker-re-pause')), findsNothing);
        expect(fixture.mutations, isEmpty);
        expect(fixture.phase, 'active');
        expect(tester.takeException(), isNull);
      }, () => MockClient(fixture.respond));
    });
  }

  for (final (id, role) in [
    ('CR-REPAUSE-035', UserRole.rezkaMaster),
    ('CR-REPAUSE-036', UserRole.aparatchi)
  ]) {
    testWidgets('$id Cut removes a rejected token without replaying the action',
        (tester) async {
      final fixture = _RePauseFixture(station: _rezkaId, role: role)
        ..reject = true
        ..resumeId = 'stale-cut';
      await http.runWithClient(() async {
        await fixture.open(tester);
        final before = fixture.lastSnapshot!;
        final key = find.byKey(const ValueKey('worker-re-pause'));
        expect(key, findsOneWidget);
        await tester.tap(key);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(fixture.phase, 'active');
        expect(
            find.textContaining('Qayta pauza tasdiqlanmadi'), findsOneWidget);
        await tester.longPress(
            find.byKey(const ValueKey('worker-order-$_inlineOrderId')));
        await tester.pumpAndSettle();
        expect(key, findsNothing);
        expect(fixture.mutations, hasLength(1));
        expect(fixture.mutations.single.url.path,
            endsWith('/production-maps/re-pause'));
        expect(jsonDecode(fixture.mutations.single.body), {
          'order_id': _inlineOrderId,
          'apparatus': _rezkaId,
          'resume_id': 'stale-cut'
        });
        expect(
            before.queueActionControls[_rezkaId]![_inlineOrderId]!.rePause!
                .resumeId,
            'stale-cut');
        expect(tester.takeException(), isNull);
      }, () => MockClient(fixture.respond));
    });
  }
}

void _registerCrossRoleStartTests() {
  for (final (id, viewer, owner) in [
    ('CR-CANCEL-003', UserRole.rezkaMaster, 'original-aparatchi'),
    ('CR-CANCEL-004', UserRole.aparatchi, 'original-master'),
    ('CR-CANCEL-005', UserRole.rezkaMaster, 'another-master'),
  ]) {
    testWidgets('$id Cut hides foreign Start but keeps the active order menu',
        (tester) async {
      final f = _CancelStartFixture(station: _rezkaId, role: viewer)
        ..cancelOwner = owner
        ..wipStatus = 'in_use';
      await http.runWithClient(() async {
        await f.open(tester);
        final row =
            f.lastSnapshot!.queueActionControls[_rezkaId]![_inlineOrderId]!;
        expect(row.contractValid, isTrue);
        expect(row.state, 'in_progress');
        expect(row.allowedActions, isNot(contains('start')));
        expect(row.cancelStart!.workerRef, owner);
        expect(AppSession.instance.profile!.role, viewer);
        expect(AppSession.instance.profile!.ref, isNot(owner));
        expect(find.byKey(const ValueKey('worker-temporary-pause')),
            findsOneWidget);
        expect(find.byKey(const ValueKey('worker-cancel-start')), findsNothing,
            reason: '$id must not grant another employee a rollback');
        expect(f.mutations, isEmpty);
        expect(f.phase, 'active');
        expect(f.wipStatus, 'in_use');
        expect(tester.takeException(), isNull);
      }, () => MockClient(f.respond));
    });
  }

  testWidgets(
      'CR-CANCEL-011 rejected checkpoint cannot reset the active Cut order',
      (tester) async {
    final f = _CancelStartFixture(station: _rezkaId)
      ..reject = true
      ..wipStatus = 'in_use';
    await http.runWithClient(() async {
      await f.open(tester);
      final first = f.lastSnapshot!
          .queueActionControls[_rezkaId]![_inlineOrderId]!.cancelStart!;
      final undo = find.byKey(const ValueKey('worker-cancel-start'));
      await tester.tap(undo);
      await tester.pumpAndSettle();
      expect(f.mutations, isEmpty);
      await tester
          .tap(find.byKey(const ValueKey('worker-cancel-start-confirm')));
      await _pumpTemporaryPauseUi(tester);
      expect(f.mutations, hasLength(1));
      expect(jsonDecode(f.mutations.single.body), {
        'order_id': _inlineOrderId,
        'apparatus': _rezkaId,
        'session_id': first.sessionId,
        'token': first.token
      });
      final current =
          f.lastSnapshot!.queueActionControls[_rezkaId]![_inlineOrderId]!;
      expect(current.state, 'in_progress');
      expect(current.cancelStart, isNull);
      expect(f.wipStatus, 'in_use');
      await tester.longPress(
          find.byKey(const ValueKey('worker-order-$_inlineOrderId')));
      await _pumpTemporaryPauseUi(tester);
      expect(undo, findsNothing);
      expect(f.mutations, hasLength(1));
      expect(tester.takeException(), isNull);
    }, () => MockClient(f.respond));
  });
}

class _CutStop extends _TemporaryPauseFixture {
  _CutStop(UserRole by, this.producerRole, this.producer)
      : super(station: _rezkaId, role: by);
  final String producerRole;
  final String producer;
  @override
  Map<String, dynamic> control({bool other = false}) {
    final row = super.control(other: other);
    if (!other && (phase == 'active' || phase == 'paused')) {
      row['work_activity'] = {
        'worker_role': producerRole,
        'worker_ref': producer,
        'state': phase == 'active' ? 'in_progress' : 'paused'
      };
    }
    return row;
  }
}

void _registerCrossRoleTemporaryTests() {
  const self = 'inline-new-shift';
  for (final (id, viewer, original, employee) in [
    ('CR-TEMP-003', UserRole.aparatchi, 'aparatchi', 'first-worker'),
    ('CR-TEMP-004', UserRole.rezkaMaster, 'rezka_master', self),
    ('CR-TEMP-005', UserRole.aparatchi, 'rezka_master', 'first-master'),
    ('CR-TEMP-006', UserRole.rezkaMaster, 'rezka_master', 'first-master'),
    ('CR-TEMP-007', UserRole.rezkaMaster, 'aparatchi', 'first-worker'),
  ]) {
    testWidgets(
        '$id Cut stopper sends the session grant and retains producer history',
        (tester) async {
      final f = _CutStop(viewer, original, employee)..wipStatus = 'in_use';
      await http.runWithClient(() async {
        await f.open(tester);
        final before =
            f.lastSnapshot!.queueActionControls[_rezkaId]![_inlineOrderId]!;
        expect(before.workActivity!.workerRole, original);
        expect(before.workActivity!.workerRef, employee);
        expect(
            before.workActivity!
                .belongsTo(role: userRoleToJson(viewer), ref: self),
            employee == self);
        expect(AppSession.instance.profile!.role, viewer);
        final key = find.byKey(const ValueKey('worker-temporary-pause'));
        expect(key, findsOneWidget, reason: '$id assigned operator stop');
        expect(find.byKey(const ValueKey('worker-re-pause')), findsNothing);
        await tester.tap(key);
        await _pumpTemporaryPauseUi(tester);
        expect(f.phase, 'paused');
        expect(f.wipStatus, 'in_use');
        expect(f.mutations, hasLength(1));
        final write = f.mutations.single;
        expect(
            write.url.path, '/v1/mobile/admin/production-maps/temporary-pause');
        expect(jsonDecode(write.body), {
          'order_id': _inlineOrderId,
          'apparatus': _rezkaId,
          'session_id': 'same-unfinished-roll',
          'token': f.pauseToken
        });
        expect(f.requests.where((r) => r.url.path.endsWith('/queue-action')),
            isEmpty);
        expect(before.state, 'in_progress');
        final after =
            f.lastSnapshot!.queueActionControls[_rezkaId]![_inlineOrderId]!;
        expect(after.temporarilyPaused, isTrue);
        expect(after.workActivity!.workerRef, employee);
        expect(after.workActivity!.workerRole, original);
        expect(after.workActivity!.state, 'paused');
        expect(after.temporaryPause, isNull);
        expect(after.rePause, isNull);
        dismissTopNotice();
        await _pumpTemporaryPauseUi(tester);
        await tester
            .tap(find.byKey(const ValueKey('worker-order-$_inlineOrderId')));
        await _pumpTemporaryPauseUi(tester);
        expect(find.byKey(const ValueKey('worker-temporarily-paused-status')),
            findsOneWidget);
        expect(tester.takeException(), isNull);
      }, () => MockClient(f.respond));
    });
  }
  for (final (id, viewer, original) in [
    ('CR-TEMP-012', UserRole.rezkaMaster, 'aparatchi'),
    ('CR-TEMP-013', UserRole.aparatchi, 'rezka_master'),
  ]) {
    testWidgets(
        '$id stale Cut stop does not retry or switch to measured output',
        (tester) async {
      final f = _CutStop(viewer, original, 'original')
        ..reject = true
        ..wipStatus = 'in_use';
      await http.runWithClient(() async {
        await f.open(tester);
        final key = find.byKey(const ValueKey('worker-temporary-pause'));
        await tester.tap(key);
        await _pumpTemporaryPauseUi(tester);
        expect(f.mutations, hasLength(1));
        expect(f.mutations.single.url.path, endsWith('/temporary-pause'));
        expect(f.phase, 'active');
        expect(f.wipStatus, 'in_use');
        expect(find.textContaining('Vaqtincha yechish tasdiqlanmadi'),
            findsOneWidget);
        final card =
            f.lastSnapshot!.queueActionControls[_rezkaId]![_inlineOrderId]!;
        expect(card.workActivity!.workerRef, 'original');
        expect(card.state, 'in_progress');
        expect(card.temporaryPause, isNull);
        dismissTopNotice();
        await _pumpTemporaryPauseUi(tester);
        await tester.longPress(
            find.byKey(const ValueKey('worker-order-$_inlineOrderId')));
        await _pumpTemporaryPauseUi(tester);
        expect(key, findsNothing);
        expect(f.mutations, hasLength(1));
        expect(tester.takeException(), isNull);
      }, () => MockClient(f.respond));
    });
  }
}

void _registerCrossRoleFinishTests() {
  for (final (id, viewer) in [
    ('CR-REOPEN-005', UserRole.aparatchi),
    ('CR-REOPEN-006', UserRole.rezkaMaster)
  ]) {
    testWidgets(
        '$id Cut reopens the original master frame for the incoming shift',
        (tester) async {
      final f = _ReactivationFixture(_rezkaId,
          producerRole: UserRole.rezkaMaster, viewerRole: viewer);
      await http.runWithClient(() async {
        await f.open(tester, actingWorkerRef: 'next-shift');
        expect(AppSession.instance.profile!.role, viewer);
        expect(AppSession.instance.profile!.ref, 'next-shift');
        await f.longPressTarget(tester);
        final history =
            f.requests.singleWhere((r) => r.url.path.endsWith('/wip-batches'));
        expect(history.url.queryParameters['producer_apparatus'], _rezkaId);
        expect(history.url.queryParameters.containsKey('own_worker'), isFalse);
        await tester.tap(
            find.byKey(const ValueKey('worker-reactivate-completed-work')));
        await _pumpCompletedWorkFrames(tester);
        final preview = f.requests
            .singleWhere((r) => r.url.path.endsWith('/reactivation/preview'));
        final selector = {
          'order_id': _ReactivationFixture.orderId,
          'apparatus': _rezkaId,
          'batch_id': _ReactivationFixture.batchId,
        };
        expect(jsonDecode(preview.body), selector);
        expect(f.writes, isEmpty);
        await tester
            .tap(find.byKey(const ValueKey('worker-reactivate-confirm')));
        await _pumpCompletedWorkFrames(tester);
        expect(jsonDecode(f.writes.single.body), {
          ...selector,
          'session_id': 'finished-session',
          'stage_node_id': f.stage,
          'token': 'fingerprint'
        });
        expect(f.requests.where((r) => r.url.path.endsWith('/queue-action')),
            isEmpty);
        expect(tester.takeException(), isNull);
      }, () => MockClient(f.respond));
    });
  }
  for (final (id, owner, viewer) in [
    ('CR-RECLOSE-004', UserRole.rezkaMaster, UserRole.aparatchi),
    ('CR-RECLOSE-005', UserRole.aparatchi, UserRole.rezkaMaster),
    ('CR-RECLOSE-006', UserRole.rezkaMaster, UserRole.rezkaMaster)
  ]) {
    testWidgets('$id Cut offers Resume and hides a foreign Reclose',
        (tester) async {
      final f =
          _RecloseFixture(station: _rezkaId, role: viewer, ownerRole: owner)
            ..owner = 'original'
            ..wipStatus = 'in_use';
      await f.run(tester, () async {
        // With no applicable management actions a long press already
        // opens the worker detail. A master gets a settings menu first.
        if (viewer == UserRole.aparatchi) {
          await f.open(tester);
        } else {
          await f.openDetail(tester);
        }
        final control =
            f.lastSnapshot!.queueActionControls[_rezkaId]![_inlineOrderId]!;
        expect(control.state, 'paused');
        expect(control.reclose!.workerRole, userRoleToJson(owner));
        expect(control.reclose!.workerRef, 'original');
        expect(AppSession.instance.profile!.role, viewer);
        expect(find.widgetWithText(FilledButton, 'Tugatish'), findsNothing);
        expect(_resumeWipButton(), findsOneWidget);
        expect(f.mutations, isEmpty);
        expect(f.wipStatus, 'in_use');
        expect(tester.takeException(), isNull);
        final close =
            find.byKey(const ValueKey('production-order-detail-close'));
        expect(close, findsOneWidget);
        await tester.tap(close);
        await _pumpRecloseTransition(tester);
        expect(find.byType(BottomSheet), findsNothing);
        expect(f.mutations, isEmpty);
        expect(tester.takeException(), isNull);
      });
    });
  }
}
