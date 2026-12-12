import 'package:accord_mobile_v2/src/features/production/presentation/map_editor/production_map_editor_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('condition branch labels use if else wording', () {
    expect(productionMapBranchDisplayLabel('true'), 'Shunda');
    expect(productionMapBranchDisplayLabel('false'), 'Aks holda');
    expect(productionMapBranchDisplayLabel('custom'), 'custom');
  });
}
