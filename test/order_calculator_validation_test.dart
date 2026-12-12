import 'package:accord_mobile_v2/src/features/production/logic/calculator/input_validation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
      'comma and dot decimals parse consistently, blank optional values stay absent',
      () {
    expect(parseCalculatorNumber(' 12,75 '), 12.75);
    expect(parseOptionalCalculatorNumber(' 12.75 '), 12.75);
    expect(parseOptionalCalculatorNumber('  '), isNull);
    expect(() => parseCalculatorNumber(''), throwsFormatException);
    expect(() => parseOptionalCalculatorNumber('1,2.3'), throwsFormatException);
  });

  test('required, optional and zero rules stay distinct', () {
    expect(validateCalculatorText(' '), CalculatorInputError.required);
    expect(validateCalculatorText(' A '), isNull);
    expect(validateCalculatorNumber(null), CalculatorInputError.required);
    expect(validateCalculatorNumber(' ', required: false), isNull);
    expect(validateCalculatorNumber('0'), CalculatorInputError.invalid);
    expect(validateCalculatorNumber('0', allowZero: true), isNull);
    expect(validateCalculatorNumber('-1', allowZero: true),
        CalculatorInputError.invalid);
    expect(validateCalculatorNumber('1,25'), isNull);
    expect(validateCalculatorNumber('1,2,3'), CalculatorInputError.invalid);
  });

  test(
      'edge allowance can be zero but print cylinder size must be positive and both finite',
      () {
    expect(validateEdgeAllowance('0'), isNull);
    expect(validatePrintValSize('0'), CalculatorInputError.invalid);
    for (final validate in [validateEdgeAllowance, validatePrintValSize]) {
      expect(validate(' '), CalculatorInputError.required);
      expect(validate('10,5'), isNull);
      for (final value in ['-1', 'NaN', 'Infinity', '1e999']) {
        expect(validate(value), CalculatorInputError.invalid);
      }
    }
  });

  test('roll count is optional and accepts only positive whole numbers', () {
    expect(validateRollCount(''), isNull);
    expect(validateRollCount(' 3 '), isNull);
    for (final value in ['0', '-1', '1.5', '1,0']) {
      expect(validateRollCount(value), CalculatorInputError.invalid);
    }
  });

  test('template validation only checks dimensions enabled for this order', () {
    bool valid({
      String? edge,
      String? cylinder,
      String? product = 'PET',
      String micron = '12',
      String material = 'PE',
      String waste = '0',
      String rolls = '',
    }) =>
        validTemplateInputs(
          singleProduct: product == null
              ? null
              : (name: product, frameSize: '12,5', frameCount: '1'),
          edgeAllowance: edge,
          printValSize: cylinder,
          wastePercent: waste,
          rollCount: rolls,
          layers: [
            (material: 'PP', micron: '8'),
            (material: material, micron: micron)
          ],
        );
    expect(valid(), isTrue);
    expect(valid(product: null, edge: '0', cylinder: '18'), isTrue);
    expect(valid(product: ' '), isFalse);
    expect(valid(edge: ''), isFalse);
    expect(valid(cylinder: '0'), isFalse);
    expect(valid(micron: '0'), isFalse);
    expect(valid(material: ''), isFalse);
    expect(valid(waste: '-0.1'), isFalse);
    expect(valid(rolls: '1.5'), isFalse);
  });
}
