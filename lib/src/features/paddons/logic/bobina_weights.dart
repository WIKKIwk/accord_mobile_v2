int bobinaWeightUnits(double? kg) {
  // Match the six decimal places used to store kilograms in PostgreSQL.
  final units =
      kg != null && kg.isFinite && kg > 0 ? (kg * 1000000).round() : 0;
  return units > 0 ? units : 0;
}

/// Each entry represents a physical WIP, regardless of length or kadr count.
({Map<int, int> counts, int unknownCount}) groupBobinaWeights(
  Iterable<double?> weightsKg,
) {
  final counts = <int, int>{};
  var unknownCount = 0;
  for (final kg in weightsKg) {
    final units = bobinaWeightUnits(kg);
    if (units == 0) {
      unknownCount++;
    } else {
      counts.update(units, (count) => count + 1, ifAbsent: () => 1);
    }
  }
  return (counts: counts, unknownCount: unknownCount);
}
