import '../../../core/api/mobile_api.dart';
import '../../shared/logic/wip_weights.dart';

typedef PaddonProduct = ({String name, String code, String orderNumber});

String _text(Object? value) => value?.toString().trim() ?? '';

String _labelName(AdminProgressBatch batch) => batch.labelItemName
    .split(RegExp(r',\s*apparat:', caseSensitive: false))
    .first
    .replaceFirst(
      RegExp(r'\s+(?:yarim tayyor(?: mahsulot)?|tayyor mahsulot)\s*$',
          caseSensitive: false),
      '',
    )
    .trim();

String paddonOrderTitle(AdminProgressBatch batch) {
  final title = _text(batch.payloadJson['order_title']);
  return title.isNotEmpty ? title : _labelName(batch);
}

PaddonProduct paddonProduct(AdminProgressBatch batch) {
  final payload = batch.payloadJson;
  final lanes = payload['layout_lanes'];
  // A final cut belongs to one lane. Never assign a mixed roll to its first lane.
  final lane = lanes is List && lanes.length == 1 && lanes.single is Map
      ? lanes.single as Map
      : null;
  String field(String key, String laneKey) {
    final value = _text(payload[key]);
    return value.isNotEmpty ? value : _text(lane?[laneKey]);
  }

  var code = field('product_code', 'item_code');
  final labelCode = batch.labelItemCode.trim();
  // For ordinary orders the ERP may put the order ID in the label code.
  if (code.isEmpty && labelCode != batch.orderId.trim()) code = labelCode;
  var name = field('product_name', 'product');
  if (name.isEmpty && code.isNotEmpty) name = _labelName(batch);
  if (name.isEmpty) name = paddonOrderTitle(batch);
  return (
    code: code,
    name: name.isEmpty ? code : name,
    orderNumber: field('product_order_number', 'order_number'),
  );
}

typedef PaddonProductTotal = ({
  PaddonProduct product,
  int rolls,
  int? netUnits,
});

List<PaddonProductTotal> paddonProductTotals(
    Iterable<AdminProgressBatch> items) {
  final groups = <String, PaddonProductTotal>{};
  final seen = <String>{};
  for (final batch in items) {
    final id = batch.batchId.trim();
    if (id.isNotEmpty && !seen.add(id)) continue;
    final product = paddonProduct(batch);
    final key = product.code.isNotEmpty
        ? 'sku:${product.code}'
        : product.name.isNotEmpty
            ? 'name:${product.name.toLowerCase()}'
            : 'order:${batch.orderId}';
    final previous = groups[key];
    final total = previous == null ? 0 : previous.netUnits;
    final net = wipWeightUnits(batch).net;
    groups[key] = (
      product: previous?.product ?? product,
      rolls: (previous?.rolls ?? 0) + 1,
      // A missing tare makes the whole subtotal unknown, never a partial sum.
      netUnits: total == null || net == null ? null : total + net,
    );
  }
  return groups.values.toList(growable: false);
}
