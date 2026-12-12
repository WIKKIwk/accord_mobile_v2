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
