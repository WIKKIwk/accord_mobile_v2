import '../../shared/models/app_models.dart';

enum ReportStatus { pending, running, paused, frozen, completed }

/// Alternatives within one field. Separate conditions describe stages of
/// the same order and are joined with AND.
class ReportCondition {
  ReportCondition();

  ReportCondition.copy(ReportCondition other) {
    family = other.family;
    machines.addAll(other.machines);
    workers.addAll(other.workers);
    statuses.addAll(other.statuses);
  }

  String? family;
  final machines = <String, String>{};
  final workers = <String, String>{};
  final statuses = <ReportStatus>{};

  Map<String, Object> toJson() => {
        if (family != null) 'family': family!,
        'machines': machines.keys.toList(),
        'workers': workers.keys.toList(),
        'statuses': statuses.map((s) => s.name).toList(),
      };

  bool get isEmpty =>
      family == null && machines.isEmpty && workers.isEmpty && statuses.isEmpty;

  void selectFamily(String? value, List<AdminApparatus> catalog) {
    family = value;
    if (value == null) return;
    final valid =
        catalog.where((a) => a.family == value).map((a) => a.id).toSet();
    machines.removeWhere((id, _) => !valid.contains(id));
  }
}
