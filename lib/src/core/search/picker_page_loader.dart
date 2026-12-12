import 'package:flutter/foundation.dart' show debugPrint;

class PickerPage<T> {
  const PickerPage({
    required this.items,
    required this.queryRankByItem,
    required this.queryMatchCountByItem,
  });

  final List<T> items;
  final Map<String, int> queryRankByItem;
  final Map<String, int> queryMatchCountByItem;
}

Future<PickerPage<T>> loadPickerPage<T>({
  required Future<List<T>> Function(String, int, int) loadPage,
  required String Function(T) itemIdentity,
  required List<String> queries,
  required int offset,
  required int limit,
  required bool reset,
}) async {
  if (queries.length <= 1) {
    final items = await loadPage(
      queries.isEmpty ? '' : queries.first,
      offset,
      limit,
    );
    final queryRankByItem = <String, int>{
      for (final item in items) itemIdentity(item): 0,
    };
    final queryMatchCountByItem = <String, int>{
      for (final item in items) itemIdentity(item): 1,
    };
    return PickerPage<T>(
      items: items,
      queryRankByItem: queryRankByItem,
      queryMatchCountByItem: queryMatchCountByItem,
    );
  }
  if (!reset) {
    return PickerPage<T>(
      items: <T>[],
      queryRankByItem: <String, int>{},
      queryMatchCountByItem: <String, int>{},
    );
  }
  final pages = await Future.wait(
    queries.map((query) => loadPage(query, 0, limit)),
  );
  for (var pageIndex = 0; pageIndex < pages.length; pageIndex++) {
    debugPrint(
      'picker query="${queries[pageIndex]}" page_items=${pages[pageIndex].length}',
    );
  }
  final merged = <T>[];
  final seen = <String>{};
  final queryRankByItem = <String, int>{};
  final queryMatchCountByItem = <String, int>{};
  for (var pageIndex = 0; pageIndex < pages.length; pageIndex++) {
    final page = pages[pageIndex];
    for (var index = 0; index < page.length; index++) {
      final item = page[index];
      final key = itemIdentity(item);
      queryRankByItem[key] ??= pageIndex;
      queryMatchCountByItem.update(
        key,
        (value) => value + 1,
        ifAbsent: () => 1,
      );
      if (!seen.add(key)) {
        continue;
      }
      merged.add(item);
    }
  }
  return PickerPage<T>(
    items: merged,
    queryRankByItem: queryRankByItem,
    queryMatchCountByItem: queryMatchCountByItem,
  );
}
