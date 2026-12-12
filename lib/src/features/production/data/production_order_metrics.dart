import '../../../core/api/mobile_api.dart';
import '../models/production_map_models.dart';
import '../logic/order_calculation.dart';

class ProductionOrderMetrics {
  const ProductionOrderMetrics({
    required this.baseMetrajByMapId,
    required this.orderKgByMapId,
    required this.customerByMapId,
  });
  final Map<String, double> baseMetrajByMapId;
  final Map<String, double> orderKgByMapId;
  final Map<String, String> customerByMapId;
}

Future<ProductionOrderMetrics> loadProductionOrderMetrics(
  List<ProductionMapSaved> orders,
  List<CalculateOrderTemplate> templates,
) async {
  return ProductionOrderMetrics(
    baseMetrajByMapId: await _baseLengthByMapId(orders, templates),
    orderKgByMapId: orderKgByMapId(orders, templates),
    customerByMapId: customersByMapId(orders, templates),
  );
}

Future<double?> loadProductionOrderBaseLength(
  ProductionMapDefinition map,
  List<CalculateOrderTemplate> templates,
) async {
  final stored = map.baseLength;
  if (stored != null && stored > 0) {
    return stored;
  }
  final template = orderTemplateForMap(map, templates);
  try {
    final request = baseLengthRequest(map, template);
    if (request == null) return null;
    final response = await MobileApi.instance.calculate(request);
    if (response.results.isEmpty) return null;
    final length = response.results.first.roundedLength;
    return length > 0 ? length : null;
  } catch (_) {
    return null;
  }
}

Future<Map<String, double>> _baseLengthByMapId(
  List<ProductionMapSaved> orders,
  List<CalculateOrderTemplate> templates,
) async {
  final metraj = <String, double>{};
  for (final order in orders) {
    final mapId = order.map.id.trim();
    if (mapId.isEmpty || metraj.containsKey(mapId)) {
      continue;
    }
    final base = await loadProductionOrderBaseLength(order.map, templates);
    if (base != null) {
      metraj[mapId] = base;
    }
  }
  return metraj;
}
