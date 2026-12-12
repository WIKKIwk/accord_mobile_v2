import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../app/app_routes.dart';
import '../../../../core/api/mobile_api.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/session/session.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/cards/summary_card.dart';
import '../../../../core/widgets/filters/expandable_filter_chip.dart';
import '../../../../core/widgets/lists/m3_segmented_list.dart';
import '../../../../core/widgets/shell/app_loading_indicator.dart';
import '../../logic/catalog_access.dart';
import '../../../shared/models/app_models.dart';
import '../../../shared/presentation/widgets/order_image_thumb.dart';

typedef CatalogItemsPageLoader = Future<List<SupplierItem>> Function({
  required String query,
  required String group,
  required int limit,
  required int offset,
});

typedef CatalogItemTapHandler = Future<void> Function(SupplierItem item);

class ItemCatalogList extends StatefulWidget {
  const ItemCatalogList({
    super.key,
    required this.loadItemsPage,
    this.searchController,
    this.embeddedSearchInAppBar = false,
    this.itemGroupsFuture,
    this.onItemTap,
    this.onSelectionChanged,
  });

  final CatalogItemsPageLoader loadItemsPage;
  final TextEditingController? searchController;
  final bool embeddedSearchInAppBar;
  final Future<List<String>>? itemGroupsFuture;
  final CatalogItemTapHandler? onItemTap;
  final VoidCallback? onSelectionChanged;

  static void clearMemoryCache() {
    ItemCatalogListState._memoryCache = null;
  }

  @override
  State<ItemCatalogList> createState() => ItemCatalogListState();
}

