class ProductionMapProgram {
  const ProductionMapProgram({
    required this.mapId,
    required this.productCode,
    required this.operations,
  });

  final String mapId;
  final String productCode;
  final List<ProductionMapOperation> operations;

  factory ProductionMapProgram.fromJson(Map<String, dynamic> json) {
    return ProductionMapProgram(
      mapId: json['map_id'] as String? ?? '',
      productCode: json['product_code'] as String? ?? '',
      operations: (json['operations'] as List<dynamic>? ?? const [])
          .map(
            (item) =>
                ProductionMapOperation.fromJson(item as Map<String, dynamic>),
          )
          .toList(growable: false),
    );
  }
}

class ProductionMapOperation {
  const ProductionMapOperation({
    required this.order,
    required this.nodeId,
    required this.opCode,
    required this.args,
  });

  final int order;
  final String nodeId;
  final String opCode;
  final Map<String, String> args;

  factory ProductionMapOperation.fromJson(Map<String, dynamic> json) {
    return ProductionMapOperation(
      order: (json['order'] as num?)?.toInt() ?? 0,
      nodeId: json['node_id'] as String? ?? '',
      opCode: json['op_code'] as String? ?? '',
      args: (json['args'] as Map<String, dynamic>? ?? const {}).map(
        (key, value) => MapEntry(key, value?.toString() ?? ''),
      ),
    );
  }
}
