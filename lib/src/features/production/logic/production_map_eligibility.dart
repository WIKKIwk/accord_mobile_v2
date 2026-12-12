import '../../../core/api/mobile_api.dart' show CalculateOrderTemplate;
import '../../../core/models/order_product.dart';
import '../../shared/models/app_models.dart';
import '../models/production_map_definition.dart';
import '../models/production_map_editor_args.dart';
import 'production_map_pechat_rules.dart';

const _maxLaminatsiyaRubberSizeMm = 1050;
const _maxExtruderLaminatsiyaRubberSizeMm = 1300;

bool isRezkaProductionNode(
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

bool productionMapLaminatsiyaMatchesCurrentMap(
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
    if (!isRezkaProductionNode(node, apparatusCatalog)) {
      continue;
    }
    final frameCount = productionMapRezkaFrameCount(node);
    if (frameCount <= 0) {
      continue;
    }
    final products =
        orderContext?.templateDraft?.products ?? const <OrderProduct>[];
    if (products.isNotEmpty) {
      final widths = [
        for (final p in products)
          for (var i = 0; i < p.frameCount; i++) p.frameProductSizeMm
      ];
      final groups = node.rezkaFrameGroups.isEmpty
          ? List<int>.filled(widths.length, 1)
          : node.rezkaFrameGroups;
      var offset = 0;
      var fits = true;
      for (final count in groups) {
        if (count <= 0 || offset + count > widths.length) {
          fits = false;
          break;
        }
        final width = widths
            .sublist(offset, offset + count)
            .fold<double>(0, (a, b) => a + b);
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

int productionMapRezkaFrameCount(ProductionMapNode node) {
  final frameCount = node.rezkaKadrCount ?? 0;
  return frameCount > 0 ? frameCount : 0;
}

int productionMapOrderFrameCount(CalculateOrderTemplate? calculation) {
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
