part of 'async_picker_sheet.dart';

extension _AsyncPickerActions<T> on _M3AsyncPickerSheetState<T> {
  void _handleScroll() {
    if (!_scrollController.hasClients ||
        _loading ||
        _loadingMore ||
        !_hasMore) {
      return;
    }
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 240) {
      _reload(reset: false);
    }
  }

  Future<void> _reload({required bool reset}) async {
    final requestVersion = ++_requestVersion;
    if (reset) {
      _applyStateChange(() {
        _loading = true;
        _loadingMore = false;
        _error = null;
        _hasMore = true;
        _items = <T>[];
        _queryRankByItem = <String, int>{};
        _queryMatchCountByItem = <String, int>{};
      });
    } else {
      _applyStateChange(() {
        _loadingMore = true;
      });
    }
    final offset = reset ? 0 : _items.length;
    try {
      final queries = _search.remoteQueries();
      debugPrint('picker remote queries=${queries.join(' | ')}');
      final result = await loadPickerPage<T>(
        loadPage: widget.loadPage,
        itemIdentity: _itemIdentity,
        queries: queries,
        offset: offset,
        limit: widget.pageSize,
        reset: reset,
      );
      if (queries.isEmpty) {
        _saveMemoryCacheResult(
          result,
          hasMore:
              queries.length <= 1 && result.items.length >= widget.pageSize,
        );
      }
      if (!mounted || requestVersion != _requestVersion) {
        return;
      }
      _applyStateChange(() {
        _items = reset ? result.items : [..._items, ...result.items];
        _hydrateInitialSelection(_items);
        _queryRankByItem = reset
            ? result.queryRankByItem
            : {..._queryRankByItem, ...result.queryRankByItem};
        _queryMatchCountByItem = reset
            ? result.queryMatchCountByItem
            : {..._queryMatchCountByItem, ...result.queryMatchCountByItem};
        _hasMore =
            queries.length <= 1 && result.items.length >= widget.pageSize;
      });
      debugPrint('picker loaded items=${result.items.length}');
    } catch (error) {
      if (!mounted || requestVersion != _requestVersion) {
        return;
      }
      _applyStateChange(() {
        _error = error;
      });
    } finally {
      if (mounted && requestVersion == _requestVersion) {
        _applyStateChange(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  void _scheduleReload(String nextQuery) {
    _debounce?.cancel();
    _query = nextQuery;
    _searchQueries = <String>[
      if (nextQuery.trim().isNotEmpty) nextQuery.trim(),
    ];
    _debounce = Timer(const Duration(milliseconds: 220), () {
      _reload(reset: true);
    });
  }

  bool _restoreMemoryCache() {
    final key = widget.cacheKey?.trim();
    if (key == null || key.isEmpty) {
      return false;
    }
    final cache = M3AsyncPickerSheet._memoryCache[key];
    if (cache == null || cache.items.isEmpty) {
      return false;
    }
    final typedItems = cache.items.whereType<T>().toList(growable: false);
    if (typedItems.length != cache.items.length) {
      M3AsyncPickerSheet._memoryCache.remove(key);
      return false;
    }
    _query = '';
    _searchQueries = const <String>[];
    _items = typedItems;
    _queryRankByItem = Map<String, int>.from(cache.queryRankByItem);
    _queryMatchCountByItem = Map<String, int>.from(cache.queryMatchCountByItem);
    _hasMore = cache.hasMore;
    _loading = false;
    _loadingMore = false;
    _error = null;
    _hydrateInitialSelection(_items);
    return true;
  }

  void _saveMemoryCacheResult(
    PickerPage<T> result, {
    required bool hasMore,
  }) {
    final key = widget.cacheKey?.trim();
    if (key == null || key.isEmpty || result.items.isEmpty) {
      return;
    }
    M3AsyncPickerSheet._memoryCache[key] = _AsyncPickerMemoryCache<T>(
      items: List<T>.unmodifiable(result.items),
      queryRankByItem: Map<String, int>.unmodifiable(result.queryRankByItem),
      queryMatchCountByItem: Map<String, int>.unmodifiable(
        result.queryMatchCountByItem,
      ),
      hasMore: hasMore,
    );
  }

  PickerSearch<T> get _search => PickerSearch<T>(
        query: _query,
        backgroundQueries: _searchQueries,
        itemTitle: widget.itemTitle,
        itemSubtitle: widget.itemSubtitle,
      );

  List<T> _sortedItems() => _search.rankRemoteItems(
        _items,
        queryRankByItem: _queryRankByItem,
        queryMatchCountByItem: _queryMatchCountByItem,
        itemIdentity: _itemIdentity,
      );

  String _itemIdentity(T item) {
    return '${widget.itemTitle(item)}|${widget.itemSubtitle(item)}'
        .toLowerCase()
        .trim();
  }

  Object _selectionKey(T item) {
    return widget.itemKey?.call(item) ?? _itemIdentity(item);
  }

  void _hydrateInitialSelection(Iterable<T> items) {
    if (_initialSelectionHydrated) {
      return;
    }
    for (final item in items) {
      final key = _selectionKey(item);
      if (widget.initialSelectedKeys.contains(key)) {
        _selectedItems[key] = item;
      }
    }
    _initialSelectionHydrated = true;
  }

  void _toggleSelection(T item) {
    if (widget.onMultiSelected == null) {
      return;
    }
    final key = _selectionKey(item);
    _applyStateChange(() {
      if (_selectedItems.containsKey(key)) {
        _selectedItems.remove(key);
      } else {
        _selectedItems[key] = item;
      }
    });
  }

  void _handleItemTap(T item) {
    if (widget.onMultiSelected != null &&
        (widget.multiSelectOnTap || _selectedItems.isNotEmpty)) {
      _toggleSelection(item);
      return;
    }
    widget.onSelected(item);
  }

  void _confirmMultiSelection() {
    final callback = widget.onMultiSelected;
    if (callback == null ||
        (_selectedItems.isEmpty && !widget.multiSelectOnTap)) {
      return;
    }
    callback(List<T>.unmodifiable(_selectedItems.values));
  }

  Future<void> _applyImageSearch(String query, List<String> background) async {
    _debounce?.cancel();
    _query = query;
    _searchQueries = background;
    await _reload(reset: true);
  }

  Future<void> _handleEmptyAction({bool allowEmptyQuery = false}) async {
    final action = widget.onEmptyAction;
    final query = _query.trim();
    if (action == null ||
        (!allowEmptyQuery && query.isEmpty) ||
        _runningEmptyAction) {
      return;
    }
    _applyStateChange(() => _runningEmptyAction = true);
    try {
      final item = await action(query);
      if (!mounted) {
        return;
      }
      if (item == null) {
        return;
      }
      widget.onSelected(item);
    } catch (_) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.maybeOf(context)
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(context.l10n.serverDisconnectedRetry)),
        );
    } finally {
      if (mounted) {
        _applyStateChange(() => _runningEmptyAction = false);
      }
    }
  }
}
