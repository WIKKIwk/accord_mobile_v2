import 'package:accord_mobile_v2/src/features/directory/data/user_directory_repository.dart';
import 'package:accord_mobile_v2/src/features/directory/logic/user_directory.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const buyer = AdminUserListEntry(
      id: 'B-1',
      name: 'Akmal',
      phone: '123',
      kind: AdminUserKind.customer,
      principalRole: UserRole.customer,
      roleLabelOverride: 'Buyer');
  const supplier = AdminUserListEntry(
      id: 'M-1',
      name: 'Madina',
      phone: '456',
      kind: AdminUserKind.customer,
      principalRole: UserRole.customer,
      avatarUrl: 'photo',
      blocked: true);
  const material = AdminUserListEntry(
      id: 'M-2',
      name: 'Second',
      phone: '789',
      kind: AdminUserKind.materialTaminotchi,
      principalRole: UserRole.materialTaminotchi);

  List<AdminUserListEntry> visible(AdminUserKind? kind) =>
      visibleDirectoryEntries(
        kind: kind,
        items: const [buyer, supplier],
        workers: const [
          AdminWorker(id: 'W-1', name: 'Bobur', level: '  Usta ')
        ],
        exitingItems: const [material],
        assignments: const [
          AdminRoleAssignment(
              principalRole: UserRole.customer,
              principalRef: ' m-1 ',
              roleId: 'material_taminotchi')
        ],
        materialSupplierLabel: 'Material',
      );

  test('material assignments keep legacy users out of the customer list', () {
    expect(visible(null), isEmpty);
    expect(visible(AdminUserKind.customer), [buyer]);
    final rows = visible(AdminUserKind.materialTaminotchi);
    expect(rows.map((item) => item.id), ['M-1', 'M-2']);
    expect(rows.first.principalRole, UserRole.materialTaminotchi);
    expect(rows.first.kind, AdminUserKind.materialTaminotchi);
    expect(rows.first.avatarUrl, 'photo');
    expect(rows.first.blocked, isTrue);
    expect(rows.first.roleLabelOverride, 'Material');
    expect(rows.last, same(material));
  });

  test('worker records keep their level and operator role', () {
    final worker = visible(AdminUserKind.worker).single;
    expect(worker.id, 'W-1');
    expect(worker.roleLabelOverride, 'Usta');
    expect(worker.principalRole, UserRole.aparatchi);
    expect(visible(AdminUserKind.supplier), isEmpty);
  });

  test('directory search matches names, ids, phones and role labels', () {
    for (final query in [' AKM ', 'b-1', '123', 'buyer', '  ']) {
      expect(matchesDirectorySearch(buyer, query), isTrue, reason: query);
    }
    expect(matchesDirectorySearch(buyer, '456'), isFalse);
  });

  test('each user kind has its own server filter', () {
    expect(directoryRoleQuery(AdminUserKind.materialTaminotchi),
        'material_taminotchi');
    expect(directoryRoleQuery(AdminUserKind.salesManager), 'sales_manager');
    expect(AdminUserKind.values.map(directoryRoleQuery).toSet().length,
        AdminUserKind.values.length);
  });

  test('sales managers and the worker tab skip role assignment requests',
      () async {
    expect(
        await loadDirectoryAssignments(AdminUserKind.customer,
            salesManager: true),
        isEmpty);
    expect(
        await loadDirectoryAssignments(AdminUserKind.worker,
            salesManager: false),
        isEmpty);
    final page = await loadDirectoryPage(
        query: '', selectedKind: null, limit: 20, offset: 0);
    expect(page.items, isEmpty);
    expect(page.hasMore, isFalse);
  });
}
