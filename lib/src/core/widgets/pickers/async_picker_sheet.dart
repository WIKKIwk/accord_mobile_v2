import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../localization/app_localizations.dart';
import '../../search/picker_page_loader.dart';
import '../../search/picker_search.dart';
import '../lists/m3_segmented_list.dart';
import '../shell/app_loading_indicator.dart';
import 'picker_sheet_layout.dart';

part 'async_picker_actions.dart';

class M3AsyncPickerSheet<T> extends StatefulWidget {
  const M3AsyncPickerSheet({
    super.key,
    required this.title,
    required this.hintText,
    required this.loadPage,
    required this.itemTitle,
    required this.itemSubtitle,
    required this.onSelected,
    this.autofocus = false,
    this.supportingText,
    this.pageSize = 50,
    this.showScanIcon = false,
    this.cacheKey,
    this.emptyActionLabel,
    this.onEmptyAction,
    this.showAddAction = false,
    this.addActionTooltip,
    this.onMultiSelected,
    this.itemKey,
    this.itemSelected,
    this.listBuilder,
    this.selectedCountLabel,
    this.confirmSelectionTooltip,
    this.multiSelectOnTap = false,
    this.initialSelectedKeys = const <Object>{},
    this.reloadListenable,
  });

  static final Map<String, _AsyncPickerMemoryCache<dynamic>> _memoryCache =
      <String, _AsyncPickerMemoryCache<dynamic>>{};

  static void clearMemoryCache() {
    _memoryCache.clear();
  }

  final String title;
  final String hintText;
  final Future<List<T>> Function(String query, int offset, int limit) loadPage;
  final String Function(T item) itemTitle;
  final String Function(T item) itemSubtitle;
  final ValueChanged<T> onSelected;
  final bool autofocus;
  final String? supportingText;
  final int pageSize;
  final bool showScanIcon;
  final String? cacheKey;
  final String Function(String query)? emptyActionLabel;
  final Future<T?> Function(String query)? onEmptyAction;
  final bool showAddAction;
  final String? addActionTooltip;
  final ValueChanged<List<T>>? onMultiSelected;
  final Object Function(T item)? itemKey;
  final bool Function(T item)? itemSelected;

  /// Reuses a domain list while keeping this sheet's search and pagination.
  final Widget Function(
    BuildContext context,
    List<T> items,
    ScrollController scrollController,
    bool loadingMore,
    ValueChanged<T> onItemTap,
  )? listBuilder;
  final String Function(int count)? selectedCountLabel;
  final String? confirmSelectionTooltip;
  final bool multiSelectOnTap;
  final Set<Object> initialSelectedKeys;
  final Listenable? reloadListenable;

  @override
  State<M3AsyncPickerSheet<T>> createState() => _M3AsyncPickerSheetState<T>();
}

class _AsyncPickerMemoryCache<T> {
  const _AsyncPickerMemoryCache({
    required this.items,
    required this.queryRankByItem,
    required this.queryMatchCountByItem,
    required this.hasMore,
  });

  final List<T> items;
  final Map<String, int> queryRankByItem;
  final Map<String, int> queryMatchCountByItem;
  final bool hasMore;
}

class _M3AsyncPickerSheetState<T> extends State<M3AsyncPickerSheet<T>> {
  void _applyStateChange(void Function() update) => setState(update);

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();
  Timer? _debounce;
  String _query = '';
  List<String> _searchQueries = const <String>[];
  bool _runningEmptyAction = false;
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  bool _initialSelectionHydrated = false;
  Object? _error;
  List<T> _items = <T>[];
  Map<String, int> _queryRankByItem = <String, int>{};
  Map<String, int> _queryMatchCountByItem = <String, int>{};
  final Map<Object, T> _selectedItems = <Object, T>{};
  int _requestVersion = 0;

