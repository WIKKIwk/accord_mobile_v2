import 'package:material_ui/material_ui.dart';

import 'transfer_list.dart';
import 'two_pane_transfer.dart';

/// The work map's two transfer panes. Each role supplies its queues, rows and
/// the rules for moving items between those queues.
class WorkMapTransferPage<T, Z extends Object,
    P extends TransferDragPayload<T, Z>> extends StatelessWidget {
  const WorkMapTransferPage({
    super.key,
    required this.top,
    required this.bottom,
    required this.topItems,
    required this.bottomItems,
    required this.zoneTitle,
    required this.emptyMessage,
    required this.onPickBottom,
    required this.selectedItemIds,
    required this.draggingItems,
    required this.draggingSource,
    required this.canMoveTo,
    required this.isItemDisabled,
    required this.sameZone,
    required this.itemId,
    required this.itemKey,
    required this.itemCardBuilder,
    required this.batchLabel,
    required this.onToggleSelect,
    required this.buildDragPayload,
    required this.onDragStarted,
    required this.onDragEnded,
    required this.onMove,
    this.onPickTop,
    this.paneWrapper,
  });

  final Z top;
  final Z? bottom;
  final List<T> topItems, bottomItems;
  final String Function(Z zone) zoneTitle;
  final String Function(Z zone) emptyMessage;
  final VoidCallback? onPickTop;
  final VoidCallback onPickBottom;
  final Set<String> selectedItemIds;
  final List<T> draggingItems;
  final Z? draggingSource;
  final bool Function(T item, Z target, Z source) canMoveTo;
  final bool Function(T item, Z zone) isItemDisabled;
  final bool Function(Z first, Z second) sameZone;
  final String Function(T item) itemId;
  final Key Function(T item, Z zone, bool disabled) itemKey;
  final TransferItemCardBuilder<T> itemCardBuilder;
  final String Function(int count) batchLabel;
  final ValueChanged<String> onToggleSelect;
  final P Function({
    required T item,
    required Z source,
    required List<T> zoneItems,
  }) buildDragPayload;
  final ValueChanged<P> onDragStarted;
  final VoidCallback onDragEnded;
  final Future<void> Function({
    required List<T> items,
    required Z from,
    required Z to,
  }) onMove;
  final Widget Function(bool top, Widget child)? paneWrapper;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
        child: TwoPaneTransfer(
          bottomHeaderFlex: bottom == null ? 3 : 1,
          topHeader: TransferPickerHeader(
            key: const ValueKey('move-top-apparatus-picker'),
            title: zoneTitle(top),
            icon: Icons.precision_manufacturing_rounded,
            onTap: onPickTop,
          ),
          topBody: _pane(context, true, top, topItems, bottom),
          bottomHeader: TransferPickerHeader(
            key: const ValueKey('move-boundary-apparatus-picker'),
            title: bottom == null ? 'Apparat tanlash' : zoneTitle(bottom!),
            icon: Icons.precision_manufacturing_rounded,
            onTap: onPickBottom,
          ),
          bottomBody: _pane(context, false, bottom, bottomItems, top),
        ),
      );

  Widget _pane(
    BuildContext context,
    bool isTop,
    Z? zone,
    List<T> items,
    Z? opposite,
  ) {
    if (zone == null) return const SizedBox.expand();
    final theme = Theme.of(context);
    final body = TransferDropZone<T, Z, P>(
      zone: zone,
      items: items,
      selectedItemIds: selectedItemIds,
      draggingItems: draggingItems,
      draggingSource: draggingSource,
      canMoveTo: canMoveTo,
      isItemDisabled: (item, zone) =>
          opposite == null || isItemDisabled(item, zone),
      sameZone: sameZone,
      itemId: itemId,
      itemKey: itemKey,
      emptyState: Center(
        child: Text(
          emptyMessage(zone),
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium
              ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
      ),
      itemCardBuilder: itemCardBuilder,
      batchLabel: batchLabel,
      onToggleSelect: onToggleSelect,
      buildDragPayload: buildDragPayload,
      onDragStarted: onDragStarted,
      onDragEnded: onDragEnded,
      onMove: onMove,
    );
    return paneWrapper?.call(isTop, body) ?? body;
  }
}
