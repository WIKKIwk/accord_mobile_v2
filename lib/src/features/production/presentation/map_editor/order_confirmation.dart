part of 'production_map_editor_screen.dart';

const _maxLaminatsiyaRubberSizeMm = 1050;
const _maxExtruderLaminatsiyaRubberSizeMm = 1300;
const _laminatsiyaOversizeMessage =
    'Laminatsiya apparatga buyurtma kattalik qiladi, iltimos uni bo‘laklab oling';

class ProductionMapEditorArgs {
  const ProductionMapEditorArgs({
    this.orderContext,
    this.savedMap,
    this.readOnly = false,
    this.templateOnly = false,
    this.lockedNodeIds = const {},
    this.editRevision,
  });

  final ProductionMapOrderContext? orderContext;
  final ProductionMapDefinition? savedMap;
  final bool readOnly;
  final bool templateOnly;
  final Set<String> lockedNodeIds;
  final String? editRevision;
}

class ProductionMapOrderContext {
  const ProductionMapOrderContext({
    this.pendingOrderId = '',
    this.templateId = '',
    this.orderCode = '',
    required this.orderName,
    required this.productName,
    required this.itemCode,
    this.rollCount,
    this.widthMm,
    this.printValSizeMm,
    this.duplicateRezkaLabels,
    this.includeBobinaInNet,
    this.apparatus = '',
    this.apparatusId = '',
    this.templateDraft,
    this.templateAction = '',
  });

  final String templateId;
  final String pendingOrderId;
  final String orderCode;
  final String orderName;
  final String productName;
  final String itemCode;
  final double? rollCount;
  final double? widthMm;
  final double? printValSizeMm;
  final bool? duplicateRezkaLabels;
  final bool? includeBobinaInNet;
  double? get printCompatibilityWidthMm => printValSizeMm ?? widthMm;
  final String apparatus;
  final String apparatusId;
  final CalculateOrderTemplate? templateDraft;
  final String templateAction;
}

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

bool _isRezkaProductionNode(
  ProductionMapNode node,
  Iterable<AdminApparatus> apparatusCatalog,
) {
  if (node.kind != 'apparatus') return false;
  final apparatusId = node.alternativeAssignedApparatusId.trim().isEmpty
      ? node.apparatusId.trim()
      : node.alternativeAssignedApparatusId.trim();
  return apparatusCatalog.any(
    (apparatus) =>
        apparatus.id.trim() == apparatusId &&
        apparatus.operation.trim().toLowerCase() == 'cut',
  );
}

String _formatRezkaNumber(double value) => formatRawQuantity(value);

Future<bool> showProductionMapOrderConfirmationSheet(
  BuildContext context,
) async {
  final confirmed = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.32),
    builder: (context) => const _ProductionMapOrderConfirmationDialog(),
  );
  return confirmed ?? false;
}

Future<String?> confirmProductionMapOrderWithDocumentNumber(
  BuildContext context,
) async {
  final confirmed = await showProductionMapOrderConfirmationSheet(context);
  if (!context.mounted || !confirmed) return null;
  return showOrderDocumentNumberDialog(context, opening: true);
}

String productionMapBranchDisplayLabel(String branch) {
  return switch (branch.trim().toLowerCase()) {
    'true' => 'Shunda',
    'false' => 'Aks holda',
    'flexo_lak_selected_rolls' => 'Tanlangan rulonlar',
    productionMapRetainedFlexoLakBranch => 'Ishlangan rulonlar',
    _ => branch,
  };
}

bool productionMapCanCreateEdge(ProductionMapNode from, ProductionMapNode to) {
  return true;
}

bool productionMapApparatusMatchesOrder(
  AdminApparatus apparatus,
  ProductionMapOrderContext? orderContext,
) {
  if (apparatus.operation == 'package' &&
      orderContext?.templateDraft?.status.trim().toLowerCase() == 'rulon') {
    return false;
  }
  if (apparatus.operation == 'laminate' &&
      !_productionMapLaminatsiyaMatchesOrder(apparatus, orderContext)) {
    return false;
  }
  if (apparatus.operation != 'print') {
    return true;
  }
  final context = orderContext;
  if (context == null) {
    return true;
  }
  final method = context.templateDraft?.effectivePrintMethod ?? '';
  if (method == 'flexo' && apparatus.technology != 'flexographic') {
    return false;
  }
  if (method == 'metal' &&
      (apparatus.technology != 'rotogravure' ||
          !const [7, 8, 9].contains(apparatus.colorStations))) {
    return false;
  }
  if (!productionMapApparatusProfileCanHandleOrder(
    apparatus: apparatus,
    rollCount: context.rollCount,
    widthMm: _productionMapOrderProfileWidth(context),
  )) {
    return false;
  }
  // Flexo uses its canonical width/color limits, not metal cylinder sizes.
  if (apparatus.technology == 'flexographic') return true;
  final apparatusColorCount = apparatus.colorStations;
  if (apparatusColorCount == null) {
    return true;
  }
  final recommended = productionMapRecommendedPechatColorCount(
    rollCount: context.rollCount,
    widthMm: context.printCompatibilityWidthMm,
  );
  if (recommended == null) {
    return context.rollCount == null && context.widthMm == null;
  }
  return productionMapPechatCanHandleOrder(
    apparatusColorCount: apparatusColorCount,
    rollCount: context.rollCount,
    widthMm: context.printCompatibilityWidthMm,
  );
}

