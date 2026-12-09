part of 'admin_production_map_orders_screen.dart';

class _MoveModulePage extends StatelessWidget {
  const _MoveModulePage({
    this.paneWrapper,
    required this.topApparatus,
    required this.bottomApparatus,
    required this.topOrders,
    required this.bottomOrders,
    required this.selectedOrderIds,
    required this.draggingOrders,
    required this.draggingSource,
    required this.canMoveTo,
    required this.onPickTop,
    required this.onPickBottom,
    required this.onToggleSelect,
    required this.buildDragPayload,
    required this.onDragStarted,
    required this.onDragEnded,
    required this.onMove,
  });
  final AdminApparatus? topApparatus;
  final Widget Function(bool, Widget)? paneWrapper;
  final AdminApparatus? bottomApparatus;
  final List<ProductionMapSaved> topOrders;
  final List<ProductionMapSaved> bottomOrders;
  final Set<String> selectedOrderIds;
  final List<ProductionMapSaved> draggingOrders;
  final AdminApparatus? draggingSource;
  final bool Function(
    ProductionMapSaved order,
    AdminApparatus target,
    AdminApparatus source,
  ) canMoveTo;
  final VoidCallback onPickTop;
  final VoidCallback onPickBottom;
  final ValueChanged<String> onToggleSelect;
  final _MoveDragPayload Function({
    required ProductionMapSaved order,
    required AdminApparatus source,
    required List<ProductionMapSaved> zoneOrders,
  }) buildDragPayload;
  final ValueChanged<_MoveDragPayload> onDragStarted;
  final VoidCallback onDragEnded;
  final Future<void> Function({
    required List<ProductionMapSaved> orders,
    required AdminApparatus from,
    required AdminApparatus to,
  }) onMove;

  @override
  Widget build(BuildContext context) {
    final top = topApparatus;
    final bottom = bottomApparatus;
    if (top == null || bottom == null) {
      return _EmptyOpenedOrders(
        message: context.l10n.adminText('production.move.no_equipment'),
      );
    }
    final allowUnassignedAlternativeMove =
        !_isMoveUnassignedApparatus(top) && !_isMoveUnassignedApparatus(bottom);
    return WorkMapTransferPage<ProductionMapSaved, AdminApparatus,
        _MoveDragPayload>(
      top: top,
      bottom: bottom,
      topItems: topOrders,
      bottomItems: bottomOrders,
      paneWrapper: paneWrapper,
      zoneTitle: (apparatus) => apparatus.name,
      emptyMessage: (apparatus) => _isMoveUnassignedApparatus(apparatus)
          ? 'Tanlanmagan zakaz yo‘q'
          : '${apparatus.name} uchun zakaz yo‘q',
      onPickTop: onPickTop,
      onPickBottom: onPickBottom,
      selectedItemIds: selectedOrderIds,
      draggingItems: draggingOrders,
      draggingSource: draggingSource,
      canMoveTo: canMoveTo,
      sameZone: _sameMoveApparatusIdentity,
      itemId: (order) => order.map.id.trim(),
      itemKey: (order, apparatus, disabled) => ValueKey(
          '${disabled ? 'move-order-disabled' : 'move-order'}-${apparatus.name}-${order.map.id}'),
      isItemDisabled: (order, apparatus) =>
          !allowUnassignedAlternativeMove &&
          _isUnassignedAlternativeCandidateForApparatus(
              order: order, apparatus: apparatus),
      batchLabel: (count) => '$count ta buyurtma',
      onToggleSelect: onToggleSelect,
      buildDragPayload: (
              {required item, required source, required zoneItems}) =>
          buildDragPayload(order: item, source: source, zoneOrders: zoneItems),
      onDragStarted: onDragStarted,
      onDragEnded: onDragEnded,
      onMove: ({required items, required from, required to}) =>
          onMove(orders: items, from: from, to: to),
      itemCardBuilder: ({
        required item,
        required index,
        required slot,
        required selected,
        required disabled,
        required onToggleSelect,
        required trailing,
        required borderRadiusOverride,
      }) =>
          _MoveOrderCard(
        order: item,
        index: index,
        slot: slot,
        selected: selected,
        disabled: disabled,
        onToggleSelect: onToggleSelect,
        trailing: trailing,
        borderRadiusOverride: borderRadiusOverride,
      ),
    );
  }
}
