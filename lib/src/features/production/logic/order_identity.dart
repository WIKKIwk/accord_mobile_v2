import '../../../core/api/mobile_api.dart';
import '../models/production_map_models.dart';

/// Customer/subtitle authority: snapshot first, map fallback immediately.
///
/// Never returns empty when the map itself carries a customer name, so the
/// first frame already shows the final subtitle (no flicker).
String resolveCanonicalOrderCustomer({
  required ProductionMapDefinition map,
  required Map<String, String> customersByMapId,
}) {
  final snapshotCustomer = customersByMapId[map.id.trim()]?.trim() ?? '';
  if (snapshotCustomer.isNotEmpty) return snapshotCustomer;
  return map.customerName.trim();
}

String openedOrderDisplayCode(ProductionMapDefinition map) {
  final code = map.code.trim();
  if (code.isNotEmpty) return code;
  return _orderNumber(map.orderNumber, map.id, allowIdFallback: false);
}

String closedOrderDisplayCode(AdminClosedProductionOrder order) =>
    _orderNumber(order.orderNumber, order.orderId);

String completionRequestDisplayCode(
        AdminCompletionRequestNotification request) =>
    _orderNumber(request.orderNumber, request.orderId);

String _orderNumber(String number, String id, {bool allowIdFallback = true}) {
  final orderNumber = number.trim();
  if (orderNumber.isNotEmpty) return orderNumber;
  final orderId = id.trim();
  const prefix = 'zakaz-';
  if (orderId.startsWith(prefix)) {
    final suffix = orderId.substring(prefix.length).trim();
    if (suffix.isNotEmpty) return suffix;
  }
  return allowIdFallback ? orderId : '';
}

String orderProductTitle(ProductionMapDefinition map) {
  for (final node in map.nodes) {
    final title = node.title.trim();
    if (node.kind == 'end' && title.isNotEmpty && title != map.title.trim()) {
      return title;
    }
  }
  return '';
}
