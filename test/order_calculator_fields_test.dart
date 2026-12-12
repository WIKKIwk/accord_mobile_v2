import 'package:accord_mobile_v2/src/core/api/mobile_api.dart';
import 'package:accord_mobile_v2/src/features/production/logic/calculator/material_search.dart';
import 'package:accord_mobile_v2/src/features/production/logic/calculator/order_fields.dart';
import 'package:accord_mobile_v2/src/features/production/models/order_calculator_args.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
      'material search filters inactive rows before paging and ignores punctuation',
      () {
    CalculateMaterial material(String name, {bool active = true}) =>
        CalculateMaterial(
            id: name, name: name, active: active, variants: const []);
    final materials = [
      material('Bopp', active: false),
      material('B-OPP 15'),
      material('PET'),
      material('BOPP.20')
    ];
    expect(materialPickerPage(materials, ' b-oPP ', 0, 1), [materials[1]]);
    expect(materialPickerPage(materials, 'BOPP', 1, 2), [materials.last]);
    expect(materialPickerPage(materials, 'BOPP', 2, 2), isEmpty);
    expect(materialPickerPage(materials, '', 0, 10), materials.skip(1));
  });
  test('order types retain the wire aliases and unknown labels', () {
    expect(orderTypeLabel(' PAKET '), 'Paket');
    expect(orderTypeLabel('rulo'), 'Rulon');
    expect(orderTypeLabel('RULON'), 'Rulon');
    expect(orderTypeLabel('flexo'), 'Flexo');
    expect(orderTypeLabel(' New type '), 'New type');
  });
  test('training order code chooses the first non-empty label', () {
    expect(resolveProductCode([' B-32 ', 'Product']), 'B-32');
    expect(resolveProductCode(['', ' Product ']), 'Product');
    expect(resolveProductCode(['   ', '']), 'zakaz');
  });
  test('route arguments default to a new, non-training order', () {
    const args = OrderCalculatorArgs();
    expect(args.pendingOrderId, isEmpty);
    expect(args.template, isNull);
    expect(args.trainingMode, isFalse);
    expect(args.trainingApparatus, isEmpty);
    expect(args.trainingApparatusId, isEmpty);
  });
}
