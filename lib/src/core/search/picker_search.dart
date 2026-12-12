import 'search_normalizer.dart';

class PickerSearch<T> {
  PickerSearch({
    required this.query,
    required this.itemTitle,
    required this.itemSubtitle,
    List<String> backgroundQueries = const [],
  }) : queries = _effectiveQueries(query, backgroundQueries);

  final String query;
  final String Function(T) itemTitle;
  final String Function(T) itemSubtitle;
  final List<String> queries;

  static const Set<String> _genericRemoteTokens = {
    'mahsulotlari',
    'products',
    'продукты',
    'молочные',
    'dairy',
    'milk',
    'sut',
    'noodles',
    'instant',
    'spicy',
    'achchiq',
    'курица',
    'острая',
    'kuritsa',
    'ostraya',
    'tovuq',
    'snack',
    'halal',
  };

  static List<String> _effectiveQueries(String query, List<String> background) {
    if (background.isNotEmpty) {
      return background.where((value) => value.trim().isNotEmpty).toList();
    }
    final current = query.trim();
    return current.isEmpty ? const <String>[] : <String>[current];
  }

  List<String> remoteQueries() {
    if (queries.length <= 1) {
      return queries;
    }
    final firstTokenQueries = <String>[];
    final familyQueries = <String>[];
    final coreQueries = <String>[];
    final specificQueries = <String>[];
    final seen = <String>{};

    void addQuery(String value, List<String> bucket) {
      final trimmed = value.trim();
      if (trimmed.isEmpty) {
        return;
      }
      final key = trimmed.toLowerCase();
      if (!seen.add(key)) {
        return;
      }
      bucket.add(trimmed);
    }

    for (final query in queries) {
      final tokens = query
          .split(RegExp(r'[^A-Za-z0-9А-Яа-яЁёЎўҚқҒғҲҳ]+'))
          .where((token) => token.trim().isNotEmpty)
          .toList(growable: false);
      if (tokens.isEmpty) {
        continue;
      }
      final firstToken = tokens.first;
      if (firstToken.length >= 5 &&
          !_genericRemoteTokens.contains(firstToken.toLowerCase())) {
        addQuery(firstToken, firstTokenQueries);
      }
      if (tokens.length == 1) {
        if (tokens.first.length >= 4 &&
            !_genericRemoteTokens.contains(tokens.first.toLowerCase())) {
          addQuery(tokens.first, coreQueries);
        }
        continue;
      }
      if (tokens.length == 2) {
        addQuery(tokens.take(2).join(' '), familyQueries);
        continue;
      }
      if (tokens.length >= 3) {
        addQuery(tokens.take(2).join(' '), familyQueries);
        addQuery(tokens.take(3).join(' '), specificQueries);
      }
    }

    final ordered = <String>[
      ...firstTokenQueries,
      ...familyQueries,
      ...coreQueries,
      ...specificQueries,
      ...queries,
    ];
    return ordered.take(6).toList(growable: false);
  }

  List<T> localItems(
    List<T> items, {
    required bool Function(T item, String query) matchesQuery,
  }) {
    final visible = items
        .where((item) =>
            queries.isEmpty || queries.any((q) => matchesQuery(item, q)))
        .toList();
    if (query.trim().isEmpty || visible.length < 2) {
      return visible;
    }
    final indexByItem = <T, int>{
      for (var index = 0; index < items.length; index++) items[index]: index,
    };
    visible.sort((left, right) {
      final relevance = _compareRelevance(
        left,
        right,
      );
      if (relevance != 0) {
        return relevance;
      }
      return (indexByItem[left] ?? 0).compareTo(indexByItem[right] ?? 0);
    });
    return visible;
  }

  List<T> rankRemoteItems(
    List<T> items, {
    required Map<String, int> queryRankByItem,
    required Map<String, int> queryMatchCountByItem,
    required String Function(T) itemIdentity,
  }) {
    if (queries.isEmpty || items.length < 2) {
      return items;
    }
    final indexed = items.indexed.toList(growable: false);
    indexed.sort((left, right) {
      final relevance = _compareRelevance(
        left.$2,
        right.$2,
      );
      if (relevance != 0) {
        return relevance;
      }
      final leftCount = queryMatchCountByItem[itemIdentity(left.$2)] ?? 0;
      final rightCount = queryMatchCountByItem[itemIdentity(right.$2)] ?? 0;
      if (leftCount != rightCount) {
        return rightCount.compareTo(leftCount);
      }
      final leftRank = queryRankByItem[itemIdentity(left.$2)] ?? 999;
      final rightRank = queryRankByItem[itemIdentity(right.$2)] ?? 999;
      if (leftRank != rightRank) {
        return leftRank.compareTo(rightRank);
      }
      return left.$1.compareTo(right.$1);
    });
    return indexed.map((entry) => entry.$2).toList(growable: false);
  }

  int _compareRelevance(
    T left,
    T right,
  ) {
    var bestLeft = 0;
    var bestRight = 0;
    for (final query in queries) {
      final leftScore = searchRelevanceScore(
        query: query,
        primary: itemTitle(left),
        secondary: [itemSubtitle(left)],
      );
      final rightScore = searchRelevanceScore(
        query: query,
        primary: itemTitle(right),
        secondary: [itemSubtitle(right)],
      );
      if (leftScore > bestLeft) {
        bestLeft = leftScore;
      }
      if (rightScore > bestRight) {
        bestRight = rightScore;
      }
    }
    return bestRight.compareTo(bestLeft);
  }
}
