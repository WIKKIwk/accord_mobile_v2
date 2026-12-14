// Production reports follow Asia/Tashkent, independent of the device zone.
const _tashkentOffset = Duration(hours: 5);

DateTime productionToday() {
  final now = DateTime.now().toUtc().add(_tashkentOffset);
  return DateTime(now.year, now.month, now.day);
}

({int from, int until}) productionDayRange(DateTime date) {
  final start =
      DateTime.utc(date.year, date.month, date.day).subtract(_tashkentOffset);
  final from = start.millisecondsSinceEpoch ~/ 1000;
  return (from: from, until: from + Duration.secondsPerDay);
}

String productionDateTimeLabel(int unixSeconds, {bool includeDate = true}) {
  if (unixSeconds <= 0) return '';
  final time =
      DateTime.fromMillisecondsSinceEpoch(unixSeconds * 1000, isUtc: true)
          .add(_tashkentOffset);
  String two(int value) => value.toString().padLeft(2, '0');
  final clock = '${two(time.hour)}:${two(time.minute)}';
  if (!includeDate) return clock;
  return '${two(time.day)}.${two(time.month)}.${time.year} $clock';
}

bool productionDayIncludes(({int from, int until}) range, int start, int end) {
  final first = start > 0 ? start : end;
  final last = end > 0 ? end : start;
  return (first < last ? first : last) < range.until &&
      (last > first ? last : first) >= range.from;
}
