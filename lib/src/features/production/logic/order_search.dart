import '../../../core/api/mobile_api.dart';
import '../models/production_map_models.dart';
import 'order_identity.dart';

List<AdminClosedProductionOrder> filterClosedProductionOrders({
  required List<AdminClosedProductionOrder> orders,
  required String query,
}) {
  final normalizedQuery = query.trim().toLowerCase();
  if (normalizedQuery.isEmpty) {
    return orders;
  }
  return orders.where((order) {
    final haystack = [
      order.orderId,
      closedOrderDisplayCode(order),
      order.orderNumber,
      order.title,
      order.productCode,
      order.closedByRole,
      order.closedByRef,
      order.closedByDisplayName,
      for (final log in order.logs) ...[
        log.apparatus,
        log.action,
        log.fromState,
        log.toState,
        log.actorRole,
        log.actorRef,
        log.actorDisplayName,
      ],
    ].join(' ').toLowerCase();
    return haystack.contains(normalizedQuery);
  }).toList(growable: false);
}

List<ProductionMapSaved> filterProductionOrders({
  required List<ProductionMapSaved> orders,
  required String query,
  Map<String, String> customerNameByMapId = const {},
}) {
  final normalizedQuery = query.trim().toLowerCase();
  if (normalizedQuery.isEmpty) {
    return orders;
  }
  return orders
      .where(
        (order) => _orderMatchesSearch(
          order,
          query: normalizedQuery,
          customerNameByMapId: customerNameByMapId,
        ),
      )
      .toList(growable: false);
}

bool _orderMatchesSearch(
  ProductionMapSaved order, {
  required String query,
  Map<String, String> customerNameByMapId = const {},
}) {
  if (query.isEmpty) {
    return true;
  }
  final map = order.map;
  final haystack = [
    openedOrderDisplayCode(map),
    map.code,
    map.orderNumber,
    map.title,
    map.productCode,
    resolveCanonicalOrderCustomer(
      map: map,
      customersByMapId: customerNameByMapId,
    ),
    for (final node in map.nodes) node.title,
  ].join(' ').toLowerCase();
  return haystack.contains(query);
}
