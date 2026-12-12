import '../models/item_group_tree_entry.dart';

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

List<String> orderItemGroupsByParent(
  List<ItemGroupTreeEntry> entries,
) {
  final names = <String>{};
  final parentByName = <String, String>{};
  final indexByName = <String, int>{};
  final childrenByParent = <String, List<String>>{};

  for (var index = 0; index < entries.length; index++) {
    final entry = entries[index];
    final name = (entry.itemGroupName.trim().isNotEmpty
            ? entry.itemGroupName
            : entry.name)
        .trim();
    if (name.isEmpty || !names.add(name)) {
      continue;
    }
    indexByName[name] = index;
    final parent = entry.parentItemGroup.trim();
    parentByName[name] = parent;
    if (parent.isNotEmpty && parent != name) {
      childrenByParent.putIfAbsent(parent, () => <String>[]).add(name);
    }
  }

  for (final children in childrenByParent.values) {
    children.sort((left, right) {
      return (indexByName[left] ?? 1 << 20).compareTo(
        indexByName[right] ?? 1 << 20,
      );
    });
  }

  final ordered = <String>[];
  final visited = <String>{};
  final queue = <String>[];

  void enqueue(String name) {
    if (!names.contains(name) || !visited.add(name)) {
      return;
    }
    queue.add(name);
  }

  if (names.contains('All Item Groups')) {
    enqueue('All Item Groups');
  }

  final roots = names.where((name) {
    final parent = parentByName[name] ?? '';
    return parent.isEmpty || parent == name || !names.contains(parent);
  }).toList()
    ..sort((left, right) {
      return (indexByName[left] ?? 1 << 20).compareTo(
        indexByName[right] ?? 1 << 20,
      );
    });

  for (final root in roots) {
    enqueue(root);
  }

  for (var index = 0; index < queue.length; index++) {
    final name = queue[index];
    ordered.add(name);
    for (final child in childrenByParent[name] ?? const <String>[]) {
      enqueue(child);
    }
  }

  for (final name in names) {
    enqueue(name);
  }
  for (var index = ordered.length; index < queue.length; index++) {
    ordered.add(queue[index]);
  }
  return ordered;
}
