String rawMaterialBarcodeFromQr(String raw) {
  final value = raw.trim();
  if (value.isEmpty) {
    return '';
  }
  final uri = Uri.tryParse(value);
  // A mold/material code is opaque text, not a relative URL path. In
  // particular, keep codes such as "Milano Premium 30/40" intact.
  if (uri != null && uri.hasScheme && uri.hasAuthority && uri.host.isNotEmpty) {
    for (final key in const ['barcode', 'epc', 'qr']) {
      final candidate = uri.queryParameters[key]?.trim();
      if (candidate != null && candidate.isNotEmpty) {
        return candidate;
      }
    }
    if (uri.pathSegments.isNotEmpty) {
      final last = uri.pathSegments.last.trim();
      if (last.isNotEmpty) {
        return last;
      }
    }
  }
  return value;
}
