import 'catalog_access.dart';

String? matchingCatalogValue(String current, Iterable<String> available) {
  final key = current.trim().toLowerCase();
  for (final value in available) {
    if (value.trim().toLowerCase() == key) return value;
  }
  return null;
}

String selectedItemGroup(String current, List<String> groups) {
  if (current.trim().isNotEmpty) {
    final match = matchingCatalogValue(current, groups);
    if (match != null) return match;
  }
  if (groups.contains('All Item Groups')) return 'All Item Groups';
  return groups.isEmpty ? '' : groups.first;
}

enum ItemCreationError { restrictedGroup, missingName, missingCustomer }

ItemCreationError? validateItemCreation({
  required CatalogAccess access,
  required bool requiresCustomer,
  required String name,
  required bool hasCustomer,
}) {
  if (!access.canCreateInGroup(requiresCustomer: requiresCustomer)) {
    return ItemCreationError.restrictedGroup;
  }
  if (requiresCustomer && name.trim().isEmpty) {
    return ItemCreationError.missingName;
  }
  if (requiresCustomer && !hasCustomer) {
    return ItemCreationError.missingCustomer;
  }
  return null;
}
