import '../models/raw_material_split_models.dart';

String rawSplitTitle(RawSplitResult result) =>
    '${rawSplitDisplay(result.sourceKg)} → ${rawSplitDisplay(result.outputKg)} kg';

String rawSplitSubtitle(RawSplitResult result, {bool includeWarehouse = true}) {
  final parts = <String>[
    if (includeWarehouse && result.source.warehouse.trim().isNotEmpty)
      result.source.warehouse.trim(),
    '${result.outputs.length} rulon',
    '${rawSplitDisplay(result.wasteKg)} kg chiqindi',
  ];
  return parts.join(' • ');
}

String rawSplitTime(String? raw) {
  if (raw == null || raw.trim().isEmpty) {
    return '';
  }
  DateTime? time;
  try {
    time = DateTime.parse(raw.trim()).toLocal();
  } catch (_) {
    return raw.trim();
  }
  final now = DateTime.now();
  final clock = '${_two(time.hour)}:${_two(time.minute)}';
  if (time.year == now.year && time.month == now.month && time.day == now.day) {
    return clock;
  }
  return '${_two(time.day)}.${_two(time.month)} $clock';
}

String _two(int value) => value.toString().padLeft(2, '0');

String rawSplitIssueTime(DateTime createdAt) {
  final time = createdAt.toLocal();
  return '${_two(time.day)}.${_two(time.month)} '
      '${_two(time.hour)}:${_two(time.minute)}';
}
