import '../../../core/api/mobile_api.dart';
import '../../catalog/models/item_group_tree_entry.dart';

List<String> rawMaterialGroupsFrom(List<ItemGroupTreeEntry> entries) {
  final groups = <String>{};
  for (final entry in entries) {
    if (entry.parentItemGroup.trim().toLowerCase() != 'homashyo') {
      continue;
    }
    final name = entry.itemGroupName.trim().isNotEmpty
        ? entry.itemGroupName.trim()
        : entry.name.trim();
    if (name.isNotEmpty) {
      groups.add(name);
    }
  }
  final sorted = groups.toList(growable: false);
  sorted
      .sort((left, right) => left.toLowerCase().compareTo(right.toLowerCase()));
  return sorted;
}

List<AdminRawMaterialRequirementGroup> effectiveRequirementGroupsFor(
  AdminRawMaterialRule rule,
) {
  if (rule.requirementGroups.isNotEmpty) {
    return [
      for (final group in rule.requirementGroups)
        if (group.name.trim().isNotEmpty)
          AdminRawMaterialRequirementGroup(
            name: group.name.trim(),
            itemGroups: _normalizedUnique([
              group.name,
              ...group.itemGroups,
            ]),
            minRequiredCount: group.minRequiredCount,
          ),
    ];
  }
  return [
    for (final group in rule.itemGroups)
      if (group.trim().isNotEmpty)
        AdminRawMaterialRequirementGroup(
          name: group.trim(),
          itemGroups: [group.trim()],
        ),
  ];
}

List<String> _normalizedUnique(Iterable<String> values) {
  final seen = <String>{};
  final normalized = <String>[];
  for (final value in values) {
    final item = value.trim();
    final key = item.toLowerCase();
    if (item.isEmpty || seen.contains(key)) {
      continue;
    }
    seen.add(key);
    normalized.add(item);
  }
  return normalized;
}

List<String> itemGroupsFromRequirementGroups(
  List<AdminRawMaterialRequirementGroup> groups,
) {
  return _normalizedUnique([
    for (final group in groups) ...[
      group.name,
      ...group.itemGroups,
    ],
  ]);
}

String requirementGroupsSummary(
  List<AdminRawMaterialRequirementGroup> groups,
) {
  return groups.map(_requirementGroupSummary).join(', ');
}

String _requirementGroupSummary(AdminRawMaterialRequirementGroup group) {
  final options = _normalizedUnique([group.name, ...group.itemGroups]);
  if (options.length <= 1) {
    return group.name.trim();
  }
  return '${group.name.trim()} (${options.join(' yoki ')})';
}
