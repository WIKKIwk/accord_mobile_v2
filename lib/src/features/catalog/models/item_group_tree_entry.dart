class ItemGroupTreeEntry {
  const ItemGroupTreeEntry({
    required this.name,
    required this.itemGroupName,
    required this.parentItemGroup,
    required this.isGroup,
  });

  final String name;
  final String itemGroupName;
  final String parentItemGroup;
  final bool isGroup;

  factory ItemGroupTreeEntry.fromJson(Map<String, dynamic> json) {
    return ItemGroupTreeEntry(
      name: json['name'] as String? ?? '',
      itemGroupName: json['item_group_name'] as String? ?? '',
      parentItemGroup: json['parent_item_group'] as String? ?? '',
      isGroup: json['is_group'] as bool? ?? false,
    );
  }
}

bool itemGroupRequiresCustomer(
  String itemGroup,
  List<ItemGroupTreeEntry> groups,
) {
  const finishedGoodsGroup = 'tayyor mahsulot';
  var current = itemGroup.trim();
  final seen = <String>{};
  while (current.isNotEmpty && seen.add(current.toLowerCase())) {
    if (current.toLowerCase() == finishedGoodsGroup) {
      return true;
    }
    ItemGroupTreeEntry? matched;
    for (final group in groups) {
      final name = group.itemGroupName.trim().isNotEmpty
          ? group.itemGroupName.trim()
          : group.name.trim();
      if (name.toLowerCase() == current.toLowerCase() ||
          group.name.trim().toLowerCase() == current.toLowerCase()) {
        matched = group;
        break;
      }
    }
    if (matched == null) {
      break;
    }
    current = matched.parentItemGroup.trim();
  }
  return false;
}
