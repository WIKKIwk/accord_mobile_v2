/// Ignore case and whitespace, keeping the first spelling of each name.
List<String> normalizeAssignmentValues(Iterable<String> values) {
  final byKey = <String, String>{};
  for (final value in values) {
    final normalized = value.trim();
    if (normalized.isNotEmpty) {
      byKey.putIfAbsent(normalized.toLowerCase(), () => normalized);
    }
  }
  final result = byKey.values.toList(growable: false);
  result
      .sort((left, right) => left.toLowerCase().compareTo(right.toLowerCase()));
  return result;
}

bool sameAssignmentValues(Iterable<String> left, Iterable<String> right) {
  Set<String> keys(Iterable<String> values) => values
      .map((value) => value.trim().toLowerCase())
      .where((value) => value.isNotEmpty)
      .toSet();

  final leftKeys = keys(left);
  final rightKeys = keys(right);
  return leftKeys.length == rightKeys.length && leftKeys.containsAll(rightKeys);
}
