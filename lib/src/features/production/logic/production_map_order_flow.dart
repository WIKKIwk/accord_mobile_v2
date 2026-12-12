import '../models/production_map_definition.dart';
import '../models/production_map_editor_args.dart';
import 'canonical_apparatus_groups.dart';

bool _productionMapOrderContextHasApparatus(
  ProductionMapOrderContext context,
) {
  final name = context.apparatus.trim();
  final id = context.apparatusId.trim();
  if (name.isEmpty && id.isEmpty) return false;
  if (name.isEmpty || !isCanonicalApparatusId(id)) {
    throw ArgumentError.value(
      id,
      'context.apparatusId',
      'Canonical apparatus ID and display name are required together',
    );
  }
  return true;
}

List<ProductionMapNode> productionMapOrderFlowNodes(
  ProductionMapOrderContext context,
) {
  final orderName =
      context.orderName.trim().isEmpty ? 'Zakaz' : context.orderName.trim();
  final productName = context.productName.trim().isEmpty
      ? 'Mahsulot'
      : context.productName.trim();
  final apparatus = context.apparatus.trim();
  final hasApparatus = _productionMapOrderContextHasApparatus(context);
  return [
    const ProductionMapNode(
      id: 'start',
      kind: 'start',
      title: 'Start',
      x: 420,
      y: 32,
    ),
    ProductionMapNode(
      id: 'order',
      kind: 'task',
      title: orderName,
      roleCode: 'zakaz',
      x: 420,
      y: 164,
    ),
    if (hasApparatus)
      ProductionMapNode(
        id: 'apparatus',
        kind: 'apparatus',
        title: apparatus,
        apparatusId: context.apparatusId.trim(),
        x: 420,
        y: 296,
      ),
    ProductionMapNode(
      id: 'end',
      kind: 'end',
      title: productName,
      itemCode: context.itemCode,
      x: 420,
      y: hasApparatus ? 428 : 296,
    ),
  ];
}

List<ProductionMapEdge> productionMapOrderFlowEdges(
  ProductionMapOrderContext context,
) {
  final hasApparatus = _productionMapOrderContextHasApparatus(context);
  return [
    const ProductionMapEdge(from: 'start', to: 'order'),
    if (hasApparatus) ...[
      const ProductionMapEdge(from: 'order', to: 'apparatus'),
      const ProductionMapEdge(from: 'apparatus', to: 'end'),
    ] else
      const ProductionMapEdge(from: 'order', to: 'end'),
  ];
}

bool productionMapCanCreateEdge(ProductionMapNode from, ProductionMapNode to) {
  return true;
}
