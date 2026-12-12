class ProductionMapRunRequest {
  const ProductionMapRunRequest({
    required this.mapId,
    required this.productCode,
    required this.orderQty,
    this.variables = const {},
  });

  final String mapId;
  final String productCode;
  final double orderQty;
  final Map<String, double> variables;

  Map<String, dynamic> toJson() {
    return {
      'map_id': mapId,
      'product_code': productCode,
      'order_qty': orderQty,
      if (variables.isNotEmpty) 'variables': variables,
    };
  }
}

class ProductionTaskDraft {
  const ProductionTaskDraft({
    required this.order,
    required this.nodeId,
    required this.taskKind,
    required this.title,
    required this.roleCode,
    required this.itemCode,
    required this.fromLocation,
    required this.toLocation,
    required this.qty,
  });

  final int order;
  final String nodeId;
  final String taskKind;
  final String title;
  final String roleCode;
  final String itemCode;
  final String fromLocation;
  final String toLocation;
  final double qty;

  factory ProductionTaskDraft.fromJson(Map<String, dynamic> json) {
    return ProductionTaskDraft(
      order: (json['order'] as num?)?.toInt() ?? 0,
      nodeId: json['node_id'] as String? ?? '',
      taskKind: json['task_kind'] as String? ?? '',
      title: json['title'] as String? ?? '',
      roleCode: json['role_code'] as String? ?? '',
      itemCode: json['item_code'] as String? ?? '',
      fromLocation: json['from_location'] as String? ?? '',
      toLocation: json['to_location'] as String? ?? '',
      qty: (json['qty'] as num?)?.toDouble() ?? 0,
    );
  }
}

class ProductionMapRunResult {
  const ProductionMapRunResult({
    required this.mapId,
    required this.productCode,
    required this.orderQty,
    required this.variables,
    required this.tasks,
    required this.visitedNodeIds,
    required this.awaitingNodeId,
    required this.awaitingVariable,
    required this.awaitingExpression,
  });

  final String mapId;
  final String productCode;
  final double orderQty;
  final Map<String, double> variables;
  final List<ProductionTaskDraft> tasks;
  final List<String> visitedNodeIds;
  final String awaitingNodeId;
  final String awaitingVariable;
  final String awaitingExpression;

  factory ProductionMapRunResult.fromJson(Map<String, dynamic> json) {
    return ProductionMapRunResult(
      mapId: json['map_id'] as String? ?? '',
      productCode: json['product_code'] as String? ?? '',
      orderQty: (json['order_qty'] as num?)?.toDouble() ?? 0,
      variables: (json['variables'] as Map<String, dynamic>? ?? const {}).map(
        (key, value) => MapEntry(key, (value as num?)?.toDouble() ?? 0),
      ),
      tasks: (json['tasks'] as List<dynamic>? ?? const [])
          .map(
            (item) =>
                ProductionTaskDraft.fromJson(item as Map<String, dynamic>),
          )
          .toList(growable: false),
      visitedNodeIds: (json['visited_node_ids'] as List<dynamic>? ?? const [])
          .map((item) => item.toString())
          .toList(growable: false),
      awaitingNodeId: json['awaiting_node_id'] as String? ?? '',
      awaitingVariable: json['awaiting_variable'] as String? ?? '',
      awaitingExpression: json['awaiting_expression'] as String? ?? '',
    );
  }
}