  @override
  void initState() {
    super.initState();
    if (widget.autofocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _searchFocusNode.requestFocus();
      });
    }
    _scrollController.addListener(_handleScroll);
    widget.reloadListenable?.addListener(_reloadChangedItems);
    if (!_restoreMemoryCache()) {
      _reload(reset: true);
    }
  }

  @override
  void dispose() {
    widget.reloadListenable?.removeListener(_reloadChangedItems);
    _debounce?.cancel();
    _searchController.dispose();
    _searchFocusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant M3AsyncPickerSheet<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reloadListenable != widget.reloadListenable) {
      oldWidget.reloadListenable?.removeListener(_reloadChangedItems);
      widget.reloadListenable?.addListener(_reloadChangedItems);
    }
  }

  void _reloadChangedItems() {
    _debounce?.cancel();
    _selectedItems.clear();
    _reload(reset: true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final itemBackgroundColor = scheme.surfaceContainerHighest;

    Widget body;
    if (_loading) {
      body = const Center(child: AppLoadingIndicator());
    } else if (_error != null) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.serverDisconnectedRetry,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.tonal(
                onPressed: () => _reload(reset: true),
                child: Text(l10n.retry),
              ),
            ],
          ),
        ),
      );
    } else if (_items.isEmpty) {
      final emptyQuery = _query.trim();
      final emptyActionLabel = widget.emptyActionLabel;
      final canRunEmptyAction = emptyQuery.isNotEmpty &&
          emptyActionLabel != null &&
          widget.onEmptyAction != null;
      body = Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (canRunEmptyAction) ...[
                FilledButton.icon(
                  onPressed: _runningEmptyAction ? null : _handleEmptyAction,
                  icon: _runningEmptyAction
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: scheme.onPrimary,
                          ),
                        )
                      : const Icon(Icons.add_rounded),
                  label: Text(emptyActionLabel(emptyQuery)),
                ),
              ] else
                Text(
                  l10n.noRecordsYet,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
      );
    } else if (widget.listBuilder != null) {
      body = widget.listBuilder!(
        context,
        _sortedItems(),
        _scrollController,
        _loadingMore,
        _handleItemTap,
      );
    } else {
      final sortedItems = _sortedItems();
      body = ListView.separated(
        controller: _scrollController,
        shrinkWrap: true,
        itemCount: sortedItems.length + (_loadingMore ? 1 : 0),
        separatorBuilder: (context, index) =>
            const SizedBox(height: M3SegmentedListGeometry.gap),
        itemBuilder: (context, index) {
          if (index >= sortedItems.length) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 18),
              child: Center(child: AppLoadingIndicator()),
            );
          }
          final item = sortedItems[index];
          final selected = _selectedItems.containsKey(_selectionKey(item)) ||
              widget.itemSelected?.call(item) == true;
          final subtitle = widget.itemSubtitle(item).trim();
          final slot = M3SegmentedListGeometry.standaloneListSlotForIndex(
            index,
            sortedItems.length,
          );
          final cornerRadius = M3SegmentedListGeometry.cornerRadiusForSlot(
            slot,
          );

          return M3SegmentFilledSurface(
            slot: slot,
            cornerRadius: cornerRadius,
            backgroundColor:
                selected ? scheme.secondaryContainer : itemBackgroundColor,
            onTap: () => _handleItemTap(item),
            onLongPress: widget.onMultiSelected == null
                ? null
                : () => _toggleSelection(item),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.itemTitle(item),
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (subtitle.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            subtitle,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: selected
                                  ? scheme.onSecondaryContainer
                                  : scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (widget.onMultiSelected != null &&
                      (_selectedItems.isNotEmpty ||
                          widget.multiSelectOnTap)) ...[
                    const SizedBox(width: 12),
                    Checkbox(
                      value: selected,
                      onChanged: (_) => _toggleSelection(item),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      );
    }

    return PickerSheetLayout(
      title: _selectedItems.isEmpty
          ? widget.title
          : widget.selectedCountLabel?.call(
                _selectedItems.length,
              ) ??
              '${_selectedItems.length}',
      controller: _searchController,
      hintText: widget.hintText,
      supportingText: widget.supportingText,
      focusNode: _searchFocusNode,
      onChanged: _scheduleReload,
      onImageSearch: widget.showScanIcon ? _applyImageSearch : null,
      actions: [
        if (widget.onMultiSelected != null &&
            (_selectedItems.isNotEmpty || widget.multiSelectOnTap))
          IconButton.filled(
            style: IconButton.styleFrom(foregroundColor: scheme.onPrimary),
            onPressed: _confirmMultiSelection,
            tooltip: widget.confirmSelectionTooltip,
            icon: const Icon(Icons.check_rounded),
          ),
        if (widget.showAddAction && widget.onEmptyAction != null)
          IconButton(
            onPressed: _runningEmptyAction
                ? null
                : () => _handleEmptyAction(
                      allowEmptyQuery: true,
                    ),
            tooltip: widget.addActionTooltip,
            icon: const Icon(Icons.add_rounded),
          ),
      ],
      body: body,
    );
  }
}
