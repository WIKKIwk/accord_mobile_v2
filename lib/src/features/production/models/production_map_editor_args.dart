import '../../../core/api/mobile_api.dart' show CalculateOrderTemplate;
import 'production_map_definition.dart';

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
