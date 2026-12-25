import 'dart:convert';
import 'dart:typed_data';

import '../../raw_material_split/models/raw_material_split_models.dart'
    show rawSplitQuantity, rawSplitDisplayUnits;

typedef WorkRow = Map<String, dynamic>;
typedef StaffKey = (String, String);
typedef MachineKey = (String, String);

String _text(Object? v) => v?.toString().trim() ?? '';

StaffKey staffKey(WorkRow person) =>
    (_text(person['role']), _text(person['id']));

BigInt? _amount(Object? value) {
  if (value == null) return null;
  final text = value is num ? value.toStringAsFixed(6) : value.toString();
  return rawSplitQuantity(text, allowZero: true);
}

String workAmount(Object? value) {
  final amount = _amount(value);
  return amount == null ? '' : rawSplitDisplayUnits(amount);
}

/// One worker, one area, one apparatus. Unknown machines are a list only.
class StaffMachineWork {
  StaffMachineWork(this.key, this.name);

  final MachineKey key;
  final String name;
  final rows = <WorkRow>[];
  final totals = <String, BigInt>{};
  final missing = <String, int>{};
  bool get identified => key.$2.isNotEmpty;

  void add(WorkRow row) {
    rows.add(row);
    if (!identified && rows.length > 1) {
      totals.clear();
      missing.clear();
      return;
    }
    final waste = row['kind'] == 'waste';
    for (final field in waste ? const ['waste'] : const ['kg', 'meters']) {
      final amount = _amount(row[waste ? 'kg' : field]);
      if (amount == null) {
        missing[field] = (missing[field] ?? 0) + 1;
      } else {
        totals[field] = (totals[field] ?? BigInt.zero) + amount;
      }
    }
  }

  String? quantity(String field) {
    final amount = totals[field];
    return amount == null
        ? null
        : '${rawSplitDisplayUnits(amount)} ${field == 'meters' ? 'm' : 'kg'}';
  }
}

class StaffWork {
  final entries = <StaffKey, Map<MachineKey, StaffMachineWork>>{};
  final labels = <MachineKey, String>{};

  StaffWork(List<WorkRow> staff, List<WorkRow> metrics) {
    final owners = <String, Set<StaffKey>>{};
    for (final person in staff) {
      final key = staffKey(person);
      if (key.$2.isNotEmpty) (owners[key.$2] ??= {}).add(key);
    }
    for (final row in metrics) {
      if (row['kind'] != 'output' && row['kind'] != 'waste') continue;
      final id = _text(row['person_id']);
      final candidates = owners[id];
      if (candidates == null) continue;
      final role = _text(row['person_role']);
      if (role.isEmpty && candidates.length != 1) continue;
      final person = role.isEmpty ? candidates.single : (role, id);
      if (!candidates.contains(person)) continue;
      final machine = (_text(row['area']), _text(row['apparatus_id']));
      final name = _text(row['machine']);
      final label = machine.$2.isEmpty
          ? 'Apparat ko‘rsatilmagan'
          : name.isEmpty
              ? machine.$2
              : name;
      final groups = entries[person] ??= {};
      final group = groups[machine] ??= StaffMachineWork(machine, label);
      labels.putIfAbsent(machine, () => label);
      final rolls = row['rolls'];
      if (row['kind'] == 'output' && rolls is List && rolls.isNotEmpty) {
        // Split output replaces the parent amount. Never count both.
        for (final roll in rolls.cast<WorkRow>()) {
          group.add({
            ...row,
            ...roll,
            'rolls': null,
            if (_text(roll['order_id']).isEmpty) 'order_id': row['order_id'],
            if (_text(roll['item']).isEmpty) 'item': row['item'],
          });
        }
      } else {
        group.add(row);
      }
    }
    final seen = <String>{};
    final duplicate = labels.values.where((name) => !seen.add(name)).toSet();
    labels.updateAll((key, name) =>
        duplicate.contains(name) ? '$name · ${key.$1} ${key.$2}'.trim() : name);
  }
}

Uint8List staffWorkCsv(WorkRow person, Iterable<StaffMachineWork> groups) {
  final csv = StringBuffer('\ufeff');
  String cell(Object? value) {
    var text = _text(value);
    if (RegExp(r'^[=+@-]').hasMatch(text)) text = "'$text";
    return '"${text.replaceAll('"', '""')}"';
  }

  void line(List<Object?> values) =>
      csv.write('${values.map(cell).join(",")}\r\n');
  line([
    'Xodim ID',
    'Xodim',
    'Rol',
    'Bo‘lim ID',
    'Apparat ID',
    'Uskuna yoki ombor',
    'Vaqt',
    'Turi',
    'Buyurtma',
    'Mahsulot yoki sabab',
    'Netto kg',
    'Metr',
    'Chiqindi kg',
    'Brutto kg',
    'Bobina kg',
    'Shtrix-kod',
    'Manba',
    'Bichim ID',
    'Boshlanish'
  ]);
  for (final group in groups) {
    for (final r in group.rows) {
      final waste = r['kind'] == 'waste';
      line([
        person['id'],
        person['card']?['name'] ?? person['name'],
        person['role'],
        group.key.$1,
        group.key.$2,
        r['machine'],
        r['stamp'],
        waste ? 'Chiqindi' : 'Ish',
        r['order_id'],
        r['item'],
        if (waste) '' else workAmount(r['kg']),
        workAmount(r['meters']),
        if (waste) workAmount(r['kg']) else '',
        r['gross_kg'],
        r['bobina_kg'],
        r['barcode'],
        r['id'],
        r['job_id'],
        r['started_at']
      ]);
    }
  }
  return Uint8List.fromList(utf8.encode(csv.toString()));
}
