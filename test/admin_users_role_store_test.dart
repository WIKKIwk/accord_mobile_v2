import 'package:accord_mobile_v2/src/features/directory/state/directory_role_store.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    DirectoryRoleStore.instance.clearCache();
  });

  test('saves and restores selected role', () async {
    final store = DirectoryRoleStore.instance;

    await store.saveRole(AdminUserKind.werka);
    expect(store.cachedRole, AdminUserKind.werka);

    store.clearCache();
    expect(store.cachedRole, isNull);

    await store.loadSavedRole();
    expect(store.cachedRole, AdminUserKind.werka);
  });

  test('parses role names case-insensitively', () {
    expect(DirectoryRoleStore.parseKind('customer'), AdminUserKind.customer);
    expect(DirectoryRoleStore.parseKind('WERKA'), AdminUserKind.werka);
    expect(DirectoryRoleStore.parseKind('unknown_role'), isNull);
  });
}
