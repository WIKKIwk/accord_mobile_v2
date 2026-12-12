import 'package:accord_mobile_v2/src/core/api/mobile_api.dart';
import 'package:accord_mobile_v2/src/features/production/data/production_order_metrics.dart';
import 'package:accord_mobile_v2/src/features/production/logic/order_calculation.dart';
import 'package:accord_mobile_v2/src/features/production/models/production_map_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const order = ProductionMapDefinition(
    id: 'zakaz-218',
    productCode: 'FILM',
    title: 'Roll',
    widthMm: 1000,
    orderKg: 75,
    baseLength: 1240,
    nodes: [],
    edges: [],
  );

  CalculateOrderTemplate template({
    String number = '',
    String source = '',
    double width = 1000,
  }) =>
      CalculateOrderTemplate.fromJson({
        'id': 'template',
        'order_number': number,
        'source_map_id': source,
        'width_mm': width,
        'product': 'roll',
        'kg': 50,
      });

  test('an explicit link wins over suffix, code and product matching', () {
    final byNumber = template(number: '218');
    final linked = template(source: 'zakaz-218');
    final byProduct = template();
    expect(orderTemplateForMap(order, [byProduct, byNumber, linked]),
        same(linked));
    expect(orderTemplateForMap(order, [byProduct, byNumber]), same(byNumber));
  });

  test('product matching respects the half millimeter width tolerance', () {
    final inside = template(width: 1000.5);
    expect(orderTemplateForMap(order, [inside]), same(inside));
    expect(orderTemplateForMap(order, [template(width: 1000.51)]), isNull);
  });

  test('stored weight and length take precedence over template values',
      () async {
    final templates = [template()];
    expect(productionOrderKg(order, templates), 75);
    expect(await loadProductionOrderBaseLength(order, templates), 1240);
  });

  test('a map without a template uses the same edge allowance and one frame',
      () {
    final request = baseLengthRequest(order, null)!;
    expect(request.kg, 75);
    expect(request.frameCount, 1);
    expect(request.frameProductSizeMm, 1000 - kCalculateEdgeAllowanceMm);
    expect(request.edgeAllowanceMm, kCalculateEdgeAllowanceMm);
  });

  test('a map with no usable dimensions creates no remote request', () {
    const incomplete = ProductionMapDefinition(
      id: 'missing',
      productCode: 'FILM',
      title: 'Roll',
      nodes: [],
      edges: [],
    );
    expect(baseLengthRequest(incomplete, null), isNull);
    expect(baseLengthRequest(incomplete, template())?.kg, 50);
  });
}
