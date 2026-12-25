String stockCoverage(double quantity, double? used30) {
  if (used30 == null || used30 <= 0) return '30 kunlik sarf yo‘q';
  final days = quantity * 30 / used30;
  return days < 1 ? '1 kundan kam' : '≈ ${days.round()} kun';
}
