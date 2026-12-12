import '../../../../core/api/mobile_api.dart' show CalculateMaterial;

List<CalculateMaterial> materialPickerPage(
  List<CalculateMaterial> materials,
  String query,
  int offset,
  int limit,
) {
  final normalizedQuery = _normalizeMaterialKey(query);
  final filtered = materials.where((material) {
    if (!material.active) {
      return false;
    }
    if (normalizedQuery.isEmpty) {
      return true;
    }
    return _normalizeMaterialKey(material.name).contains(normalizedQuery);
  }).toList(growable: false);
  if (offset >= filtered.length) {
    return const <CalculateMaterial>[];
  }
  return filtered.skip(offset).take(limit).toList(growable: false);
}

String _normalizeMaterialKey(String value) {
  return value.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
}
