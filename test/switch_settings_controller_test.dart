import 'dart:async';

import 'package:accord_mobile_v2/src/core/session/state/app_session.dart';
import 'package:accord_mobile_v2/src/features/admin/state/switch_settings_controller.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  SessionProfile profile(UserRole role, String ref) => SessionProfile(
      role: role,
      ref: ref,
      displayName: '',
      legalName: '',
      avatarUrl: '',
      phone: '');
  setUp(() {
    AppSession.instance.profile = profile(UserRole.admin, 'A');
  });
  tearDown(() {
    AppSession.instance.profile = null;
  });

  test('unauthorized views never read or write', () async {
    AppSession.instance.profile = profile(UserRole.supplier, 'B');
    final state =
        SwitchSettingsController<bool>(() async => fail('unexpected read'));
    addTearDown(state.dispose);
    expect(state.canManage, isFalse);
    await state.load();
    await state.save(() async => fail('unexpected write'),
        onResult: (_) => fail('unexpected callback'));
    expect(state.value, isNull);
    expect(state.loadFailed, isFalse);
  });

  test('a late read is discarded when another admin signs in', () async {
    final read = Completer<bool>();
    final state = SwitchSettingsController<bool>(() => read.future);
    addTearDown(state.dispose);
    final pending = state.load();
    AppSession.instance.profile = profile(UserRole.admin, 'B');
    read.complete(true);
    await pending;
    expect(state.value, isNull);
    expect(state.canManage, isFalse);
  });

  test('saves serialize and a failed write reads back the actual server value',
      () async {
    AppSession.instance.profile = profile(UserRole.brigader, 'B');
    var reads = 0;
    final state = SwitchSettingsController<bool>(() async => ++reads > 1);
    addTearDown(state.dispose);
    await state.load();
    expect(state.value, isFalse);
    final write = Completer<bool>();
    final results = <bool>[];
    final first = state.save(() => write.future, onResult: results.add);
    await state.save(() async => true, onResult: results.add);
    write.completeError(TimeoutException('lost reply'));
    await first;
    expect(results, [false]);
    expect(state.value, isTrue);
    expect(state.busy, isFalse);
    expect(reads, 2);
  });

  test('disposing suppresses a late write and its feedback', () async {
    final state = SwitchSettingsController<bool>(() async => false);
    await state.load();
    final pending =
        state.save(() async => true, onResult: (_) => fail('late callback'));
    state.dispose();
    await pending;
    expect(state.value, isFalse);
  });
}
