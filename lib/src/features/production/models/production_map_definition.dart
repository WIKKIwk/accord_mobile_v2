import '../../shared/models/app_models.dart';
import '../../../core/models/order_product.dart';
import '../../../core/models/production_combo.dart';
import 'production_map_program.dart';

class ProductionMapDefinition {
  const ProductionMapDefinition({
    this.products = const [],
    this.combo,
    required this.id,
    required this.productCode,
    required this.title,
    this.code = '',
    this.orderNumber = '',
    this.customerName = '',
    this.imageId = '',
    this.rollCount,
    this.widthMm,
    this.printValSizeMm,
    this.orderKg,
    this.baseLength,
    this.duplicateRezkaLabels,
    this.includeBobinaInNet,
    this.standardPrintSide,
    required this.nodes,
    required this.edges,
  });

  final List<OrderProduct> products;
  final ProductionComboReference? combo;
  List<double> get layoutWidths => [for (final p in products) for (var i = 0; i < p.frameCount; i++) p.frameProductSizeMm];
  final String id;
  final String productCode;
  final String title;
  final String code;
  final String orderNumber;
  final String customerName;
  final String imageId;
  final double? rollCount;
  final double? widthMm;
  final double? printValSizeMm;
  double? get printCompatibilityWidthMm => printValSizeMm ?? widthMm;
  final double? orderKg;
  /// Planned production meters including waste and rounding; legacy API name.
  final double? baseLength;
  final bool? duplicateRezkaLabels;
  final bool? includeBobinaInNet;
  final bool? standardPrintSide;
  final List<ProductionMapNode> nodes;
  final List<ProductionMapEdge> edges;

  factory ProductionMapDefinition.fromJson(Map<String, dynamic> json) {
    return ProductionMapDefinition(
      products: OrderProduct.listFromJson(json['products']),
      combo: ProductionComboReference.fromJson(json['combo']),
      id: json['id'] as String? ?? '',
      productCode: json['product_code'] as String? ?? '',
      title: json['title'] as String? ?? '',
      code: json['code'] as String? ?? '',
      orderNumber: json['order_number'] as String? ?? '',
      customerName: json['customer_name'] as String? ?? '',
      imageId: json['image_id'] as String? ?? '',
      rollCount: (json['roll_count'] as num?)?.toDouble(),
      widthMm: (json['width_mm'] as num?)?.toDouble(),
      printValSizeMm: (json['print_val_size_mm'] as num?)?.toDouble(),
      orderKg: (json['order_kg'] as num?)?.toDouble(),
      baseLength: (json['base_length'] as num?)?.toDouble(),
      duplicateRezkaLabels: json['duplicate_rezka_labels'] as bool?,
      includeBobinaInNet: json['include_bobina_in_net'] as bool?,
      standardPrintSide: json['standard_print_side'] as bool?,
      nodes: (json['nodes'] as List<dynamic>? ?? const [])
          .map(
            (item) => ProductionMapNode.fromJson(item as Map<String, dynamic>),
          )
          .toList(growable: false),
      edges: (json['edges'] as List<dynamic>? ?? const [])
          .map(
            (item) => ProductionMapEdge.fromJson(item as Map<String, dynamic>),
          )
          .toList(growable: false),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (combo != null) 'combo': combo!.toJson(),
      if (products.isNotEmpty) 'products': products.map((p) => p.toJson()).toList(),
      'id': id,
      'product_code': productCode,
      'title': title,
      if (code.trim().isNotEmpty) 'code': code.trim(),
      if (orderNumber.trim().isNotEmpty) 'order_number': orderNumber.trim(),
      if (customerName.trim().isNotEmpty) 'customer_name': customerName.trim(),
      if (imageId.trim().isNotEmpty) 'image_id': imageId.trim(),
      if (rollCount != null) 'roll_count': rollCount,
      if (widthMm != null) 'width_mm': widthMm,
      if (printValSizeMm != null) 'print_val_size_mm': printValSizeMm,
      if (orderKg != null) 'order_kg': orderKg,
      if (baseLength != null) 'base_length': baseLength,
      if (duplicateRezkaLabels != null)
        'duplicate_rezka_labels': duplicateRezkaLabels,
      if (includeBobinaInNet != null)
        'include_bobina_in_net': includeBobinaInNet,
      if (standardPrintSide != null) 'standard_print_side': standardPrintSide,
      'nodes': nodes.map((node) => node.toJson()).toList(growable: false),
      'edges': edges.map((edge) => edge.toJson()).toList(growable: false),
    };
  }

