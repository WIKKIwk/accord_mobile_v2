import '../../../core/api/mobile_api.dart';
import '../models/production_map_models.dart';
import 'order_identity.dart';

Set<String> _orderKeys(ProductionMapDefinition map) {
  final mapId = map.id.trim();
  final idSuffix = mapId.startsWith('zakaz-') ? mapId.substring(6).trim() : '';
  return {map.orderNumber.trim(), map.code.trim(), idSuffix}
      .where((value) => value.isNotEmpty)
      .toSet();
}

double? productionOrderKg(
  ProductionMapDefinition map,
  List<CalculateOrderTemplate> templates,
) {
  final stored = map.orderKg;
  if (stored != null && stored > 0) {
    return stored;
  }
  final template = orderTemplateForMap(map, templates);
  if (template != null && template.kg > 0) {
    return template.kg;
  }
  return null;
}

CalculateOrderTemplate? orderTemplateForMap(
  ProductionMapDefinition map,
  List<CalculateOrderTemplate> templates,
) {
  final mapId = map.id.trim();
  for (final template in templates) {
    if (template.sourceMapId.trim() == mapId) {
      return template;
    }
  }
  final orderKeys = _orderKeys(map);
  for (final template in templates) {
    final templateOrder = template.orderNumber.trim();
    final templateCode = template.code.trim();
    if (orderKeys.contains(templateOrder) || orderKeys.contains(templateCode)) {
      return template;
    }
  }
  final productKeys = {
    map.productCode.trim().toLowerCase(),
    map.title.trim().toLowerCase(),
    orderProductTitle(map).toLowerCase(),
  }..removeWhere((value) => value.isEmpty);
  if (productKeys.isEmpty) {
    return null;
  }
  CalculateOrderTemplate? fallback;
  for (final template in templates) {
    final templateProduct = template.product.trim().toLowerCase();
    final templateItem = template.itemCode.trim().toLowerCase();
    if (!productKeys.contains(templateProduct) &&
        !productKeys.contains(templateItem)) {
      continue;
    }
    if (map.widthMm != null &&
        map.widthMm! > 0 &&
        template.widthMm > 0 &&
        (map.widthMm! - template.widthMm).abs() > 0.5) {
      continue;
    }
    fallback = template;
    if (template.sourceMapId.trim().isNotEmpty) {
      return template;
    }
  }
  return fallback;
}

CalculateRequest? baseLengthRequest(
  ProductionMapDefinition map,
  CalculateOrderTemplate? template,
) {
  final widthMm = template != null && template.widthMm > 0
      ? template.widthMm
      : (map.widthMm ?? 0);
  final kg =
      template != null && template.kg > 0 ? template.kg : (map.orderKg ?? 0);
  if (kg <= 0 || widthMm <= 0) return null;
  if (template != null) {
    return calculationRequestForOrder(map: map, template: template);
  }
  return CalculateRequest(
    product: map.title,
    kg: kg,
    frameProductSizeMm: widthMm > kCalculateEdgeAllowanceMm
        ? widthMm - kCalculateEdgeAllowanceMm
        : 0,
    frameCount: 1,
    edgeAllowanceMm: kCalculateEdgeAllowanceMm,
    rollCount: map.rollCount,
    firstLayer: const CalculateLayerInput(),
    secondLayer: const CalculateLayerInput(),
  );
}

CalculateRequest calculationRequestForOrder({
  required ProductionMapDefinition map,
  required CalculateOrderTemplate template,
}) {
  final widthMm = template.widthMm > 0 ? template.widthMm : (map.widthMm ?? 0);
  final frameProductSizeMm = template.frameProductSizeMm > 0
      ? template.frameProductSizeMm
      : (widthMm > kCalculateEdgeAllowanceMm
          ? widthMm - kCalculateEdgeAllowanceMm
          : 0.0);
  final frameCount = template.frameCount > 0 ? template.frameCount : 1.0;
  final kg = template.kg > 0 ? template.kg : (map.orderKg ?? 0);
  return CalculateRequest(
    products: template.products,
    orderNumber: template.orderNumber.isNotEmpty
        ? template.orderNumber
        : map.orderNumber,
    customer: template.customer,
    product: template.product.isNotEmpty ? template.product : map.title,
    status: template.status,
    materialDisplay: template.materialDisplay,
    color: template.color,
    kg: kg,
    frameProductSizeMm: frameProductSizeMm,
    frameCount: frameCount,
    edgeAllowanceMm: template.edgeAllowanceMm,
    wastePercent: template.wastePercent,
    rollCount: template.rollCount ?? map.rollCount,
    layers: template.effectiveLayers,
    note: template.note,
  );
}

Map<String, double> orderKgByMapId(
  List<ProductionMapSaved> orders,
  List<CalculateOrderTemplate> templates,
) {
  final kgByMap = <String, double>{};
  for (final order in orders) {
    final mapId = order.map.id.trim();
    if (mapId.isEmpty) {
      continue;
    }
    final kg = productionOrderKg(order.map, templates);
    if (kg != null && kg > 0) {
      kgByMap[mapId] = kg;
    }
  }
  return kgByMap;
}

Map<String, String> customersByMapId(
  List<ProductionMapSaved> orders,
  List<CalculateOrderTemplate> templates,
) {
  final customerByMap = <String, String>{};
  for (final order in orders) {
    final mapId = order.map.id.trim();
    if (mapId.isEmpty) {
      continue;
    }
    final customer = _calculateCustomerForProductionMap(order.map, templates);
    if (customer != null && customer.isNotEmpty) {
      customerByMap[mapId] = customer;
    }
  }
  return customerByMap;
}

String? _calculateCustomerForProductionMap(
  ProductionMapDefinition map,
  List<CalculateOrderTemplate> templates,
) {
  final directCustomer = orderTemplateForMap(
    map,
    templates,
  )?.customer.trim();
  if (directCustomer != null && directCustomer.isNotEmpty) {
    return directCustomer;
  }

  final orderKeys = _orderKeys(map);
  for (final template in templates) {
    final customer = template.customer.trim();
    if (customer.isEmpty) {
      continue;
    }
    if (orderKeys.contains(template.orderNumber.trim()) ||
        orderKeys.contains(template.code.trim())) {
      return customer;
    }
  }

  final productKeys = {
    map.productCode.trim().toLowerCase(),
    map.title.trim().toLowerCase(),
    orderProductTitle(map).toLowerCase(),
    for (final node in map.nodes)
      if (node.itemCode.trim().isNotEmpty) node.itemCode.trim().toLowerCase(),
  }..removeWhere((value) => value.isEmpty);
  for (final template in templates) {
    final customer = template.customer.trim();
    if (customer.isEmpty) {
      continue;
    }
    final templateProduct = template.product.trim().toLowerCase();
    final templateItem = template.itemCode.trim().toLowerCase();
    if (productKeys.contains(templateProduct) ||
        productKeys.contains(templateItem)) {
      return customer;
    }
  }
  return null;
}
