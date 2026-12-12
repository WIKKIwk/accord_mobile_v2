String orderTypeLabel(String raw) {
  switch (raw.trim().toLowerCase()) {
    case 'paket':
      return 'Paket';
    case 'rulo':
    case 'rulon':
      return 'Rulon';
    case 'flexo':
      return 'Flexo';
    default:
      return raw.trim();
  }
}

String resolveProductCode(Iterable<String> values) {
  for (final value in values) {
    final trimmed = value.trim();
    if (trimmed.isNotEmpty) {
      return trimmed;
    }
  }
  return 'zakaz';
}