  ProductionMapDefinition copyWith({
    List<OrderProduct>? products,
    ProductionComboReference? combo,
    bool clearCombo = false,
    String? id,
    String? productCode,
    String? title,
    String? code,
    String? orderNumber,
    String? customerName,
    String? imageId,
    double? rollCount,
    double? widthMm,
    double? printValSizeMm,
    bool clearPrintValSize = false,
    double? orderKg,
    double? baseLength,
    bool? duplicateRezkaLabels,
    bool? includeBobinaInNet,
    bool? standardPrintSide,
    bool clearStandardPrintSide = false,
    List<ProductionMapNode>? nodes,
    List<ProductionMapEdge>? edges,
  }) {
    return ProductionMapDefinition(
      products: products ?? this.products,
      combo: clearCombo ? null : (combo ?? this.combo),
      id: id ?? this.id,
      productCode: productCode ?? this.productCode,
      title: title ?? this.title,
      code: code ?? this.code,
      orderNumber: orderNumber ?? this.orderNumber,
      customerName: customerName ?? this.customerName,
      imageId: imageId ?? this.imageId,
      rollCount: rollCount ?? this.rollCount,
      widthMm: widthMm ?? this.widthMm,
      printValSizeMm:
          clearPrintValSize ? null : (printValSizeMm ?? this.printValSizeMm),
      orderKg: orderKg ?? this.orderKg,
      baseLength: baseLength ?? this.baseLength,
      duplicateRezkaLabels: duplicateRezkaLabels ?? this.duplicateRezkaLabels,
      includeBobinaInNet: includeBobinaInNet ?? this.includeBobinaInNet,
      standardPrintSide:
          clearStandardPrintSide ? null : standardPrintSide ?? this.standardPrintSide,
      nodes: nodes ?? this.nodes,
      edges: edges ?? this.edges,
    );
  }

  ProductionMapDefinition withoutAlternativeAssignments() {
    return copyWith(
      nodes: [for (final node in nodes) node.withoutAlternativeAssignment()],
    );
  }
}

class ProductionMapNode {
  const ProductionMapNode({
    required this.id,
    required this.kind,
    required this.title,
    this.apparatusId = '',
    this.flexoLak = false,
    this.formula,
    this.roleCode = '',
    this.itemCode = '',
    this.qtyFormula = '',
    this.fromLocation = '',
    this.toLocation = '',
    this.alternativeGroupId = '',
    this.alternativeGroupLabel = '',
    this.alternativeAssignedTitle = '',
    this.alternativeAssignedApparatusId = '',
    this.rezkaKadrCount,
    this.rezkaLabelLength,
    this.rezkaFrameGroups = const [],
    this.x = 0,
    this.y = 0,
  });

  final String id;
  final String kind;
  final String title;
  final String apparatusId;
  final bool flexoLak;
  final ProductionFormula? formula;
  final String roleCode;
  final String itemCode;
  final String qtyFormula;
  final String fromLocation;
  final String toLocation;
  final String alternativeGroupId;
  final String alternativeGroupLabel;
  final String alternativeAssignedTitle;
  final String alternativeAssignedApparatusId;
  final int? rezkaKadrCount;
  final double? rezkaLabelLength;
  final List<int> rezkaFrameGroups;
  final double x;
  final double y;

