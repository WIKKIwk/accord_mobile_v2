import 'package:accord_mobile_v2/src/features/paddons/logic/bobina_weights.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('filter and summary use the same six-decimal kg precision', () {
    final groups = groupBobinaWeights([4.1, 4.1000001, 4.100001, 9.0]);
    expect(bobinaWeightUnits(4.1000001), 4100000);
    expect(groups.counts, {4100000: 2, 4100001: 1, 9000000: 1});
    expect(groups.unknownCount, 0);
  });

  test('missing, invalid and sub-precision weights share the unknown group',
      () {
    final groups = groupBobinaWeights([
      null,
      0,
      -1,
      double.nan,
      double.infinity,
      0.0000001,
      0.000001,
    ]);
    expect(groups.unknownCount, 6);
    expect(groups.counts, {1: 1});
    expect(bobinaWeightUnits(null), 0);
  });
}
