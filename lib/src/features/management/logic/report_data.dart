import '../../shared/models/app_models.dart';
import 'report_condition.dart';

typedef RecordRow = Map<String, dynamic>;
typedef StageKey = (String, String, String);

String value(RecordRow row, String key) => row[key]?.toString().trim() ?? '';
List<RecordRow> rows(RecordRow data, String key) =>
    (data[key] as List? ?? const []).cast<RecordRow>();
StageKey stageKey(RecordRow r) =>
    (value(r, 'oid'), value(r, 'machine'), value(r, 'node'));

ReportStatus statusOf(String state) => switch (state) {
      'in_progress' || 'running' || 'active' => ReportStatus.running,
      'paused' || 'roll_detached' => ReportStatus.paused,
      'frozen' => ReportStatus.frozen,
      'completed' => ReportStatus.completed,
      _ => ReportStatus.pending,
    };

class ReportData {
  ReportData(this.data, this.conditions, List<AdminApparatus> catalog,
      Set<String> selected) {
    for (final a in catalog) {
      machines[a.id] = a.name;
      families[a.id] = a.family;
    }
    for (final c in conditions) {
      requested.addAll(c.workers);
    }
    final byOrder = <String, List<RecordRow>>{};
    for (final o in rows(data, 'orders')) {
      final id = value(o, 'oid');
      if (selected.isNotEmpty && !selected.contains(id)) continue;
      orders[id] = o;
      for (final s in rows(o, 'stages')) {
        final stage = {...s, 'oid': id};
        stages[stageKey(stage)] = stage;
        machines.putIfAbsent(value(s, 'machine'), () => value(s, 'title'));
      }
    }
    // Legacy rows without a node are safe to bind only when the machine
    // occurs exactly once on this order's route.
    void bindNode(RecordRow row) {
      if (value(row, 'node').isNotEmpty) return;
      final choices = stages.keys.where((k) =>
          k.$1 == row['oid'] && k.$2 == row['machine'] && k.$3.isNotEmpty);
      if (choices.length == 1) row['node'] = choices.single.$3;
    }

    for (final s in rows(data, 'states')) {
      if (!orders.containsKey(s['oid'])) continue;
      bindNode(s);
      final key = stageKey(s);
      stages.putIfAbsent(key, () => {...s}).addAll(s);
    }
    const sources = [
      'batches',
      'events',
      'leftovers',
      'plates',
      'history',
      'materials',
      'paint',
      'sessions',
      'pallets',
      'waste_bins',
      'scans'
    ];
    bool participant(String name, RecordRow row) =>
        !const {'events', 'paint', 'waste_bins', 'sessions'}.contains(name) ||
        value(row, 'role').isEmpty ||
        isOperator(row);
    for (final name in sources) {
      for (final r in rows(data, name)) {
        if (!orders.containsKey(r['oid'])) continue;
        final id = value(r, 'worker');
        if (!participant(name, r)) continue;
        if (name == 'batches' || name == 'events') {
          bindNode(r);
          stages.putIfAbsent(
              stageKey(r),
              () => {
                    'oid': r['oid'],
                    'machine': r['machine'],
                    'node': r['node']
                  });
        }
        if (id.isNotEmpty) {
          (byOrder[value(r, 'oid')] ??= []).add(r);
        }
      }
    }
    final routes = <String, List<RecordRow>>{};
    for (final s in stages.values) {
      (routes[value(s, 'oid')] ??= []).add(s);
    }
    for (final id in orders.keys.toList()) {
      final route = routes[id] ?? [];
      final work = byOrder[id] ?? [];
      bool matches(ReportCondition c, RecordRow s) =>
          (c.family == null || families[s['machine']] == c.family) &&
          (c.machines.isEmpty || c.machines.containsKey(s['machine'])) &&
          (c.statuses.isEmpty ||
              c.statuses.contains(statusOf(value(s, 'state')))) &&
          (c.workers.isEmpty ||
              work.any((r) =>
                  c.workers.containsKey(r['worker']) && sameStage(r, s)));
      var ok = true;
      for (final c in conditions.where((c) => !c.isEmpty)) {
        // Supplies and old scans can be recorded without a route node.
        if (_workerOnly(c)) {
          if (!work.any((r) => accepts(r, c))) {
            ok = false;
            break;
          }
          continue;
        }
        final matched = route.where((s) => matches(c, s)).toList();
        if (matched.isEmpty) {
          ok = false;
          break;
        }
        for (final s in matched) {
          (matchedStages[stageKey(s)] ??= []).add(c);
        }
      }
      if (!ok) orders.remove(id);
    }
    for (final name in sources) {
      for (final r in scoped(name)) {
        if (!participant(name, r)) continue;
        final id = value(r, 'worker');
        if (id.isEmpty) continue;
        final person =
            value(r, r.containsKey('producer') ? 'producer' : 'person');
        workers.putIfAbsent(
            id, () => requested[id] ?? (person.isEmpty ? id : person));
      }
    }
  }
  final RecordRow data;
  final List<ReportCondition> conditions;
  final machines = <String, String>{},
      families = <String, String>{},
      workers = <String, String>{},
      requested = <String, String>{};
  final orders = <String, RecordRow>{};
  final stages = <StageKey, RecordRow>{};
  final matchedStages = <StageKey, List<ReportCondition>>{};
  bool get filtered => conditions.any((c) => !c.isEmpty);
  bool get single => requested.length == 1;
  bool get empty => orders.isEmpty || (requested.isNotEmpty && workers.isEmpty);
  bool isOperator(RecordRow r) =>
      const {'aparatchi', 'rezka_master', 'worker'}.contains(r['role']);
  bool sameStage(RecordRow r, RecordRow s) =>
      r['machine'] == s['machine'] &&
      (value(r, 'node').isEmpty || r['node'] == s['node']);
  bool accepts(RecordRow r, ReportCondition c) =>
      c.workers.isEmpty || c.workers.containsKey(r['worker']);
  bool _workerOnly(ReportCondition c) =>
      c.workers.isNotEmpty &&
      c.machines.isEmpty &&
      c.statuses.isEmpty &&
      c.family == null;
  bool visible(RecordRow r) {
    if (!orders.containsKey(r['oid'])) return false;
    if (requested.isNotEmpty && !requested.containsKey(r['worker'])) {
      return false;
    }
    if (!filtered || conditions.any((c) => _workerOnly(c) && accepts(r, c))) {
      return true;
    }
    if (value(r, 'node').isNotEmpty) {
      return matchedStages[stageKey(r)]?.any((c) => accepts(r, c)) ?? false;
    }
    return matchedStages.entries.any((e) =>
        e.key.$1 == r['oid'] &&
        e.key.$2 == r['machine'] &&
        e.value.any((c) => accepts(r, c)));
  }

  Iterable<RecordRow> scoped(String key, [String? worker]) => rows(data, key)
      .where((r) => (worker == null || worker == r['worker']) && visible(r));
  String machine(dynamic id) => machines[id] ?? id?.toString() ?? '';
}
