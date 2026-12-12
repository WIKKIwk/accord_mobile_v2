import '../../../shared/models/app_models.dart';

class WorkerWatchTab {
  const WorkerWatchTab.orders()
      : apparatus = null,
        isOrders = true,
        isCompleted = false;

  const WorkerWatchTab.apparatus(this.apparatus)
      : isOrders = false,
        isCompleted = false;

  const WorkerWatchTab.completed()
      : apparatus = null,
        isOrders = false,
        isCompleted = true;
  final AdminApparatus? apparatus;
  final bool isOrders;
  final bool isCompleted;
}

List<AdminApparatus> _workerWatchApparatusOrder({
  required List<AdminApparatus> apparatus,
  required Iterable<String> assignedApparatus,
}) {
  final ordered = List<AdminApparatus>.from(apparatus);
  final index = _initialWatchApparatusIndex(
    apparatus: ordered,
    assignedApparatus: assignedApparatus,
  );
  if (index > 0) {
    final assigned = ordered.removeAt(index);
    ordered.insert(0, assigned);
  }
  return ordered;
}

List<WorkerWatchTab> workerWatchTabs({
  required List<AdminApparatus> apparatus,
  required Iterable<String> assignedApparatus,
  required bool includeOrders,
}) {
  final ordered = _workerWatchApparatusOrder(
    apparatus: apparatus,
    assignedApparatus: assignedApparatus,
  );
  return [
    if (includeOrders) const WorkerWatchTab.orders(),
    if (ordered.isNotEmpty) WorkerWatchTab.apparatus(ordered.first),
    const WorkerWatchTab.completed(),
    for (final item in ordered.skip(1)) WorkerWatchTab.apparatus(item),
  ];
}

int _initialWatchApparatusIndex({
  required List<AdminApparatus> apparatus,
  required Iterable<String> assignedApparatus,
}) {
  final assigned = assignedApparatus
      .map((item) => item.trim())
      .where((item) => item.isNotEmpty);
  for (final item in assigned) {
    final index = apparatus.indexWhere((entry) => entry.id.trim() == item);
    if (index >= 0) {
      return index;
    }
  }
  return 0;
}

bool isAssignedWatchApparatus(
  AdminApparatus apparatus, {
  required Iterable<String> assignedApparatus,
}) {
  final apparatusId = apparatus.id.trim();
  return apparatusId.isNotEmpty &&
      assignedApparatus.any((item) => apparatusId == item.trim());
}
