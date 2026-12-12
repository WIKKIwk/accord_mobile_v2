import 'package:accord_mobile_v2/src/core/search/picker_page_loader.dart';
import 'package:accord_mobile_v2/src/core/search/picker_search.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  PickerSearch<String> search(String query,
          [List<String> background = const []]) =>
      PickerSearch(
        query: query,
        itemTitle: (value) => value,
        itemSubtitle: (_) => '',
        backgroundQueries: background,
      );

  test('typed queries are trimmed without expanding user input', () {
    expect(search('  green tea  ').remoteQueries(), ['green tea']);
    expect(search(' ').remoteQueries(), isEmpty);
  });

  test(
      'image suggestions prioritize specific words, deduplicate and cap expansion',
      () {
    final result = search('photo', [
      'Dairy Green Tea',
      'Basil Juice Large',
      'basil juice large',
      'Olive tea',
    ]).remoteQueries();
    expect(result, [
      'Basil',
      'Olive',
      'Dairy Green',
      'Basil Juice',
      'Olive tea',
      'Dairy Green Tea',
    ]);
  });

  test('local ranking uses the best query and preserves ties', () {
    final items = search('tea').localItems(
      ['green tea', 'tea', 'water'],
      matchesQuery: (item, query) => item.contains(query),
    );
    expect(items, ['tea', 'green tea']);
    final tied = search('absent').localItems(
      ['b', 'a'],
      matchesQuery: (_, __) => true,
    );
    expect(tied, ['b', 'a']);
  });

  test(
      'merged pages keep first identity and use count then query rank for ties',
      () async {
    final page = await loadPickerPage<String>(
      loadPage: (q, offset, limit) async =>
          q == 'one' ? ['A', 'B'] : ['b', 'C'],
      itemIdentity: (item) => item.toLowerCase(),
      queries: ['one', 'two'],
      offset: 0,
      limit: 10,
      reset: true,
    );
    expect(page.items, ['A', 'B', 'C']);
    expect(page.queryMatchCountByItem['b'], 2);
    final ordered = search('absent').rankRemoteItems(
      page.items,
      itemIdentity: (item) => item.toLowerCase(),
      queryRankByItem: page.queryRankByItem,
      queryMatchCountByItem: page.queryMatchCountByItem,
    );
    expect(ordered, ['B', 'A', 'C']);
  });

  test('only a single query can request another page', () async {
    final offsets = <int>[];
    Future<PickerPage<String>> load(List<String> queries) =>
        loadPickerPage<String>(
          loadPage: (q, offset, limit) async {
            offsets.add(offset);
            return [q];
          },
          itemIdentity: (item) => item,
          queries: queries,
          offset: 20,
          limit: 10,
          reset: false,
        );
    expect((await load(['one', 'two'])).items, isEmpty);
    expect((await load(['one'])).items, ['one']);
    expect(offsets, [20]);
  });
}
