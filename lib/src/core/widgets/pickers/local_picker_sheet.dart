import 'package:material_ui/material_ui.dart';

import '../../localization/app_localizations.dart';
import '../../search/picker_search.dart';
import '../lists/m3_segmented_list.dart';
import 'picker_sheet_layout.dart';

class M3PickerSheet<T> extends StatefulWidget {
  const M3PickerSheet({
    super.key,
    required this.title,
    required this.hintText,
    required this.items,
    required this.itemTitle,
    required this.itemSubtitle,
    required this.matchesQuery,
    required this.onSelected,
    this.supportingText,
    this.showScanIcon = false,
  });

  final String title;
  final String hintText;
  final List<T> items;
  final String Function(T item) itemTitle;
  final String Function(T item) itemSubtitle;
  final bool Function(T item, String query) matchesQuery;
  final ValueChanged<T> onSelected;
  final String? supportingText;
  final bool showScanIcon;

  @override
  State<M3PickerSheet<T>> createState() => _M3PickerSheetState<T>();
}

class _M3PickerSheetState<T> extends State<M3PickerSheet<T>> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  List<String> _searchQueries = const <String>[];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<T> _visibleItems() {
    return PickerSearch<T>(
      query: _query,
      backgroundQueries: _searchQueries,
      itemTitle: widget.itemTitle,
      itemSubtitle: widget.itemSubtitle,
    ).localItems(widget.items, matchesQuery: widget.matchesQuery);
  }

  void _applyImageSearch(String query, List<String> background) {
    setState(() {
      _query = query;
      _searchQueries = background;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final visibleItems = _visibleItems();
    final visibleCount = visibleItems.length;
    final l10n = context.l10n;
    final itemBackgroundColor = scheme.surfaceContainerHighest;

    return PickerSheetLayout(
      title: widget.title,
      controller: _searchController,
      hintText: widget.hintText,
      supportingText: widget.supportingText,
      onImageSearch: widget.showScanIcon ? _applyImageSearch : null,
      onChanged: (value) {
        setState(() {
          _query = value;
          _searchQueries = <String>[
            if (value.trim().isNotEmpty) value.trim(),
          ];
        });
      },
      body: visibleCount == 0
          ? Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 24,
                ),
                child: Text(
                  l10n.noRecordsYet,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            )
          : ListView.separated(
              shrinkWrap: true,
              itemCount: visibleItems.length,
              separatorBuilder: (context, index) => const SizedBox(
                height: M3SegmentedListGeometry.gap,
              ),
              itemBuilder: (context, index) {
                final item = visibleItems[index];
                final subtitle = widget.itemSubtitle(item).trim();
                final slot = M3SegmentedListGeometry.standaloneListSlotForIndex(
                  index,
                  visibleItems.length,
                );
                final cornerRadius =
                    M3SegmentedListGeometry.cornerRadiusForSlot(
                  slot,
                );

                return M3SegmentFilledSurface(
                  slot: slot,
                  cornerRadius: cornerRadius,
                  backgroundColor: itemBackgroundColor,
                  onTap: () => widget.onSelected(item),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 16,
                    ),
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
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
