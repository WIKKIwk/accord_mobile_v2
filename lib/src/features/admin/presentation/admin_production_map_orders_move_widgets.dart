part of 'admin_production_map_orders_screen.dart';

class _MoveDragPayload
    extends TransferDragPayload<ProductionMapSaved, AdminApparatus> {
  const _MoveDragPayload(
      {required List<ProductionMapSaved> orders, required super.source})
      : super(items: orders);
  List<ProductionMapSaved> get orders => items;
}

class _MoveOrderCard extends StatelessWidget {
  const _MoveOrderCard({
    required this.order,
    required this.index,
    required this.slot,
    this.selected = false,
    this.disabled = false,
    this.onToggleSelect,
    this.trailing,
    this.borderRadiusOverride,
  });
  final ProductionMapSaved order;
  final int index;
  final M3SegmentVerticalSlot slot;
  final bool selected;
  final bool disabled;
  final VoidCallback? onToggleSelect;
  final Widget? trailing;
  final BorderRadius? borderRadiusOverride;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return _OpenedOrderCardRow(
      slot: slot,
      order: order,
      onTap: disabled ? null : onToggleSelect,
      borderRadiusOverride: borderRadiusOverride,
      disabled: disabled,
      leading: _OpenedOrderIndexBadge(
        index: index,
        selected: selected,
        onTap: disabled ? null : onToggleSelect,
      ),
      trailing: trailing ?? _MoveDragHandle(color: scheme.onSurfaceVariant),
    );
  }
}

typedef _MoveDragHandle = TransferDragHandle;
