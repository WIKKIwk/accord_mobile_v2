import 'package:mobile_scanner/mobile_scanner.dart';

String firstBarcodeValue(BarcodeCapture capture) {
  for (final barcode in capture.barcodes) {
    final rawValue = barcode.rawValue?.trim() ?? '';
    if (rawValue.isNotEmpty) {
      return rawValue;
    }
    final displayValue = barcode.displayValue?.trim() ?? '';
    if (displayValue.isNotEmpty) {
      return displayValue;
    }
  }
  return '';
}
