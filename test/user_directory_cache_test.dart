import 'package:accord_mobile_v2/src/features/directory/state/user_directory_cache.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const user = AdminUserListEntry(
      id: 'u1', name: 'One', phone: '', kind: AdminUserKind.customer);
  UserDirectorySnapshot snapshot(List<AdminUserListEntry> items) =>
      UserDirectorySnapshot(
        readScope: 'account A',
        sessionRevision: 1,
        items: items,
        workers: [],
        assignments: [],
        hasMore: true,
        offset: 1,
        query: 'one',
        selectedKind: AdminUserKind.customer,
      );

  test(
      'directory saves an immutable snapshot without reloading until invalidated',
      () {
    final cache = UserDirectoryCache();
    addTearDown(cache.dispose);
    var notifications = 0;
    cache.addListener(() => notifications++);
    final items = [user];
    cache.save(snapshot(items));
    items.clear();
    final result = cache.read(readScope: 'account A', sessionRevision: 1)!;
    expect(result.items, [user]);
    expect(result.items.clear, throwsUnsupportedError);
    expect(result.offset, 1);
    expect(result.query, 'one');
    expect(result.hasMore, isTrue);
    expect(result.selectedKind, AdminUserKind.customer);
    expect(notifications, 0);
    cache.invalidate();
    expect(notifications, 1);
    expect(cache.read(readScope: 'account A', sessionRevision: 1), isNull);
    cache.invalidate();
    expect(notifications, 2);
  });

  test('account switch or session renewal evicts the cached users', () {
    final cache = UserDirectoryCache();
    addTearDown(cache.dispose);
    cache.save(snapshot([user]));
    expect(cache.read(readScope: 'account B', sessionRevision: 1), isNull);
    expect(cache.read(readScope: 'account A', sessionRevision: 1), isNull);
    cache.save(snapshot([user]));
    expect(cache.read(readScope: 'account A', sessionRevision: 2), isNull);
    expect(cache.read(readScope: 'account A', sessionRevision: 1), isNull);
  });
}
