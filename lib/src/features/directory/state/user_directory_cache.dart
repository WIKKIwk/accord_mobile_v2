import 'package:flutter/foundation.dart';

import '../../shared/models/app_models.dart';

class UserDirectoryCache extends ChangeNotifier {
  static final instance = UserDirectoryCache();

  UserDirectorySnapshot? _snapshot;

  void save(UserDirectorySnapshot snapshot) {
    _snapshot = snapshot;
  }

  UserDirectorySnapshot? read({
    required String readScope,
    required int sessionRevision,
  }) {
    final value = _snapshot;
    if (value != null &&
        (value.readScope != readScope ||
            value.sessionRevision != sessionRevision)) {
      _snapshot = null;
    }
    return _snapshot;
  }

  void invalidate() {
    _snapshot = null;
    notifyListeners();
  }
}

class UserDirectorySnapshot {
  UserDirectorySnapshot({
    required this.readScope,
    required this.sessionRevision,
    required List<AdminUserListEntry> items,
    required List<AdminWorker> workers,
    required List<AdminRoleAssignment> assignments,
    required this.hasMore,
    required this.offset,
    required this.query,
    required this.selectedKind,
  })  : items = List.unmodifiable(items),
        workers = List.unmodifiable(workers),
        assignments = List.unmodifiable(assignments);

  final String readScope;
  final int sessionRevision;
  final List<AdminUserListEntry> items;
  final List<AdminWorker> workers;
  final List<AdminRoleAssignment> assignments;
  final bool hasMore;
  final int offset;
  final String query;
  final AdminUserKind? selectedKind;
}
