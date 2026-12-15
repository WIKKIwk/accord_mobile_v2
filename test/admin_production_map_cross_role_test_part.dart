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
