import '../../../core/production/production_day.dart';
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
  final time = DateTime.tryParse(raw?.trim() ?? '');
  return time == null
      ? ''
      : productionDateTimeLabel(time.millisecondsSinceEpoch ~/ 1000);
}

String rawSplitDuration(int? seconds) {
  if (seconds == null || seconds <= 0) return '';
  final duration = Duration(seconds: seconds);
  return [
    if (duration.inHours > 0) '${duration.inHours} soat',
    if (duration.inMinutes % 60 != 0) '${duration.inMinutes % 60} daq',
    if (seconds % 60 != 0) '${seconds % 60} son',
  ].join(' ');
}

/// Only a finished roll has a measured tail. Intermediate lane plans must
/// never be deducted from the physical length of the entire roll.
String? rawSplitOrderMetres(RawSplitRoll output) {
  final length = output.lengthM?.trim();
  if (length == null || length.isEmpty || output.lanes.length > 1) return null;
  final actual = output.astatka;
  if (actual == null) return rawSplitDisplay(length);
  final total = rawSplitQuantity(length);
  final tail = rawSplitQuantity(actual.metres, allowZero: true);
  return tail <= total ? rawSplitDisplayUnits(total - tail) : null;
}

String _two(int value) => value.toString().padLeft(2, '0');

String rawSplitIssueTime(DateTime createdAt) {
  final time = createdAt.toLocal();
  return '${_two(time.day)}.${_two(time.month)} '
      '${_two(time.hour)}:${_two(time.minute)}';
}