  ProductionMapNode copyWith({
    String? id,
    String? kind,
    String? title,
    String? apparatusId,
    bool? flexoLak,
    ProductionFormula? formula,
    String? roleCode,
    String? itemCode,
    String? qtyFormula,
    String? fromLocation,
    String? toLocation,
    String? alternativeGroupId,
    String? alternativeGroupLabel,
    String? alternativeAssignedTitle,
    String? alternativeAssignedApparatusId,
    int? rezkaKadrCount,
    double? rezkaLabelLength,
    bool clearRezkaLabelLength = false,
    List<int>? rezkaFrameGroups,
    double? x,
    double? y,
  }) {
    return ProductionMapNode(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      title: title ?? this.title,
      apparatusId: apparatusId ?? this.apparatusId,
      flexoLak: flexoLak ?? this.flexoLak,
      formula: formula ?? this.formula,
      roleCode: roleCode ?? this.roleCode,
      itemCode: itemCode ?? this.itemCode,
      qtyFormula: qtyFormula ?? this.qtyFormula,
      fromLocation: fromLocation ?? this.fromLocation,
      toLocation: toLocation ?? this.toLocation,
      alternativeGroupId: alternativeGroupId ?? this.alternativeGroupId,
      alternativeGroupLabel:
          alternativeGroupLabel ?? this.alternativeGroupLabel,
      alternativeAssignedTitle:
          alternativeAssignedTitle ?? this.alternativeAssignedTitle,
      alternativeAssignedApparatusId:
          alternativeAssignedApparatusId ?? this.alternativeAssignedApparatusId,
      rezkaKadrCount: rezkaKadrCount ?? this.rezkaKadrCount,
      rezkaLabelLength: clearRezkaLabelLength
          ? null : rezkaLabelLength ?? this.rezkaLabelLength,
      rezkaFrameGroups: rezkaFrameGroups ?? this.rezkaFrameGroups,
      x: x ?? this.x,
      y: y ?? this.y,
    );
  }

  factory ProductionMapNode.fromJson(Map<String, dynamic> json) {
    final kind = json['kind'] as String? ?? 'task';
    final apparatusId = json['apparatus_id'] as String? ?? '';
    final alternativeAssignedApparatusId =
        json['alternative_assigned_apparatus_id'] as String? ?? '';
    if ((kind == 'apparatus' && !canonicalApparatusIdIsValid(apparatusId)) ||
        (apparatusId.isNotEmpty && !canonicalApparatusIdIsValid(apparatusId)) ||
        (alternativeAssignedApparatusId.isNotEmpty &&
            !canonicalApparatusIdIsValid(alternativeAssignedApparatusId))) {
      throw const FormatException(
        'Production apparatus nodes require canonical apparatus IDs',
      );
    }
    return ProductionMapNode(
      id: json['id'] as String? ?? '',
      kind: kind,
      title: json['title'] as String? ?? '',
      apparatusId: apparatusId,
      flexoLak: json['flexo_lak'] == true,
      formula: json['formula'] is Map<String, dynamic>
          ? ProductionFormula.fromJson(json['formula'] as Map<String, dynamic>)
          : null,
      roleCode: json['role_code'] as String? ?? '',
      itemCode: json['item_code'] as String? ?? '',
      qtyFormula: json['qty_formula'] as String? ?? '',
      fromLocation: json['from_location'] as String? ?? '',
      toLocation: json['to_location'] as String? ?? '',
      alternativeGroupId: json['alternative_group_id'] as String? ?? '',
      alternativeGroupLabel: json['alternative_group_label'] as String? ?? '',
      alternativeAssignedTitle:
          json['alternative_assigned_title'] as String? ?? '',
      alternativeAssignedApparatusId: alternativeAssignedApparatusId,
      rezkaKadrCount: (json['rezka_kadr_count'] as num?)?.toInt(),
      rezkaLabelLength: (json['rezka_label_length'] as num?)?.toDouble(),
      rezkaFrameGroups: (json['rezka_frame_groups'] as List? ?? const [])
          .whereType<num>()
          .map((item) => item.toInt())
          .where((item) => item > 0)
          .toList(growable: false),
      x: (json['x'] as num?)?.toDouble() ?? 0,
      y: (json['y'] as num?)?.toDouble() ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'kind': kind,
      'title': title,
      if (apparatusId.trim().isNotEmpty) 'apparatus_id': apparatusId.trim(),
      if (flexoLak) 'flexo_lak': true,
      if (formula != null) 'formula': formula!.toJson(),
      if (roleCode.trim().isNotEmpty) 'role_code': roleCode.trim(),
      if (itemCode.trim().isNotEmpty) 'item_code': itemCode.trim(),
      if (qtyFormula.trim().isNotEmpty) 'qty_formula': qtyFormula.trim(),
      if (fromLocation.trim().isNotEmpty) 'from_location': fromLocation.trim(),
      if (toLocation.trim().isNotEmpty) 'to_location': toLocation.trim(),
      if (alternativeGroupId.trim().isNotEmpty)
        'alternative_group_id': alternativeGroupId.trim(),
      if (alternativeGroupLabel.trim().isNotEmpty)
        'alternative_group_label': alternativeGroupLabel.trim(),
      if (alternativeAssignedTitle.trim().isNotEmpty)
        'alternative_assigned_title': alternativeAssignedTitle.trim(),
      if (alternativeAssignedApparatusId.trim().isNotEmpty)
        'alternative_assigned_apparatus_id':
            alternativeAssignedApparatusId.trim(),
      if (rezkaKadrCount != null) 'rezka_kadr_count': rezkaKadrCount,
      if (rezkaLabelLength != null) 'rezka_label_length': rezkaLabelLength,
      if (rezkaFrameGroups.isNotEmpty) 'rezka_frame_groups': rezkaFrameGroups,
      'x': x,
      'y': y,
    };
  }