class ItemCatalogListState extends State<ItemCatalogList>
    with AutomaticKeepAliveClientMixin<ItemCatalogList> {
  static const int _pageSize = 80;
  static const double _loadMoreExtent = 420;
  static _ItemCatalogCache? _memoryCache;

  final ScrollController _scrollController = ScrollController();
  late final TextEditingController _searchController;
  late final bool _ownsSearchController;
  Timer? _debounce;
  String _query = '';
  String _group = '';
  final Set<String> _selectedCodes = <String>{};
  bool _moving = false;
  bool _submittingMove = false;

  int get selectedCount => _selectedCodes.length;
  bool get moving => _moving;
  bool get submittingMove => _submittingMove;

  CatalogAccess get _access => CatalogAccess(AppSession.instance.profile?.role);

  bool get _canSelect => _access.canSelect(
        selectionEnabled: widget.onSelectionChanged != null,
        canBulkMove: AppSession.instance.can('catalog.item.bulk_move'),
      );

  bool _groupFilterExpanded = false;
  int _requestVersion = 0;
  List<SupplierItem> _items = const <SupplierItem>[];
  bool _initialLoading = true;
  bool _loadingMore = false;
  bool _hasMore = false;
  Object? _error;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _ownsSearchController = widget.searchController == null;
    _searchController = widget.searchController ?? TextEditingController();
    _scrollController.addListener(_handleScroll);
    if (!_restoreMemoryCache()) {
      _loadFirstPage(forceRefresh: true);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    if (_ownsSearchController) {
      _searchController.dispose();
    }
    super.dispose();
  }

  Future<void> refresh() => _loadFirstPage(forceRefresh: true);

  void notifySearchChanged(String value) {
    _handleSearchChanged(value);
  }

  void _handleSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 220), () {
      _query = value.trim();
      _loadFirstPage(forceRefresh: true);
    });
  }

  void _handleGroupChanged(String value) {
    if (_moving) return;
    if (value == _group) {
      setState(() => _groupFilterExpanded = false);
      return;
    }
    _groupFilterExpanded = false;
    _debounce?.cancel();
    _query = _searchController.text.trim();
    _group = value;
    ItemCatalogList.clearMemoryCache();
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
    _loadFirstPage(forceRefresh: true);
    widget.onSelectionChanged?.call();
  }

  void _handleScroll() {
    if (!_scrollController.hasClients ||
        _initialLoading ||
        _loadingMore ||
        !_hasMore) {
      return;
    }
    if (_scrollController.position.extentAfter <= _loadMoreExtent) {
      _loadNextPage();
    }
  }

  bool _restoreMemoryCache() {
    final cache = _memoryCache;
    if (cache == null) {
      return false;
    }
    if (cache.sessionRevision != AppSession.instance.revision.value) {
      _memoryCache = null;
      return false;
    }
    _query = cache.query;
    _group = cache.group;
    _searchController.text = cache.query;
    _items = cache.items;
    _initialLoading = false;
    _loadingMore = false;
    _hasMore = cache.hasMore;
    _error = null;
    return true;
  }

  void _saveMemoryCache(int sessionRevision) {
    _memoryCache = _ItemCatalogCache(
      sessionRevision: sessionRevision,
      query: _query,
      group: _group,
      items: List<SupplierItem>.unmodifiable(_items),
      hasMore: _hasMore,
    );
  }

  Future<void> _loadFirstPage({bool forceRefresh = false}) async {
    if (!forceRefresh && _restoreMemoryCache()) {
      setState(() {});
      return;
    }
    _requestVersion++;
    setState(() {
      _items = const <SupplierItem>[];
      _initialLoading = true;
      _loadingMore = false;
      _hasMore = false;
      _error = null;
    });
    await _fetchPage(offset: 0, replace: true);
  }

  Future<void> _loadNextPage() async {
    if (_initialLoading || _loadingMore || !_hasMore) {
      return;
    }
    setState(() => _loadingMore = true);
    await _fetchPage(offset: _items.length, replace: false);
  }

  Future<void> _fetchPage({required int offset, required bool replace}) async {
    final query = _query;
    final group = _group;
    final requestVersion = _requestVersion;
    final sessionRevision = AppSession.instance.revision.value;
    try {
      final page = await widget.loadItemsPage(
        query: query,
        group: group,
        limit: _pageSize,
        offset: offset,
      );
      if (!mounted ||
          requestVersion != _requestVersion ||
          query != _query ||
          group != _group ||
          sessionRevision != AppSession.instance.revision.value) {
        return;
      }
      setState(() {
        _items = replace ? page : <SupplierItem>[..._items, ...page];
        _initialLoading = false;
        _loadingMore = false;
        _hasMore = page.length == _pageSize;
        _error = null;
      });
      _saveMemoryCache(sessionRevision);
    } catch (error) {
      if (!mounted ||
          requestVersion != _requestVersion ||
          query != _query ||
          group != _group ||
          sessionRevision != AppSession.instance.revision.value) {
        return;
      }
      setState(() {
        _initialLoading = false;
        _loadingMore = false;
        _hasMore = false;
        _error = error;
      });
    }
  }

  void _toggleItem(SupplierItem item) {
    if (!_canSelect || _moving) return;
    setState(() {
      if (!_selectedCodes.remove(item.code)) {
        _selectedCodes.add(item.code);
      }
    });
    widget.onSelectionChanged?.call();
  }

  void _clearSelection() {
    if (_moving) return;
    setState(_selectedCodes.clear);
    widget.onSelectionChanged?.call();
  }

  Future<void> moveSelected() async {
    if (!_canSelect || _selectedCodes.isEmpty || _moving) return;
    final targetGroup = _group.trim();
    if (targetGroup.isEmpty) {
      setState(() => _groupFilterExpanded = true);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(context.l10n.adminText('bulk_move.select_group')),
      ));
      return;
    }
    final codes = _selectedCodes.toList(growable: false);
    final sessionRevision = AppSession.instance.revision.value;
    setState(() => _moving = true);
    widget.onSelectionChanged?.call();
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(context.l10n.adminText('bulk_move.move_title')),
          content: Text(context.l10n.adminText(
            'bulk_move.confirm',
            values: {'count': codes.length, 'group': targetGroup},
          )),
          actions: [
            SizedBox(
              width: double.infinity,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton(
                    key: const ValueKey('admin-items-move-confirm'),
                    onPressed: () => Navigator.of(dialogContext).pop(true),
                    child: Text(context.l10n.adminText('bulk_move.yes')),
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: TextButton(
                      key: const ValueKey('admin-items-move-cancel'),
                      onPressed: () => Navigator.of(dialogContext).pop(false),
                      child: Text(context.l10n.adminText('bulk_move.no')),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
      if (confirmed != true ||
          !mounted ||
          sessionRevision != AppSession.instance.revision.value ||
          !_canSelect) return;
      setState(() => _submittingMove = true);
      widget.onSelectionChanged?.call();
      final result = await MobileApi.instance.adminMoveItemsToGroup(
        itemCodes: codes,
        itemGroup: targetGroup,
      );
      // Invalidate cached group labels even if the user left during the request.
      ItemCatalogList.clearMemoryCache();
      if (!mounted || sessionRevision != AppSession.instance.revision.value)
        return;
      setState(() {
        if (result.failedCount == 0) {
          _selectedCodes.clear();
        } else {
          _selectedCodes.removeAll(result.updatedItemCodes);
        }
      });
      widget.onSelectionChanged?.call();
      final message = result.failedCount == 0
          ? context.l10n.adminText('bulk_move.success',
              values: {'count': result.updatedCount})
          : context.l10n.adminText('bulk_move.partial_success', values: {
              'updated': result.updatedCount,
              'failed': result.failedCount,
            });
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
      await _loadFirstPage(forceRefresh: true);
    } catch (error) {
      if (!mounted || sessionRevision != AppSession.instance.revision.value)
        return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(context.l10n
            .adminText('bulk_move.failed', values: {'error': error})),
      ));
    } finally {
      if (mounted) {
        setState(() {
          _moving = false;
          _submittingMove = false;
        });
        widget.onSelectionChanged?.call();
      }
    }
  }

  Future<void> _openItem(SupplierItem item) async {
    if (_moving) return;
    if (_canSelect && _selectedCodes.isNotEmpty) {
      _toggleItem(item);
      return;
    }
    final customHandler = widget.onItemTap;
    if (customHandler != null) {
      await customHandler(item);
    } else {
      await Navigator.of(context).pushNamed(
        AppRoutes.adminItemDetail,
        arguments: item.code,
      );
    }
    if (!mounted) {
      return;
    }
    ItemCatalogList.clearMemoryCache();
    await _loadFirstPage(forceRefresh: true);
  }

  Widget? _buildListNotice(BuildContext context) {
    final l10n = context.l10n;
    if (_initialLoading) {
      return SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.48,
        child: const Center(child: AppLoadingIndicator()),
      );
    }
    if (_error != null && _items.isEmpty) {
      return _ItemListNotice(
        text: l10n.adminText('item.loading_failed'),
        actionText: l10n.adminText('item.retry'),
        onAction: () => _loadFirstPage(forceRefresh: true),
      );
    }
    if (_items.isEmpty) {
      return _ItemListNotice(text: l10n.adminText('item.empty'));
    }
    if (_loadingMore) {
      return const Padding(
        padding: EdgeInsets.all(14),
        child: AppLoadingIndicator(size: 48, glyphSize: 28),
      );
    }
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: OutlinedButton.icon(
          onPressed: () => _loadFirstPage(forceRefresh: true),
          icon: const Icon(Icons.refresh_rounded),
          label: Text(l10n.adminText('item.load_more')),
        ),
      );
    }
    if (_hasMore) {
      final theme = Theme.of(context);
      return Padding(
        padding: const EdgeInsets.all(12),
        child: Text(
          l10n.adminText('item.scroll_load_more'),
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final bottomPadding = MediaQuery.paddingOf(context).bottom + 240;
    final scheme = Theme.of(context).colorScheme;
    final items = _items;
    final searchRows = widget.embeddedSearchInAppBar ? 0 : 1;
    final notice = _buildListNotice(context);
    final canOpenItem = _access.canOpen(
      selecting: _canSelect && _selectedCodes.isNotEmpty,
      hasCustomHandler: widget.onItemTap != null,
      canUseAdminComponents: AppSession.instance.canUseAdminComponents,
    );
    return ColoredBox(
      color: AppTheme.shellStart(context),
      child: Column(
        children: [
          if (widget.itemGroupsFuture != null)
            FutureBuilder<List<String>>(
              future: widget.itemGroupsFuture,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Padding(
                    padding: const EdgeInsets.all(8),
                    child: _ItemListNotice(
                      text: context.l10n.adminText('item.groups_load_failed'),
                    ),
                  );
                }
                if (!snapshot.hasData) {
                  return const LinearProgressIndicator();
                }
                final groups = <String>{
                  for (final group in snapshot.data!)
                    if (group.trim().isNotEmpty) group.trim(),
                  if (_group.isNotEmpty) _group,
                };
                return ExpandableFilterChip<String>(
                  chipKey: const ValueKey('admin-items-group-filter'),
                  label: context.l10n.adminText('item.group_label'),
                  emptyLabel: context.l10n.adminText('item.all_groups'),
                  icon: Icons.inventory_2_outlined,
                  selectedValue: _group.isEmpty ? null : _group,
                  expanded: _groupFilterExpanded,
                  onToggle: () {
                    if (_moving) return;
                    setState(
                        () => _groupFilterExpanded = !_groupFilterExpanded);
                  },
                  onSelect: _handleGroupChanged,
                  optionKeyPrefix: 'admin-items-group-option',
                  options: [
                    FilterChipOption(
                      value: '',
                      label: context.l10n.adminText('item.all_groups'),
                      key: const ValueKey('admin-items-group-filter-all'),
                    ),
                    for (final group in groups)
                      FilterChipOption(value: group, label: group),
                  ],
                );
              },
            ),
          if (_selectedCodes.isNotEmpty)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 12, end: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      context.l10n.adminText('bulk_move.selected_count',
                          values: {'count': selectedCount}),
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('admin-items-clear-selection'),
                    tooltip:
                        context.l10n.adminText('bulk_move.clear_selection'),
                    onPressed: _moving ? null : _clearSelection,
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
          Expanded(
            child: RefreshIndicator.noSpinner(
              onRefresh: () => _loadFirstPage(forceRefresh: true),
              child: ListView.separated(
                controller: _scrollController,
                padding: EdgeInsets.fromLTRB(
                  4,
                  widget.itemGroupsFuture == null ? 12 : 4,
                  4,
                  bottomPadding,
                ),
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: searchRows + items.length + (notice == null ? 0 : 1),
                separatorBuilder: (_, index) {
                  if (index < searchRows) return const SizedBox(height: 12);
                  if (index == searchRows + items.length - 1) {
                    return const SizedBox.shrink();
                  }
                  return const SizedBox(height: M3SegmentedListGeometry.gap);
                },
                itemBuilder: (context, index) {
                  if (index < searchRows) {
                    return SearchBar(
                      controller: _searchController,
                      hintText: context.l10n.adminText('item.search'),
                      constraints: const BoxConstraints(minHeight: 58),
                      padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(
                        EdgeInsets.symmetric(horizontal: 18),
                      ),
                      leading: Icon(
                        Icons.search_rounded,
                        size: 26,
                        color: scheme.onSurfaceVariant,
                      ),
                      elevation: const WidgetStatePropertyAll<double>(0),
                      onChanged: _handleSearchChanged,
                    );
                  }
                  final itemIndex = index - searchRows;
                  if (itemIndex == items.length) return notice!;
                  final item = items[itemIndex];
                  return _CatalogItemRow(
                    key: ValueKey(item.code),
                    slot: M3SegmentedListGeometry.standaloneListSlotForIndex(
                      itemIndex,
                      items.length,
                    ),
                    item: item,
                    selected: _selectedCodes.contains(item.code),
                    selectionMode: _selectedCodes.isNotEmpty,
                    onSelect:
                        _canSelect && !_moving ? () => _toggleItem(item) : null,
                    onTap: canOpenItem ? () => _openItem(item) : null,
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ItemCatalogCache {
  const _ItemCatalogCache({
    required this.sessionRevision,
    required this.query,
    required this.group,
    required this.items,
    required this.hasMore,
  });

  final int sessionRevision;
  final String query;
  final String group;
  final List<SupplierItem> items;
  final bool hasMore;
}

class _CatalogItemRow extends StatelessWidget {
  const _CatalogItemRow({
    super.key,
    required this.slot,
    required this.item,
    required this.selected,
    required this.selectionMode,
    this.onTap,
    this.onSelect,
  });

  final M3SegmentVerticalSlot slot;
  final SupplierItem item;
  final bool selected;
  final bool selectionMode;
  final VoidCallback? onTap;
  final VoidCallback? onSelect;

  @override
  Widget build(BuildContext context) {
    const rowHeight = 61.0;
    final scheme = Theme.of(context).colorScheme;
    final title = item.name.trim().isEmpty ? item.code : item.name;
    final coverId = item.coverImageId.trim();
    final hasCover = coverId.isNotEmpty;
    final icon = SizedBox.square(
      dimension: 30,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: selected ? scheme.primary : scheme.secondaryContainer,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(
          selected ? Icons.check_rounded : Icons.inventory_2_rounded,
          size: 16,
          color: selected ? scheme.onPrimary : scheme.onSecondaryContainer,
        ),
      ),
    );
    final leading = hasCover
        ? SizedBox(
            width: kOrderCoverWidth,
            height: rowHeight,
            child: selected
                ? Center(child: icon)
                : OrderCoverThumb(
                    imageUrl: MobileApi.instance.adminItemCoverImageUrl(
                      item.code,
                      coverId,
                    ),
                    displayName: title,
                    heroTag: 'admin-item-cover-${item.code}',
                    enablePreview: false,
                    placeholder: Center(child: icon),
                  ),
          )
        : icon;
    final subtitle = <String>[
      if (item.code.trim().isNotEmpty) item.code.trim(),
      if (item.uom.trim().isNotEmpty) item.uom.trim(),
      if (item.itemGroup.trim().isNotEmpty) item.itemGroup.trim(),
    ].join(' • ');

    return SummaryCard(
      slot: slot,
      cornerRadius: M3SegmentedListGeometry.cornerRadiusForSlot(slot),
      backgroundColor:
          selected ? scheme.secondaryContainer : scheme.surfaceContainerLowest,
      fixedHeight: rowHeight,
      padding: hasCover
          ? const EdgeInsetsDirectional.only(end: 10)
          : const EdgeInsetsDirectional.fromSTEB(14, 8, 10, 8),
      value: '',
      onTap: onTap,
      onLongPress: onSelect,
      showChevron: onTap != null && !selectionMode,
      leading: Semantics(
        selected: selected,
        button: onSelect != null,
        label: title,
        child: InkWell(
          key: ValueKey('admin-item-select-${item.code}'),
          onTap: onSelect,
          borderRadius: BorderRadius.circular(8),
          child: leading,
        ),
      ),
      title: title,
      subtitle: subtitle,
      titleMaxLines: 1,
      subtitleMaxLines: 1,
      titleStyle: Theme.of(
        context,
      ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      subtitleStyle: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
            height: 1.05,
          ),
    );
  }
}

class _ItemListNotice extends StatelessWidget {
  const _ItemListNotice({required this.text, this.actionText, this.onAction});

  final String text;
  final String? actionText;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(text, textAlign: TextAlign.center),
          if (actionText != null && onAction != null) ...[
            const SizedBox(height: 10),
            OutlinedButton(onPressed: onAction, child: Text(actionText!)),
          ],
        ],
      ),
    );
  }
}
