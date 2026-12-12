import '../../../core/api/mobile_api.dart';
import '../../shared/models/app_models.dart';
import '../logic/user_directory.dart';

bool _directoryKindUsesWorkers(AdminUserKind? kind) {
  return false;
}

Future<AdminUserListPage> loadDirectoryPage({
  required String query,
  required AdminUserKind? selectedKind,
  required int limit,
  required int offset,
}) async {
  if (selectedKind == null || _directoryKindUsesWorkers(selectedKind)) {
    return const AdminUserListPage(items: [], hasMore: false);
  }
  return MobileApi.instance.adminUserList(
    query: query,
    limit: limit,
    offset: offset,
    role: directoryRoleQuery(selectedKind),
  );
}

Future<List<AdminWorker>> loadDirectoryWorkers({
  required String query,
  required AdminUserKind? selectedKind,
}) async {
  if (!_directoryKindUsesWorkers(selectedKind)) {
    return const <AdminWorker>[];
  }
  return MobileApi.instance.adminWorkers(
    query: query,
    role: directoryRoleQuery(selectedKind!),
  );
}

Future<List<AdminRoleAssignment>> loadDirectoryAssignments(
  AdminUserKind? selectedKind, {
  required bool salesManager,
}) async {
  if (salesManager || selectedKind == AdminUserKind.worker) {
    return const [];
  }
  return MobileApi.instance.adminRoleAssignments();
}