  ProductionMapNode withoutAlternativeAssignment() {
    return alternativeAssignedTitle.trim().isEmpty &&
            alternativeAssignedApparatusId.trim().isEmpty
        ? this
        : copyWith(
            alternativeAssignedTitle: '',
            alternativeAssignedApparatusId: '',
          );
  }
}

class ProductionFormula {
  const ProductionFormula({required this.target, required this.expression});

  final String target;
  final String expression;

  factory ProductionFormula.fromJson(Map<String, dynamic> json) {
    return ProductionFormula(
      target: json['target'] as String? ?? '',
      expression: json['expression'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {'target': target, 'expression': expression};
  }
}

class ProductionMapEdge {
  const ProductionMapEdge({
    required this.from,
    required this.to,
    this.branch = '',
  });

  final String from;
  final String to;
  final String branch;

  factory ProductionMapEdge.fromJson(Map<String, dynamic> json) {
    return ProductionMapEdge(
      from: json['from'] as String? ?? '',
      to: json['to'] as String? ?? '',
      branch: json['branch'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'from': from,
      'to': to,
      if (branch.trim().isNotEmpty) 'branch': branch.trim(),
    };
  }
}

class ProductionOrderCreator {
  const ProductionOrderCreator({
    required this.role,
    required this.ref,
    required this.displayName,
  });

  final String role;
  final String ref;
  final String displayName;

  factory ProductionOrderCreator.fromJson(Map<String, dynamic> json) =>
      ProductionOrderCreator(
        role: (json['role'] as String? ?? '').trim(),
        ref: (json['ref'] as String? ?? '').trim(),
        displayName: (json['display_name'] as String? ?? '').trim(),
      );

  Map<String, dynamic> toJson() => {
        'role': role,
        'ref': ref,
        'display_name': displayName,
      };
}

class ProductionMapSaved {
  const ProductionMapSaved({
    required this.map,
    required this.program,
    this.createdAtUnix,
    this.createdBy,
    this.qolipInRework = false,
    this.documentOrderNumber = '',
    this.editRevision,
    this.lockedNodeIds,
  });

  final ProductionMapDefinition map;
  final ProductionMapProgram program;
  final int? createdAtUnix;
  final ProductionOrderCreator? createdBy;
  final bool qolipInRework;
  final String documentOrderNumber;
  final String? editRevision;
  final Set<String>? lockedNodeIds;

  factory ProductionMapSaved.fromJson(Map<String, dynamic> json) {
    return ProductionMapSaved(
      map: ProductionMapDefinition.fromJson(
        json['map'] as Map<String, dynamic>,
      ),
      program: ProductionMapProgram.fromJson(
        json['program'] as Map<String, dynamic>,
      ),
      createdAtUnix: (json['created_at_unix'] as num?)?.toInt(),
      createdBy: json['created_by'] is Map<String, dynamic>
          ? ProductionOrderCreator.fromJson(
              json['created_by'] as Map<String, dynamic>)
          : null,
      qolipInRework: json['qolip_in_rework'] == true,
      documentOrderNumber: json['document_order_number'] as String? ?? '',
      editRevision: json['edit_revision'] as String?,
      lockedNodeIds: (json['locked_node_ids'] as List?)?.cast<String>().toSet(),
    );
  }
}
