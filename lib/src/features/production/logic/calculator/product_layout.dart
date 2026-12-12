import '../../../../core/models/order_product.dart';

const maxLayoutFrames = 1024;

enum ProductLayoutError { missingCustomer, invalidProducts }

bool isValidFrameCount(int? count) =>
    count != null && count >= 1 && count <= maxLayoutFrames;

int layoutFrameCount(Iterable<OrderProduct> products) =>
    products.fold<int>(0, (total, product) => total + product.frameCount);

double layoutWidthMm(Iterable<OrderProduct> products) =>
    products.fold<double>(0, (total, product) => total + product.widthMm);

ProductLayoutError? validateProductLayout({
  required String customerRef,
  required List<OrderProduct> products,
}) {
  if (customerRef.isEmpty) return ProductLayoutError.missingCustomer;
  if (products.isEmpty ||
      layoutFrameCount(products) > maxLayoutFrames ||
      !layoutWidthMm(products).isFinite) {
    return ProductLayoutError.invalidProducts;
  }
  for (final product in products) {
    if (product.itemCode.isEmpty ||
        product.product.isEmpty ||
        !product.frameProductSizeMm.isFinite ||
        product.frameProductSizeMm <= 0 ||
        !isValidFrameCount(product.frameCount)) {
      return ProductLayoutError.invalidProducts;
    }
  }
  return null;
}
