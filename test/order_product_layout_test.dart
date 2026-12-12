import 'package:accord_mobile_v2/src/core/models/order_product.dart';
import 'package:accord_mobile_v2/src/features/production/logic/calculator/product_layout.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  OrderProduct row(
          {String code = 'PET',
          String name = 'Film',
          double size = 35.5,
          int count = 1}) =>
      OrderProduct(
          id: code,
          itemCode: code,
          product: name,
          frameProductSizeMm: size,
          frameCount: count);
  ProductLayoutError? validate(List<OrderProduct> items) =>
      validateProductLayout(customerRef: 'A', products: items);

  test('layout counts every frame and adds widths in millimetres', () {
    final items = [row(count: 2), row(code: 'B', size: 10, count: 3)];
    expect(layoutFrameCount(items), 5);
    expect(layoutWidthMm(items), 101);
    expect(validate(items), isNull);
  });
  test('frame limit applies to each product and to the entire layout', () {
    expect(isValidFrameCount(null), isFalse);
    expect(isValidFrameCount(0), isFalse);
    expect(isValidFrameCount(1024), isTrue);
    expect(isValidFrameCount(1025), isFalse);
    expect(validate([row(count: 1023), row()]), isNull);
    expect(validate([row(count: 1024), row()]),
        ProductLayoutError.invalidProducts);
  });
  test('missing customer has precedence and incomplete rows are rejected', () {
    expect(validateProductLayout(customerRef: '', products: const []),
        ProductLayoutError.missingCustomer);
    expect(validate([]), ProductLayoutError.invalidProducts);
    for (final item in [
      row(code: ''),
      row(name: ''),
      row(size: 0),
      row(size: double.infinity),
      row(size: double.maxFinite, count: 2),
      row(count: 0)
    ]) {
      expect(validate([item]), ProductLayoutError.invalidProducts);
    }
  });
}