double? _productionMapOrderProfileWidth(ProductionMapOrderContext context) {
  if (context.printValSizeMm != null) return context.printValSizeMm;
  final template = context.templateDraft;
  if (template != null && template.products.isNotEmpty) {
    return template.products.fold<double>(0, (sum, row) => sum + row.widthMm);
  }
  if (template != null &&
      template.frameProductSizeMm.isFinite &&
      template.frameProductSizeMm > 0 &&
      template.frameCount.isFinite &&
      template.frameCount > 0) {
    return template.frameProductSizeMm * template.frameCount;
  }
  return context.widthMm;
}

bool _productionMapLaminatsiyaMatchesOrder(
  AdminApparatus apparatus,
  ProductionMapOrderContext? orderContext,
) {
  final widthMm = orderContext?.widthMm;
  return _productionMapWidthFitsLaminatsiya(apparatus, widthMm);
}

bool _productionMapLaminatsiyaMatchesCurrentMap(
  AdminApparatus apparatus,
  ProductionMapOrderContext? orderContext,
  Iterable<ProductionMapNode> nodes,
  Iterable<AdminApparatus> apparatusCatalog,
) {
  if (_productionMapLaminatsiyaMatchesOrder(apparatus, orderContext)) {
    return true;
  }
  final widthMm = orderContext?.widthMm;
  if (widthMm == null || widthMm <= 0) {
    return false;
  }
  for (final node in nodes) {
    if (!_isRezkaProductionNode(node, apparatusCatalog)) {
      continue;
    }
    final frameCount = _productionMapRezkaFrameCount(node);
    if (frameCount <= 0) {
      continue;
    }
    final products = orderContext?.templateDraft?.products ?? const <OrderProduct>[];
    if (products.isNotEmpty) {
      final widths = [for (final p in products) for (var i = 0; i < p.frameCount; i++) p.frameProductSizeMm];
      final groups = node.rezkaFrameGroups.isEmpty ? List<int>.filled(widths.length, 1) : node.rezkaFrameGroups;
      var offset = 0;
      var fits = true;
      for (final count in groups) {
        if (count <= 0 || offset + count > widths.length) { fits = false; break; }
        final width = widths.sublist(offset, offset + count).fold<double>(0, (a, b) => a + b);
        if (!_productionMapWidthFitsLaminatsiya(apparatus, width)) fits = false;
        offset += count;
      }
      if (fits && offset == widths.length) return true;
      continue;
    }
    if (node.rezkaFrameGroups.isEmpty) {
      if (_productionMapWidthFitsLaminatsiya(apparatus, widthMm / frameCount)) {
        return true;
      }
      continue;
    }
    final totalFrames = node.rezkaFrameGroups.fold<int>(
      0,
      (sum, group) => sum + group,
    );
    if (totalFrames != frameCount) {
      continue;
    }
    final allGroupsFit = node.rezkaFrameGroups.every((group) {
      final groupWidth = widthMm * group / frameCount;
      return _productionMapWidthFitsLaminatsiya(apparatus, groupWidth);
    });
    if (allGroupsFit) {
      return true;
    }
  }
  return false;
}

int _productionMapRezkaFrameCount(ProductionMapNode node) {
  final frameCount = node.rezkaKadrCount ?? 0;
  return frameCount > 0 ? frameCount : 0;
}

int _productionMapOrderFrameCount(CalculateOrderTemplate? calculation) {
  final frameCount = calculation?.frameCount ?? 0;
  if (!frameCount.isFinite ||
      frameCount <= 0 ||
      frameCount != frameCount.roundToDouble()) {
    return 0;
  }
  return frameCount.toInt();
}

bool _productionMapWidthFitsLaminatsiya(
  AdminApparatus apparatus,
  double? widthMm,
) {
  if (widthMm == null || widthMm <= 0) {
    return true;
  }
  final maximum = apparatus.technology == 'extrusion_lamination'
      ? _maxExtruderLaminatsiyaRubberSizeMm
      : _maxLaminatsiyaRubberSizeMm;
  return productionMapRubberSizeFromWidth(widthMm) <= maximum;
}
