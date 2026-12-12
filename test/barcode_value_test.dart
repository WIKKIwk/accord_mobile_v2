import 'package:accord_mobile_v2/src/core/scanner/barcode_value.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

void main() {
  test('uses the first nonempty code, preferring its raw value', () {
    const capture = BarcodeCapture(barcodes: [
      Barcode(rawValue: ' ', displayValue: ''),
      Barcode(rawValue: ' WIP/42 ', displayValue: 'product'),
      Barcode(rawValue: 'later'),
    ]);
    expect(firstBarcodeValue(capture), 'WIP/42');
  });

  test('falls back to the same code’s display value before the next code', () {
    const capture = BarcodeCapture(barcodes: [
      Barcode(displayValue: '  1234 '),
      Barcode(rawValue: 'later'),
    ]);
    expect(firstBarcodeValue(capture), '1234');
  });

  test('returns an empty string when there is no readable code', () {
    expect(firstBarcodeValue(const BarcodeCapture(barcodes: [])), isEmpty);
    expect(firstBarcodeValue(const BarcodeCapture(barcodes: [Barcode()])), isEmpty);
  });
}
