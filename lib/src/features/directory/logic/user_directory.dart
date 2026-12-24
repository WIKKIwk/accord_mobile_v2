import '../../shared/models/app_models.dart';

String directoryRoleQuery(AdminUserKind kind) {
  return switch (kind) {
    AdminUserKind.werka => 'werka',
    AdminUserKind.customer => 'customer',
    AdminUserKind.supplier => 'supplier',
    AdminUserKind.materialTaminotchi => 'material_taminotchi',
    AdminUserKind.worker => 'worker',
    AdminUserKind.qolipchi => 'qolipchi',
    AdminUserKind.boyoqchi => 'boyoqchi',
    AdminUserKind.tayyorlovMasteri => 'tayyorlov_masteri',
    AdminUserKind.homashyoRezkachi => 'homashyo_rezkachi',
    AdminUserKind.brigader => 'brigader',
    AdminUserKind.rezkaMaster => 'rezka_master',
    AdminUserKind.metalayzer => 'metalayzer',
    AdminUserKind.hr => 'hr',
    AdminUserKind.director => 'director',
    AdminUserKind.chiqindiQabulchi => 'chiqindi_qabulchi',
    AdminUserKind.salesManager => 'sales_manager',
  };
}

bool matchesDirectorySearch(AdminUserListEntry item, String query) {
  final needle = query.trim().toLowerCase();
  if (needle.isEmpty) {
    return true;
  }
  return item.name.toLowerCase().contains(needle) ||
      item.phone.toLowerCase().contains(needle) ||
      item.id.toLowerCase().contains(needle) ||
      item.roleLabel.toLowerCase().contains(needle);
}

bool _assignmentIsMaterialTaminotchi(AdminRoleAssignment assignment) {
  return assignment.principalRole == UserRole.materialTaminotchi ||
      assignment.roleId.trim() == 'material_taminotchi';
}

AdminUserListEntry _materialTaminotchiEntry(
  AdminUserListEntry item,
  String materialSupplierLabel,
) {
  if (item.kind == AdminUserKind.materialTaminotchi &&
      item.principalRole == UserRole.materialTaminotchi) {
    return item;
  }
  return AdminUserListEntry(
    id: item.id,
    name: item.name,
    phone: item.phone,
    kind: AdminUserKind.materialTaminotchi,
    avatarUrl: item.avatarUrl,
    principalRole: UserRole.materialTaminotchi,
    blocked: item.blocked,
    roleLabelOverride: materialSupplierLabel,
  );
}

List<AdminUserListEntry> visibleDirectoryEntries({
  required AdminUserKind? kind,
  required Iterable<AdminUserListEntry> items,
  required Iterable<AdminUserListEntry> exitingItems,
  required Iterable<AdminWorker> workers,
  required Iterable<AdminRoleAssignment> assignments,
  required String materialSupplierLabel,
}) {
  if (kind == null) return const [];
  final supplierRefs = {
    if (kind == AdminUserKind.materialTaminotchi ||
        kind == AdminUserKind.customer)
      for (final assignment in assignments)
        if (_assignmentIsMaterialTaminotchi(assignment))
          assignment.principalRef.trim().toLowerCase(),
  };

  bool matches(AdminUserListEntry item) {
    if (kind != AdminUserKind.materialTaminotchi &&
        kind != AdminUserKind.customer) {
      return item.kind == kind;
    }
    final supplier = item.kind == AdminUserKind.materialTaminotchi ||
        item.principalRole == UserRole.materialTaminotchi ||
        supplierRefs.contains(item.id.trim().toLowerCase());
    return kind == AdminUserKind.materialTaminotchi
        ? supplier
        : item.kind == AdminUserKind.customer && !supplier;
  }

  // Keep rows being animated out in their original role group.
  return [
    if (kind == AdminUserKind.worker)
      for (final worker in workers)
        AdminUserListEntry(
          id: worker.id,
          name: worker.name,
          phone: worker.phone,
          kind: AdminUserKind.worker,
          principalRole: UserRole.aparatchi,
          roleLabelOverride: worker.level.trim(),
        ),
    for (final item in items.followedBy(exitingItems))
      if (matches(item))
        kind == AdminUserKind.materialTaminotchi
            ? _materialTaminotchiEntry(item, materialSupplierLabel)
            : item,
  ];
}
